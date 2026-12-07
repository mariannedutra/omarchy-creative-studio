"""transcribe.py — local transcription (Faster Whisper on the GPU) with subtitles ready for editing.

Usage (always through the wrapper, which sets up the CUDA libraries):
    ~/CreativeStudio/Automation/envs/audio-ai/run python transcribe.py <media> [options]
    (or simply: creative-studio generate-subtitles <media>)

Outputs in <out>/ (default: ~/CreativeStudio/Exports/transcripts/<name>/), never next to the original:
    <name>.json        segments + words with timings (the source of truth for the other scripts)
    <name>.srt / .vtt  subtitles with reading rules (lines ≤ 42 characters, ≤ 2 lines, ≤ 6 s)
    <name>.words.srt   one word per subtitle (for word-by-word animation in Resolve/Drift)
    <name>.txt         plain text
    <name>.words.js    a WORDS constant for the HyperFrames `captions` template
"""
import argparse
import json
import os
import subprocess
import sys
import tempfile
import time
from pathlib import Path

DEFAULT_OUT = Path(os.environ.get("CREATIVE_STUDIO_DIR", Path.home() / "CreativeStudio")) / "Exports/transcripts"


def ts(t, sep=","):
    t = max(0.0, t)
    h, rem = divmod(int(round(t * 1000)), 3600_000)
    m, rem = divmod(rem, 60_000)
    s, ms = divmod(rem, 1000)
    return f"{h:02d}:{m:02d}:{s:02d}{sep}{ms:03d}"


def extract_audio(src, dst):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(src), "-vn", "-ac", "1", "-ar", "16000", str(dst)], check=True)


def run_faster_whisper(wav, args):
    from faster_whisper import WhisperModel
    model = WhisperModel(args.model, device=args.device, compute_type=args.compute_type)
    segs, info = model.transcribe(str(wav), language=args.language, word_timestamps=True, vad_filter=True,
                                  beam_size=5, initial_prompt=args.prompt)
    out = []
    for s in segs:
        out.append({"start": s.start, "end": s.end, "text": s.text.strip(),
                    "words": [{"word": w.word.strip(), "start": w.start, "end": w.end, "prob": round(w.probability, 3)}
                              for w in (s.words or [])]})
        if not args.quiet:
            print(f"  [{ts(s.start)}] {s.text.strip()[:100]}", file=sys.stderr)
    return out, info.language, info.duration


def run_whisperx_align(wav, segments, language, device):
    import whisperx
    audio = whisperx.load_audio(str(wav))
    model_a, meta = whisperx.load_align_model(language_code=language, device=device)
    res = whisperx.align([{"start": s["start"], "end": s["end"], "text": s["text"]} for s in segments],
                         model_a, meta, audio, device, return_char_alignments=False)
    out = []
    for s in res["segments"]:
        words = [{"word": w["word"], "start": w.get("start"), "end": w.get("end"), "prob": round(w.get("score", 0), 3)}
                 for w in s.get("words", [])]
        # words without timing (numbers, symbols) borrow their neighbor's
        for i, w in enumerate(words):
            if w["start"] is None:
                prev = words[i - 1]["end"] if i else s["start"]
                w["start"], w["end"] = prev, prev
        out.append({"start": s["start"], "end": s["end"], "text": s["text"].strip(), "words": words})
    return out


def build_cues(words, max_chars=42, max_lines=2, max_dur=6.0, max_gap=0.8):
    """Group words into readable subtitles: break on punctuation, pauses, length or duration."""
    cues, cur = [], []

    def flush():
        if cur:
            cues.append({"start": cur[0]["start"], "end": cur[-1]["end"], "words": list(cur)})
            cur.clear()

    limit = max_chars * max_lines - 6  # slack so the word wrap fits in 2 lines
    for w in words:
        if cur:
            text_len = len(" ".join(x["word"] for x in cur + [w]))
            gap = w["start"] - cur[-1]["end"]
            if text_len > limit or w["end"] - cur[0]["start"] > max_dur or gap > max_gap:
                flush()
        cur.append(w)
        if w["word"].endswith((".", "?", "!")) and len(cur) > 2:
            flush()
    flush()
    for c in cues:  # split into up to 2 balanced lines
        words_txt = [x["word"] for x in c["words"]]
        full = " ".join(words_txt)
        if len(full) <= max_chars:
            c["text"] = full
        else:
            # pick the break whose longest line is as short as possible
            best, best_key = full, (10**9, 10**9)
            for i in range(1, len(words_txt)):
                a, b = " ".join(words_txt[:i]), " ".join(words_txt[i:])
                key = (max(len(a), len(b)), abs(len(a) - len(b)))
                if key < best_key:
                    best, best_key = a + "\n" + b, key
            c["text"] = best
    for a, b in zip(cues, cues[1:]):  # avoid overlaps and leave a small gap
        a["end"] = min(max(a["end"], a["start"] + 0.7), b["start"] - 0.04) if b["start"] > a["start"] + 0.74 else a["end"]
    return cues


