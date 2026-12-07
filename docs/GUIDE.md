# Guide

Daily use, the workflows the studio was built around, and the problems that actually came up while building it.

- [The studio folder](#the-studio-folder)
- [Daily use](#daily-use)
- [Workflows](#workflows): Resolve on Linux · preparing recordings · subtitles · code to video · brand kit · local AI · Drift with an agent · music and sound
- [GPU and VRAM](#gpu-and-vram)
- [Troubleshooting](#troubleshooting)

## The studio folder

`./install.sh integrate` creates `~/CreativeStudio` (or `$CREATIVE_STUDIO_DIR`). Some folders are **links to this
repo**: they hold code and update with `git pull`. The rest is **yours**: projects, assets, models and renders that
the repo never touches.

```
~/CreativeStudio
├── Projects/        YouTube/, Clients/, Experiments/ (create-project), Drift → ~/Videos/Drift Projects if you have it
├── Assets/          Fonts/, Icons/, Overlays/, LUTs/, Music/, SoundEffects/, Images/, Videos/ (links to your footage)
├── Templates/       Brands/<brand>/ (HyperFrames intro, lower third, outro) · Drift/ (your .drift templates)
├── MotionGraphics/  HyperFrames/, Remotion/, Manim/, MotionCanvas/ (starter projects, yours to edit)
├── AI/              ComfyUI/ (pinned checkout), Models/ (weights + catalog), Inputs/, Outputs/, envs/
├── Automation/      Pipelines/ Transcription/ Resolve/ Drift/ → repo · envs/ (uv environments)
├── Exports/         templates/, prepare-video/, transcripts/
├── Backups/         studio/ (backup-studio), resolve/ (CreativeStudio_Backup in Resolve)
└── Scripts/         → repo (every command behind the menu)
```

## Daily use

| Keys / command | What it does |
|---|---|
| `Super+Ctrl+G` / `creative-studio` | the menu: open apps, render templates, local AI, automation, diagnostics |
| `creative-studio apps` | which apps are installed |
| `creative-studio diag` | read-only check of everything (✔ / ! / ✘) |
| `creative-studio gpu [--full]` | GPU, NVENC, VA-API, and with `--full` an encode test and Blender's CUDA/OptiX |
| `creative-studio <command> ...` | any script in `Scripts/`: `prepare-video`, `generate-subtitles`, `render-template`, `render-brand`, `export-aac`, `media-info`, `create-project`, `comfy-run`, `comfyui`, `manage-models`, `fetch-assets`, `gen-overlays`, `backup-studio`, `update-studio` |
| `resolve-prep` / `resolve-status` | get footage ready for DaVinci Resolve |

Every script answers `--help`. None of them overwrites a file: when the output exists, they add `-2`, `-3`... or skip.
`update-studio` only **checks** for updates and prints the command for each one; nothing is updated behind your back.

## Workflows

### DaVinci Resolve on Linux
Resolve on Linux (free and Studio) **cannot decode or encode AAC**, so phone and camera clips import silent, and the
free version cannot render H.264/H.265. The studio works around both:

1. Put new footage in `~/Videos/<section>/_inbox/<topic>/` (sections: `a-roll`, `b-roll`, `animation`).
2. `resolve-prep` converts each clip to DNxHR (10-bit sources keep 10-bit and their color tags) with PCM audio in
   `resolve_ready/<topic>/`, and only then moves the original to `originals/`. `resolve-status` shows what is ready.
3. Edit in Resolve. Export MOV (DNxHR or ProRes) with PCM audio.
4. `creative-studio export-aac export.mov --normalize` makes the delivery MP4: H.264 (NVENC), AAC on every audio
   track, loudness at -14 LUFS / -1 dBTP for YouTube and social media.

Prefer your own folder names? Set `VIDEOS_DIR`, `RESOLVE_SECTIONS`, `RESOLVE_INBOX` and `RESOLVE_ORIGINALS`.

**Resolve menu scripts:** after Resolve has opened once, `./install.sh integrate` adds `CreativeStudio_Backup` (exports
every project as `.drp` into `Backups/resolve/`) and `CreativeStudio_Probe` to **Workspace > Scripts > Edit**. Free
Resolve gives these scripts no way to print, so read their result with `resolve-script-output`. Details:
[Automation/Resolve/README.md](../Automation/Resolve/README.md).

### Preparing a folder of recordings
```bash
creative-studio prepare-video ~/Videos/a-roll/_inbox/interview --subtitles --silence --scenes --proxies --dry-run
```
It only reads the originals and writes everything to `Exports/prepare-video/<name>-<date>/`: a technical probe,
audio as WAV with loudness, transcripts and subtitles, **suggested** cuts as FCPXML / Premiere XML / Kdenlive
timelines (auto-editor), scene changes, 720p proxies, a contact sheet, DNxHR versions for Resolve when needed
(`--resolve`), voice/background stems (`--stems`), and a `report.md` + `outputs.json` an agent can read.

### Subtitles
```bash
creative-studio generate-subtitles video.mov --language en          # or leave --language out to detect it
```
Faster Whisper large-v3 on the GPU writes `.srt` and `.vtt` with reading rules
(≤ 42 characters, ≤ 2 lines, ≤ 6 s), a word-by-word `.words.srt`, plain text, and `.words.js` for the HyperFrames
`captions` template. `--align` refines word timings with WhisperX; `--prompt "names, jargon"` helps with spelling.

### Code to video
Four engines, one command:
```bash
creative-studio render-template list
creative-studio render-template hyperframes lower-third landscape --alpha    # ProRes 4444 with transparency
creative-studio render-template remotion BarChart portrait --props '{"title":"Sales","data":[{"label":"A","value":10}]}'
creative-studio render-template manim SqlJoin square
```
- **HyperFrames** (HTML + GSAP): intro, outro, lower third, captions, kinetic type, logo reveal, comparison table,
  product showcase, social post. Every template adapts to 16:9, 9:16 and 1:1.
- **Remotion** (React): animated bar and line charts fed by JSON.
- **Manim**: algorithm, SQL, architecture and code walkthrough lessons.
- **Motion Canvas**: code that morphs between versions.

Output goes to `Exports/templates/`. `--alpha` gives ProRes 4444 with transparency, for Resolve and Drift.

### Brand kit
```bash
cp -r ~/CreativeStudio/Templates/Brands/example ~/CreativeStudio/Templates/Brands/my-brand
# edit colors/fonts in :root and the CONTENT blocks; note your brand rules in BRAND.md
creative-studio render-brand my-brand
```
You get intro, lower third (with alpha) and outro in 16:9 and 9:16, ready to drop into any project.

### Local AI images
ComfyUI runs **only on 127.0.0.1** and only while you need it.
```bash
creative-studio comfy-run t2i "a cozy desk with a mechanical keyboard, film photo" --w 1344 --h 768
creative-studio comfy-run edit "make it night, neon reflections" --ref photo.png
creative-studio comfy-run rmbg product.jpg                    # PNG with alpha
creative-studio comfyui open                                  # the full UI in your browser
creative-studio comfyui stop                                  # frees ~10 GB of VRAM
```
Models are listed with their license in [AI-MODELS.md](AI-MODELS.md); `creative-studio manage-models list` shows
the catalog, sizes and what is installed, and downloads are checked against sha256.

**Keeping a character consistent:** `edit` accepts several `--ref` images. Give it one or two reference sheets of
the character and describe the new scene. Check every result: small models drift on details (which arm has the
tattoo, sock colors), and editing one detail can change its mirror image too.

### Drift with an AI agent
[Drift](https://github.com/CutWire-Studios/Drift) (GPL-3.0) is an open-source editor with a built-in MCP server, so an
agent such as Claude Code can import media, cut, add text and transitions, and export. See [DRIFT.md](DRIFT.md).

### Music and sound
If you also use [omarchy-music-studio](https://github.com/mariannedutra/omarchy-music-studio), `integrate` links its
`Exports/` into `Assets/Music/` and its `Samples/` into `Assets/SoundEffects/`, and the menu opens it.
Hand-off format: WAV 48 kHz / 24-bit, peaks at -1 dBTP, named `<project>_<track>_v01.wav`.

## GPU and VRAM

The studio is tuned for NVIDIA (tested on an RTX 5070, 12 GB, Blackwell / sm_120) and never touches the driver.

| Who uses the GPU | How |
|---|---|
| Encoding | ffmpeg `h264_nvenc` / `hevc_nvenc` / `av1_nvenc` (export-aac, proxies, HyperFrames `--gpu`) |
| Blender | Cycles with OptiX or CUDA |
| Transcription | PyTorch cu128 in `Automation/envs/audio-ai` |
| ComfyUI | PyTorch cu130 in `AI/envs/comfyui` (~10 GB with a model loaded) |
| Resolve | CUDA/OpenCL for color and effects (no H.264/H.265 hardware decode on Linux) |

**One heavy thing at a time:** 12 GB do not hold ComfyUI plus a heavy Resolve or Blender session. Run
`creative-studio comfyui stop` before them; `creative-studio gpu` lists who is using VRAM.
The CUDA toolkit is not needed: PyTorch brings its own runtime inside each environment. RTX 50 cards need wheels built
for CUDA ≥ 12.8, which the lockfiles already pin. AMD and Intel GPUs have not been tested: the NVENC and CUDA parts
will not work there as they are.

## Troubleshooting

Every case below happened while building this studio.

| Symptom | Cause | Fix |
|---|---|---|
| Phone video is silent in Resolve | Resolve on Linux cannot decode AAC | `resolve-prep` (DNxHR + PCM) |
| No H.264/H.265 in Resolve's MP4 render | free Resolve on Linux only offers AV1 (NVIDIA) and APV in MP4 | export MOV, then `export-aac` |
| A `.py` script does not show in Workspace > Scripts | that menu only lists **Lua**, only in Comp/Edit/Color/Deliver | the studio's menu scripts are Lua in `Fusion/Scripts/Edit/` |
| Clicking a Resolve script "does nothing" | `print()` goes to /dev/null in free Resolve | read the result with `resolve-script-output` |
| A new Resolve script is not in the menu | the menu is read when Resolve starts | restart Resolve (a script already listed is re-read on every click) |
| Resolve or Blender runs out of VRAM | ComfyUI is loaded (~10 GB) | `creative-studio comfyui stop` |
| PyTorch: "no kernel image is available" | a wheel without sm_120 | needs cu128 or newer (the lockfiles have it) |
| `npx hyperframes` wants another version | run outside `MotionGraphics/HyperFrames` | run it inside the project folder (uses the pinned version) |
| HyperFrames lint: "font family without @font-face" | the font is not installed on the system | put the font file in the template's `assets/` with an `@font-face` |
| `uv run` complains about the lock | `pyproject.toml` and `uv.lock` disagree | `uv lock` in that environment, then test |
| Faster Whisper fails to load CUDA libraries | `LD_LIBRARY_PATH` | always go through `Automation/envs/audio-ai/run` (the scripts do) |
| The menu breaks after editing a script | bash reads a running script lazily | close the menu first, or write a new file and `mv` it in place |
| A GUI opens out of nowhere | Drift's AppImage and `friction` open their window even with `--help`/`--version` | do not call them with those flags from scripts |

General checks: `creative-studio diag` and `creative-studio gpu --full`.
