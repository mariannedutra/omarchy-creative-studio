#!/usr/bin/env python3
"""prepare_video.py — prepare a folder of raw recordings for editing (Resolve, Drift, Kdenlive).

    creative-studio prepare-video <folder|files...> [options]

Never moves, renames or changes the originals: it only reads them. Everything goes to a new output folder:
    ~/CreativeStudio/Exports/prepare-video/<name>-<date>/   (or --out)

Steps (they run in this order; pick them with --steps or with the flags):
    ingest      list the media and write manifest.json
    probe       technical analysis (ffprobe): codecs, resolution, fps, HDR, audio tracks, AAC
    audio       extract each audio track as 48 kHz 24-bit WAV + loudness (EBU R128)
    transcribe  Faster Whisper on the GPU → transcripts/<name>/ (json, srt, vtt, words.srt, txt)  [--subtitles]
    silence     silences and candidate cuts (auto-editor) → FCPXML/Premiere/Kdenlive timelines  [--silence]
    scenes      scene changes (PySceneDetect) + 1 image per scene                               [--scenes]
    proxies     H.264 720p proxies (NVENC) + PCM in .mov                                        [--proxies]
    thumbs      reference frames (10%, 50%, 90%) and a contact sheet
    resolve     DNxHR + PCM versions for Resolve (the resolve-prep recipe), only when needed    [--resolve]
    stems       split voice and background (Demucs)                                             [--stems]
    report      report.md + outputs.json (an index for agents)

Default with no flags: ingest probe audio thumbs report. --all turns on everything.
Cuts are SUGGESTIONS: the exported timelines point at the originals and delete nothing.
"""
import argparse
import os
import datetime as dt
import json
import shlex
import subprocess
import sys
import time
from pathlib import Path

HOME = Path.home()
CS = Path(os.environ.get("CREATIVE_STUDIO_DIR", HOME / "CreativeStudio"))
AUDIO_AI = CS / "Automation/envs/audio-ai/run"
MEDIA_ENV = CS / "Automation/envs/media"
TRANSCRIBE = CS / "Automation/Transcription/transcribe.py"
VIDEO_EXT = {".mov", ".mp4", ".mkv", ".m4v", ".avi", ".mxf", ".webm", ".mts", ".m2ts"}
AUDIO_EXT = {".wav", ".flac", ".mp3", ".m4a", ".aac", ".ogg", ".opus", ".aiff", ".aif"}
ALL_STEPS = ["ingest", "probe", "audio", "transcribe", "silence", "scenes", "proxies", "thumbs", "resolve", "stems", "report"]
DEFAULT_STEPS = ["ingest", "probe", "audio", "thumbs", "report"]
RESOLVE_OK_VIDEO = {"dnxhd", "prores", "cfhd", "v210", "mjpeg", "h264", "hevc", "av1", "rawvideo", "png", "dpx", "exr"}


class Run:
    def __init__(self, out: Path, dry: bool):
        self.out, self.dry = out, dry
        self.log_path = out / "pipeline.log"
        self.errors = []

    def log(self, msg):
        line = f"{dt.datetime.now():%H:%M:%S} {msg}"
        print(line, flush=True)
        if not self.dry:
            with open(self.log_path, "a") as f:
                f.write(line + "\n")

    def sh(self, cmd, capture=False, check=True):
        printable = " ".join(shlex.quote(str(c)) for c in cmd)
        if self.dry:
            print(f"  [dry-run] {printable}")
            return ""
        with open(self.log_path, "a") as f:
            f.write(f"    $ {printable}\n")
        r = subprocess.run([str(c) for c in cmd], capture_output=True, text=True)
        if r.returncode != 0:
            err = (r.stderr or r.stdout).strip().splitlines()[-5:]
            with open(self.log_path, "a") as f:
                f.write("    ! " + "\n    ! ".join(err) + "\n")
            if check:
                raise RuntimeError(f"failed: {cmd[0]} — {' | '.join(err)}")
        return r.stdout if capture else ""


