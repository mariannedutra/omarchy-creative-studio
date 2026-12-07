# HyperFrames — templates

HyperFrames 0.10.17 (HeyGen, Apache-2.0), pinned in `package.json` / `package-lock.json`. Compositions are HTML +
GSAP 3.15 (Webflow's "no charge" license, commercial use allowed). Renders with the system Chrome and FFmpeg.
Telemetry is **off** in the studio's scripts (`HYPERFRAMES_NO_TELEMETRY=1`). Avoid `share`/`publish`/`auth`: they send
your video to HeyGen's servers.

| Template | Use | Background |
|---|---|---|
| `intro` | opening title, 5 s | solid |
| `outro` | closing screen with YouTube end-screen areas, 8 s | solid |
| `lower-third` | name + role, 6 s | **transparent** |
| `captions` | word-by-word captions (data in `WORDS`) | **transparent** |
| `kinetic-type` | kinetic typography, 6 s | solid |
| `logo-reveal` | stroke → fill → wordmark, 4 s | solid |
| `tech-compare` | technology comparison table, 8 s | solid |
| `product-showcase` | product, highlights and price, 8 s | solid |
| `social-post` | hook + CTA with a progress bar, 6 s | solid |

They all use `vmin` and `@media (orientation: portrait)`, checked in 16:9, 9:16 and 1:1.

## Use

```bash
cd ~/CreativeStudio/MotionGraphics/HyperFrames
./hf-format social-post portrait ~/CreativeStudio/Projects/YouTube/my-short   # copy into another format
# edit the :root block (brand) and the parts marked CONTENT in index.html
npx hyperframes lint     ~/CreativeStudio/Projects/YouTube/my-short
npx hyperframes snapshot ~/CreativeStudio/Projects/YouTube/my-short --at 1,3
npx hyperframes render   ~/CreativeStudio/Projects/YouTube/my-short -o short.mp4
```

Or the shortcut: `creative-studio render-template hyperframes <template> <format> [output]`.

**For Resolve/Drift with transparency:** `--format mov` → ProRes 4444 with alpha (`yuva444p12le`), or
`--format png-sequence`. **4K:** `--resolution 4k` on the same 16:9 composition. **GPU:** `--gpu` uses NVENC for MP4.

Measured on an RTX 5070: 5 s intro at 1080p → 13 s; 6 s lower third in ProRes 4444 → 9 s.

**Fonts:** a font that is not installed on the system needs an `@font-face` pointing at a file inside the template
(the linter refuses it otherwise). See `Templates/Brands/example`.

## HyperFrames skills for agents
The project ships agent skills (`/hyperframes`, `/hyperframes-cli`…). Installing them is your call:
`npx hyperframes skills update` (they load in a new agent session).
