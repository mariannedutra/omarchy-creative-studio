# Motion Canvas — code animation

Motion Canvas 3.17.2 (MIT). Its last release was February 2025: it works, but the project is quiet. Use it for code
with transitions between versions; for everything else prefer HyperFrames or Manim.

```bash
npm start              # editor at http://127.0.0.1:9000 (local only)
node render.mjs        # headless render → output/project.mp4 (--size 1080x1920 for vertical)
```
`render.mjs` starts Vite, opens the editor in headless Chrome and clicks Render (3.x has no render CLI).
Default resolution and fps live in `src/project.meta`. Exporter: `@motion-canvas/ffmpeg`.