def find_media(inputs):
    files = []
    for i in inputs:
        p = Path(i).expanduser().resolve()
        if p.is_dir():
            files += [f for f in sorted(p.rglob("*")) if f.is_file() and not f.name.startswith(".")
                      and f.suffix.lower() in VIDEO_EXT | AUDIO_EXT and "_proxy" not in f.stem]
        elif p.is_file():
            files.append(p)
        else:
            print(f"! skipped (does not exist): {p}", file=sys.stderr)
    return files


def ffprobe(path):
    r = subprocess.run(["ffprobe", "-v", "error", "-print_format", "json", "-show_format", "-show_streams", str(path)],
                       capture_output=True, text=True)
    return json.loads(r.stdout or "{}")


def summarize(path, info):
    v = next((s for s in info.get("streams", []) if s.get("codec_type") == "video" and s.get("disposition", {}).get("attached_pic") != 1), None)
    auds = [s for s in info.get("streams", []) if s.get("codec_type") == "audio"]
    fps = None
    if v and v.get("avg_frame_rate", "0/0") != "0/0":
        n, d = v["avg_frame_rate"].split("/")
        fps = round(int(n) / int(d), 3) if int(d) else None
    pix = (v or {}).get("pix_fmt", "")
    rot = next((sd.get("rotation") for sd in (v or {}).get("side_data_list", []) if "rotation" in sd), 0) or 0
    w, h = (v or {}).get("width"), (v or {}).get("height")
    if abs(int(rot)) % 180 == 90:  # FFmpeg rotates while decoding: the display size is what counts
        w, h = h, w
    trc = (v or {}).get("color_transfer", "")
    return {
        "file": str(path), "name": path.stem, "size_mb": round(path.stat().st_size / 1e6, 1),
        "duration": round(float(info.get("format", {}).get("duration", 0) or 0), 3),
        "container": info.get("format", {}).get("format_name"),
        "video": None if not v else {
            "codec": v.get("codec_name"), "profile": v.get("profile"), "width": w, "height": h,
            "fps": fps, "pix_fmt": pix, "bit_depth": 10 if "10" in pix else 12 if "12" in pix else 8,
            "color_primaries": v.get("color_primaries"), "color_transfer": trc, "color_space": v.get("color_space"),
            "hdr": trc in ("arib-std-b67", "smpte2084"), "rotation": rot,
        },
        "audio": [{"index": i, "stream": a.get("index"), "codec": a.get("codec_name"), "channels": a.get("channels"),
                   "layout": a.get("channel_layout"), "rate": a.get("sample_rate"),
                   "language": a.get("tags", {}).get("language"), "title": a.get("tags", {}).get("title")} for i, a in enumerate(auds)],
    }