def write_srt(path, cues):
    with open(path, "w") as f:
        for i, c in enumerate(cues, 1):
            f.write(f"{i}\n{ts(c['start'])} --> {ts(c['end'])}\n{c['text']}\n\n")


def write_vtt(path, cues):
    with open(path, "w") as f:
        f.write("WEBVTT\n\n")
        for c in cues:
            f.write(f"{ts(c['start'], '.')} --> {ts(c['end'], '.')}\n{c['text']}\n\n")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("media")
    ap.add_argument("--out", type=Path, help="output folder (default: Exports/transcripts/<name>)")
    ap.add_argument("--language", default=None, help="spoken language, e.g. en, pt (default: detect)")
    ap.add_argument("--model", default="large-v3", help="large-v3 (default), medium, small...")
    ap.add_argument("--device", default="cuda")
    ap.add_argument("--compute-type", default="float16")
    ap.add_argument("--align", action="store_true", help="refine word timings with WhisperX (wav2vec2)")
    ap.add_argument("--prompt", help="vocabulary/context (names, technical terms)")
    ap.add_argument("--max-chars", type=int, default=42)
    ap.add_argument("--offset", type=float, default=0.0, help="add this many seconds to every timing")
    ap.add_argument("--quiet", action="store_true")
    args = ap.parse_args()

    src = Path(args.media).expanduser().resolve()
    if not src.exists():
        sys.exit(f"✘ not found: {src}")
    name = src.stem
    out = (args.out or DEFAULT_OUT / name).expanduser().resolve()
    if out == src.parent:
        sys.exit("✘ the output cannot be the original's folder")
    out.mkdir(parents=True, exist_ok=True)

    t0 = time.time()
    with tempfile.TemporaryDirectory() as td:
        wav = Path(td) / "audio.wav"
        extract_audio(src, wav)
        segments, lang, duration = run_faster_whisper(wav, args)
        if args.align:
            segments = run_whisperx_align(wav, segments, lang, args.device)
    if args.offset:
        for s in segments:
            s["start"] += args.offset; s["end"] += args.offset
            for w in s["words"]:
                w["start"] += args.offset; w["end"] += args.offset

    words = [w for s in segments for w in s["words"] if w["word"]]
    cues = build_cues(words, max_chars=args.max_chars)
    data = {"source": str(src), "language": lang, "duration": duration, "model": args.model,
            "aligned": bool(args.align), "created": time.strftime("%Y-%m-%dT%H:%M:%S"), "segments": segments}
    (out / f"{name}.json").write_text(json.dumps(data, ensure_ascii=False, indent=1))
    write_srt(out / f"{name}.srt", cues)
    write_vtt(out / f"{name}.vtt", cues)
    write_srt(out / f"{name}.words.srt", [{"start": w["start"], "end": max(w["end"], w["start"] + 0.08), "text": w["word"]} for w in words])
    (out / f"{name}.txt").write_text("\n".join(s["text"] for s in segments) + "\n")
    js = ",\n".join(f'  {{ w: {json.dumps(w["word"], ensure_ascii=False)}, s: {w["start"]:.2f}, e: {w["end"]:.2f} }}' for w in words)
    (out / f"{name}.words.js").write_text(f"const WORDS = [\n{js}\n];\n")
    el = time.time() - t0
    print(json.dumps({"ok": True, "out": str(out), "duration_s": round(duration, 1), "elapsed_s": round(el, 1),
                      "speed_x": round(duration / el, 1) if el else None, "segments": len(segments),
                      "words": len(words), "cues": len(cues)}, ensure_ascii=False))


if __name__ == "__main__":
    main()
