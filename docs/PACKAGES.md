# Packages and decisions

What gets installed, from where, and what was left out on purpose. Versions are the ones tested (December 2026).
Order of preference: the official Arch repositories, then the AUR (review the PKGBUILD yay shows you), then the
project's own release. Nothing goes into the global Python or npm: every tool lives in its own environment with a
lockfile, so a reinstall gives you the same versions.

## Apps

| App | Tested version | From | Why |
|---|---|---|---|
| DaVinci Resolve | 21.1.1 (free) | Omarchy menu: Install > Editing | color, Fairlight, Fusion, finishing. Not installed by this repo: Omarchy already has an installer for it |
| Drift | 0.9.4 | GitHub release AppImage (`install.sh drift`) | an editor that AI agents can drive over MCP; exports AAC |
| Kdenlive | 26.08.3 | extra | open-source editor, handy for quick jobs and proxies |
| LosslessCut | 3.70.2 | AUR `losslesscut-bin` (official binary, MIT) | cuts and trims without re-encoding |
| HandBrake | 1.11.2 | extra | conversion and compression presets |
| OBS Studio | 33.0.3 | extra (ships with Omarchy) | screen and camera recording |
| Blender | 5.3.0 | extra | 3D, Grease Pencil, VSE; Cycles with OptiX/CUDA |
| Krita | 6.0.5 | extra | illustration and frame-by-frame animation |
| Inkscape | 1.4.4 | extra | vectors, logos, SVG for HyperFrames |
| Glaxnimate | 0.6.0 | extra | animated vectors, Lottie export |
| OpenToonz | 1.8.0 | extra | traditional 2D animation |
| Synfig Studio | 1.4.5 | extra | vector 2D animation with bones |
| Friction | 1.0.0 | AUR `friction` (builds Skia from source) | vector motion graphics, After Effects-style |
| FFmpeg | 9.1 | extra | everything goes through it; NVENC h264/hevc/av1 |
| Inter, Montserrat | 4.1, 9.000 | extra (`inter-font`, `otf-montserrat`) | body fonts for templates (OFL-1.1) |

## Code to video (`npm ci` / `uv sync` from lockfiles)

| Tool | Version | License | Note |
|---|---|---|---|
| HyperFrames | 0.10.17 | Apache-2.0 | HTML + GSAP → video with the system Chrome; telemetry off in the scripts |
| Remotion | 4.0.548 | Remotion license | free up to 3 people; data templates only |
| Manim CE | 0.22.1 | MIT | no LaTeX needed |
| Motion Canvas | 3.17.2 | MIT | quiet since Feb 2025, still works |

## Automation and AI (uv environments)

| Tool | Version | Environment | License |
|---|---|---|---|
| Faster Whisper | 1.2.1 (CTranslate2 4.9.2, GPU) | `Automation/envs/audio-ai` | MIT |
| WhisperX | 3.8.6 (PyTorch 2.8.0+cu128) | `audio-ai` | BSD-2 |
| Demucs | 4.1.0 | `audio-ai` | MIT |
| auto-editor | 31.11.0 | `Automation/envs/media` | Unlicense |
| PySceneDetect | 0.7.4 | `media` | BSD-3 |
| ComfyUI | v0.47.0 (git tag; PyTorch 2.14.1+cu130) | `AI/envs/comfyui` | GPL-3.0; 127.0.0.1 only |
| ComfyUI-Manager | 4.5 | `comfyui` | off by default (`comfyui.sh start --manager`) |

## Left out on purpose

| Software | Why |
|---|---|
| Natron | last release (2.5.0) in 2022 and a stale AUR package. Use Fusion inside Resolve or Blender's compositor |
| OpenKatana | promising agent-driven editor, but a single author at v0.1.3 with no independent reviews yet |
| StoryToolkitAI | no Linux build, needs Resolve Studio; the prepare-video pipeline covers transcription and cuts |
| Ultimate Vocal Remover | Demucs does the same job from the command line |
| Inochi2D (Creator/Session) | needs a layered rig built by hand; development paused at 0.8 |
| FreeMoCap | full-body 3D mocap (AGPL-3.0): little use for 2D characters |
| MuseTalk | lip sync; the weights' license is ambiguous |
| LivePortrait | tested: mouths and hair deform on anything beyond tiny motions |
| Local video generation by default | Wan 2.2 5B is 720p and ~5 s; 14B does not fit in 12 GB. Still in the catalog as optional/experimental |
| CUDA toolkit | not needed: PyTorch brings the CUDA runtime inside each environment |