def resolve_needs(m):
    """Say whether the file needs a version for Resolve on Linux, and why."""
    why = []
    if any(a["codec"] == "aac" for a in m["audio"]):
        why.append("AAC audio (Resolve on Linux cannot decode it)")
    if m["video"] and m["video"]["codec"] not in RESOLVE_OK_VIDEO:
        why.append(f"{m['video']['codec']} video")
    if m["video"] and m["video"]["codec"] in ("h264", "hevc") and m["video"]["bit_depth"] >= 10:
        why.append("10-bit H.264/HEVC (heavy to decode; DNxHR edits better)")
    return why


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("inputs", nargs="+")
    ap.add_argument("--out", type=Path)
    ap.add_argument("--language", default=None, help="spoken language, e.g. en, pt (default: detect)")
    ap.add_argument("--subtitles", action="store_true", help="transcribe and make subtitles")
    ap.add_argument("--align", action="store_true", help="refine word timings (WhisperX)")
    ap.add_argument("--silence", action="store_true")
    ap.add_argument("--scenes", action="store_true")
    ap.add_argument("--proxies", action="store_true")
    ap.add_argument("--resolve", action="store_true")
    ap.add_argument("--stems", action="store_true")
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--steps", help="explicit list, e.g. probe,transcribe,report")
    ap.add_argument("--margin", default="0.3s", help="margin around speech for auto-editor")
    ap.add_argument("--dry-run", action="store_true", help="show what it would do without writing anything")
    args = ap.parse_args()

    files = find_media(args.inputs)
    if not files:
        sys.exit("✘ no media found")
    if args.steps:
        steps = [s.strip() for s in args.steps.split(",")]
        bad = [s for s in steps if s not in ALL_STEPS]
        if bad:
            sys.exit(f"✘ unknown steps: {bad}. Valid: {ALL_STEPS}")
    elif args.all:
        steps = list(ALL_STEPS)
    else:
        steps = list(DEFAULT_STEPS)
        for flag, step in [("subtitles", "transcribe"), ("silence", "silence"), ("scenes", "scenes"),
                           ("proxies", "proxies"), ("resolve", "resolve"), ("stems", "stems")]:
            if getattr(args, flag):
                steps.insert(-1, step)
    steps = [s for s in ALL_STEPS if s in steps]

    src_root = Path(args.inputs[0]).expanduser().resolve()
    label = src_root.name if src_root.is_dir() else src_root.stem
    out = (args.out or CS / "Exports/prepare-video" / f"{label}-{dt.datetime.now():%Y%m%d-%H%M%S}").expanduser().resolve()
    for f in files:
        if out == f.parent or out in f.parents:
            sys.exit(f"✘ the output cannot be inside the originals' folder: {out}")
    if not args.dry_run:
        out.mkdir(parents=True, exist_ok=True)
    run = Run(out, args.dry_run)
    run.log(f"{len(files)} media file(s) · steps: {', '.join(steps)} · output: {out}{' · DRY-RUN' if args.dry_run else ''}")

    manifest_path = out / "manifest.json"
    media = []
    if manifest_path.exists():
        media = json.loads(manifest_path.read_text())["media"]
    outputs = {}
    t_all = time.time()

    def add_out(name, kind, path):
        outputs.setdefault(name, {}).setdefault(kind, []).append(str(path))

    for step in steps:
        t0 = time.time()
        run.log(f"▶ {step}")
        try:
            if step == "ingest":
                media = [{"file": str(f), "name": f.stem, "size_mb": round(f.stat().st_size / 1e6, 1),
                          "mtime": dt.datetime.fromtimestamp(f.stat().st_mtime).isoformat(timespec="seconds")} for f in files]
                if not args.dry_run:
                    manifest_path.write_text(json.dumps({"created": dt.datetime.now().isoformat(timespec="seconds"),
                                                         "source": [str(Path(i).expanduser().resolve()) for i in args.inputs],
                                                         "media": media}, ensure_ascii=False, indent=1))
                for m in media:
                    run.log(f"  · {m['name']}  ({m['size_mb']} MB)")

            elif step == "probe":
                old = {m["file"]: m for m in media}
                media = [summarize(Path(m["file"]), ffprobe(m["file"])) | {"mtime": m.get("mtime")} for m in (media or [{"file": str(f)} for f in files])]
                for m in media:  # keep measurements from earlier runs (loudness, scenes)
                    prev = old.get(m["file"], {})
                    for a, pa in zip(m["audio"], prev.get("audio", [])):
                        for k in ("loudness_lufs", "true_peak_dbfs"):
                            if k in pa:
                                a[k] = pa[k]
                    if "scenes" in prev:
                        m["scenes"] = prev["scenes"]
                for m in media:
                    m["resolve_needs"] = resolve_needs(m)
                    v = m["video"]
                    desc = f"{v['codec']} {v['width']}x{v['height']} {v['fps']}fps {v['bit_depth']}bit{' HDR' if v['hdr'] else ''}" if v else "audio only"
                    run.log(f"  · {m['name']}: {desc} · {len(m['audio'])} audio track(s) "
                            f"[{', '.join(a['codec'] or '?' for a in m['audio'])}] · {m['duration']:.1f}s")
                if not args.dry_run:
                    manifest_path.write_text(json.dumps({"created": dt.datetime.now().isoformat(timespec="seconds"),
                                                         "source": [str(Path(i).expanduser().resolve()) for i in args.inputs],
                                                         "media": media}, ensure_ascii=False, indent=1))

            elif step == "audio":
                for m in media:
                    for a in m.get("audio", []):
                        dst = out / "audio" / f"{m['name']}_a{a['index'] + 1}.wav"
                        if not args.dry_run:
                            dst.parent.mkdir(parents=True, exist_ok=True)
                        if not dst.exists():
                            run.sh(["ffmpeg", "-nostdin", "-v", "error", "-y", "-i", m["file"], "-map", f"0:a:{a['index']}",
                                    "-c:a", "pcm_s24le", "-ar", "48000", dst])
                        add_out(m["name"], "audio", dst)
                        if not args.dry_run:
                            r = subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", "-i", str(dst), "-af", "ebur128=framelog=quiet:peak=true",
                                                "-f", "null", "-"], capture_output=True, text=True)
                            tail = r.stderr[r.stderr.rfind("Summary:"):]
                            def grab(key):  # summary lines: "I:  -20.1 LUFS", "Peak:  -1.2 dBFS"
                                for line in tail.splitlines():
                                    k, _, v = line.strip().partition(":")
                                    if k == key and v.strip():
                                        return v.split()[0]
                            a["loudness_lufs"] = float(grab("I") or "nan")
                            a["true_peak_dbfs"] = float(grab("Peak") or "nan")
                            run.log(f"  · {dst.name}: {a['loudness_lufs']} LUFS, peak {a['true_peak_dbfs']} dBFS")

            elif step == "transcribe":
                for m in media:
                    if not m.get("audio"):
                        continue
                    tdir = out / "transcripts" / m["name"]
                    cmd = [AUDIO_AI, "python", TRANSCRIBE, m["file"], "--out", tdir, "--quiet"]
                    if args.language:
                        cmd += ["--language", args.language]
                    if args.align:
                        cmd.append("--align")
                    res = run.sh(cmd, capture=True)
                    if res:
                        info = json.loads(res.strip().splitlines()[-1])
                        run.log(f"  · {m['name']}: {info['words']} words, {info['cues']} subtitles, {info['speed_x']}x realtime")
                    add_out(m["name"], "transcript", tdir)

            elif step == "silence":
                for m in media:
                    if not m.get("audio"):
                        continue
                    sdir = out / "timelines"
                    if not args.dry_run:
                        sdir.mkdir(parents=True, exist_ok=True)
                    base = ["uv", "run", "--project", MEDIA_ENV, "--frozen", "auto-editor", m["file"], "--margin", args.margin, "--no-open"]
                    stats = run.sh(base + ["--stats"], capture=True)
                    if stats:
                        (sdir / f"{m['name']}.silence-stats.txt").write_text(stats)
                    for ex, ext in [("resolve", "fcpxml"), ("premiere", "xml"), ("kdenlive", "kdenlive"), ("v3", "v3")]:
                        dst = sdir / f"{m['name']}.suggested-cuts.{ext}"
                        run.sh(base + ["--export", ex, "-o", dst])
                        add_out(m["name"], f"timeline_{ex}", dst)
                    if stats:
                        cuts = next((l for l in stats.split("cuts:")[-1].splitlines() if "amount" in l), "").split(":")[-1].strip()
                        run.log(f"  · {m['name']}: {cuts} silent stretches that could be cut (margin {args.margin})")

            elif step == "scenes":
                for m in media:
                    if not m.get("video"):
                        continue
                    sdir = out / "scenes" / m["name"]
                    run.sh(["uv", "run", "--project", MEDIA_ENV, "--frozen", "scenedetect", "-i", m["file"], "-o", sdir, "-q",
                            "detect-adaptive", "list-scenes", "-q", "save-images", "-n", "1"])
                    if not args.dry_run:
                        csv = next(sdir.glob("*-Scenes.csv"), None)
                        n = max(0, len(csv.read_text().splitlines()) - 2) if csv else 0
                        m["scenes"] = n
                        run.log(f"  · {m['name']}: {n} scene(s)")
                    add_out(m["name"], "scenes", sdir)

            elif step == "proxies":
                for m in media:
                    if not m.get("video"):
                        continue
                    dst = out / "proxies" / f"{m['name']}_proxy_720.mov"  # MOV + PCM: opens in Resolve (AAC does not decode on Linux)
                    if not args.dry_run:
                        dst.parent.mkdir(parents=True, exist_ok=True)
                    if dst.exists():
                        continue
                    v = m["video"]
                    scale = "scale=-2:720" if v["width"] >= v["height"] else "scale=720:-2"
                    if v["hdr"]:  # readable SDR proxy; the HDR original stays untouched
                        scale = "zscale=t=linear:npl=100,format=gbrpf32le,zscale=p=bt709,tonemap=hable,zscale=t=bt709:m=bt709:r=tv,format=yuv420p," + scale
                    run.sh(["ffmpeg", "-nostdin", "-v", "error", "-y", "-i", m["file"], "-map", "0:v:0", "-map", "0:a?",
                            "-vf", scale, "-c:v", "h264_nvenc", "-preset", "p5", "-cq", "26", "-pix_fmt", "yuv420p",
                            "-c:a", "pcm_s16le", dst])
                    add_out(m["name"], "proxy", dst)

            elif step == "thumbs":
                for m in media:
                    if not m.get("video") or not m.get("duration"):
                        continue
                    tdir = out / "thumbs"
                    if not args.dry_run:
                        tdir.mkdir(parents=True, exist_ok=True)
                    for pct in (10, 50, 90):
                        dst = tdir / f"{m['name']}_{pct:02d}.jpg"
                        run.sh(["ffmpeg", "-nostdin", "-v", "error", "-y", "-ss", f"{m['duration'] * pct / 100:.2f}", "-i", m["file"],
                                "-frames:v", "1", "-vf", "scale=-2:540", "-q:v", "3", dst])
                        add_out(m["name"], "thumb", dst)
                    sheet = tdir / f"{m['name']}_sheet.jpg"
                    step_s = max(1.0, m["duration"] / 12)
                    run.sh(["ffmpeg", "-nostdin", "-v", "error", "-y", "-i", m["file"], "-vf",
                            f"fps=1/{step_s:.3f},scale=480:-2,tile=4x3", "-frames:v", "1", "-q:v", "4", sheet], check=False)
                    add_out(m["name"], "contact_sheet", sheet)

            elif step == "resolve":
                for m in media:
                    if not m.get("video"):
                        continue
                    if not m.get("resolve_needs"):
                        run.log(f"  · {m['name']}: already opens in Resolve, no conversion")
                        continue
                    v = m["video"]
                    dst = out / "resolve_ready" / f"{m['name']}.mov"
                    if not args.dry_run:
                        dst.parent.mkdir(parents=True, exist_ok=True)
                    if dst.exists():
                        continue
                    if v["bit_depth"] >= 10:
                        venc = ["-c:v", "dnxhd", "-profile:v", "dnxhr_hqx", "-pix_fmt", "yuv422p10le"]
                    elif v["width"] <= 1920:
                        venc = ["-c:v", "dnxhd", "-profile:v", "dnxhr_hq", "-pix_fmt", "yuv422p"]
                    else:
                        venc = ["-c:v", "dnxhd", "-profile:v", "dnxhr_sq", "-pix_fmt", "yuv422p"]
                    color = []
                    for opt, key in [("color_primaries", "color_primaries"), ("color_trc", "color_transfer"), ("colorspace", "color_space")]:
                        if v.get(key) and v[key] != "unknown":
                            color += [f"-{opt}", v[key]]
                    run.log(f"  · {m['name']}: {'; '.join(m['resolve_needs'])} → {venc[3]}")
                    part = dst.with_suffix(".part.mov")
                    run.sh(["ffmpeg", "-nostdin", "-v", "error", "-y", "-i", m["file"], "-map", "0:v:0", "-map", "0:a?",
                            *venc, *color, "-c:a", "pcm_s24le", part])
                    if not args.dry_run:
                        part.rename(dst)
                    add_out(m["name"], "resolve_ready", dst)

            elif step == "stems":
                for m in media:
                    if not m.get("audio"):
                        continue
                    wavs = sorted((out / "audio").glob(f"{m['name']}_a*.wav")) if not args.dry_run else []
                    src = wavs[0] if wavs else Path(m["file"])
                    run.sh([AUDIO_AI, "demucs", "--two-stems=vocals", "-n", "htdemucs", "-d", "cuda", "-o", out / "stems", src])
                    add_out(m["name"], "stems", out / "stems" / "htdemucs" / src.stem)

            elif step == "report":
                if args.dry_run:
                    print("  [dry-run] would write report.md and outputs.json")
                    continue
                lines = [f"# Report — {label}", "", f"Made on {dt.datetime.now():%Y-%m-%d %H:%M} · {len(media)} media file(s)",
                         f"Originals untouched. Output: `{out}`", "",
                         "| File | Duration | Video | Audio | Loudness | Resolve |", "|---|---|---|---|---|---|"]
                for m in media:
                    v = m.get("video")
                    vd = f"{v['codec']} {v['width']}x{v['height']} {v['fps']} fps {v['bit_depth']}-bit{' HDR' if v['hdr'] else ''}" if v else "—"
                    ad = ", ".join(f"{a['codec']} {a['channels']}ch" for a in m.get("audio", [])) or "—"
                    ld = ", ".join(f"{a.get('loudness_lufs', '?')} LUFS" for a in m.get("audio", [])) or "—"
                    rs = "convert: " + "; ".join(m["resolve_needs"]) if m.get("resolve_needs") else "ok"
                    lines.append(f"| {m['name']} | {m.get('duration', 0):.1f}s | {vd} | {ad} | {ld} | {rs} |")
                # index of what is in the folder (includes results from earlier runs)
                outputs = {}
                kinds = {"audio": "audio", "transcripts": "transcript", "timelines": "timeline", "scenes": "scenes",
                         "proxies": "proxy", "thumbs": "thumb", "resolve_ready": "resolve_ready", "stems": "stems"}
                for m in media:
                    for sub, kind in kinds.items():
                        d = out / sub
                        if not d.exists():
                            continue
                        hits = sorted(p for p in d.rglob("*") if p.is_file() and (p.stem.startswith(m["name"] + ".") or
                                      p.stem.startswith(m["name"] + "_") or p.stem.startswith(m["name"] + "-") or
                                      p.stem == m["name"] or m["name"] in p.parent.name.split("_a")[0:1]))
                        if hits:
                            outputs.setdefault(m["name"], {})[kind] = [str(p) for p in hits]
                for m in media:
                    lines += ["", f"## {m['name']}", ""]
                    for kind, paths in outputs.get(m["name"], {}).items():
                        lines.append(f"- **{kind}**: " + ", ".join(f"`{Path(p).relative_to(out) if str(p).startswith(str(out)) else p}`" for p in paths))
                    tj = out / "transcripts" / m["name"] / f"{m['name']}.json"
                    if tj.exists():
                        segs = json.loads(tj.read_text())["segments"]
                        text = " ".join(s["text"] for s in segs)
                        lines += ["", "**Transcript (start):**", "", "> " + (text[:700] + ("…" if len(text) > 700 else ""))]
                        long_pauses = [(a["end"], b["start"]) for a, b in zip(segs, segs[1:]) if b["start"] - a["end"] > 2.0]
                        if long_pauses:
                            lines += ["", f"**Pauses > 2 s between lines ({len(long_pauses)}):** " +
                                      ", ".join(f"{p[0]:.1f}→{p[1]:.1f}s" for p in long_pauses[:15]) +
                                      (" …" if len(long_pauses) > 15 else ""),
                                      "", "_Cut candidates — review first: they may be demos without speech._"]
                    if m.get("scenes") is not None:
                        lines.append(f"\n**Scenes detected:** {m['scenes']}")
                (out / "report.md").write_text("\n".join(lines) + "\n")
                (out / "outputs.json").write_text(json.dumps({"out": str(out), "steps": steps, "media": media, "outputs": outputs},
                                                             ensure_ascii=False, indent=1))
                run.log("  · report.md and outputs.json")
            if media and not args.dry_run and step not in ("ingest",):
                manifest_path.write_text(json.dumps({"created": dt.datetime.now().isoformat(timespec="seconds"),
                                                     "source": [str(Path(i).expanduser().resolve()) for i in args.inputs],
                                                     "media": media}, ensure_ascii=False, indent=1))
        except Exception as e:  # a failing step does not stop the others
            run.errors.append(f"{step}: {e}")
            run.log(f"  ✘ {step}: {e}")
        run.log(f"  ({time.time() - t0:.1f}s)")

    run.log(f"{'✔' if not run.errors else '!'} finished in {time.time() - t_all:.1f}s · {len(run.errors)} error(s) · {out}")
    sys.exit(1 if run.errors else 0)


if __name__ == "__main__":
    main()
