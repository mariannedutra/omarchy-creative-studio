# MotionGraphics — code to video

| Folder | Tool | Environment |
|---|---|---|
| `HyperFrames/` | HyperFrames 0.10.17 + GSAP 3.15 | `package.json` + lockfile (exact versions) |
| `Remotion/studio/` | Remotion 4.0.548 + React 19 | `package.json` + lockfile |
| `Manim/` | Manim CE 0.22.1 | `uv` (`pyproject.toml` + `uv.lock`, local `.venv`) |
| `MotionCanvas/` | Motion Canvas 3.17.2 + Vite 5 | `package.json` + lockfile |

Nothing is installed globally (`./install.sh envs` runs `npm ci` and `uv sync --frozen` in each folder). To render any
of them through one command: `creative-studio render-template list`. Each folder has its own README.

`./install.sh integrate` copies these folders into `~/CreativeStudio/MotionGraphics/` once; after that they are
yours to edit (a later `git pull` does not touch your copies).

**npm notes:** npm 12 blocks install scripts by default. Only `esbuild` needs to run (Motion Canvas, for Vite). The
other warnings (`@ffmpeg-installer`, `@ffprobe-installer`) can be ignored: the system FFmpeg is used.
