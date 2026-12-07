# Omarchy Creative Studio

![Omarchy Creative Studio](docs/images/banner.png)

Turn an [Omarchy](https://omarchy.org) machine into a video workstation: editors, motion graphics, animation,
code-to-video templates, local AI images and automation scripts, behind one keyboard-driven menu. It is set up so
you and an AI agent can make videos together, and it works around the rough edges of DaVinci Resolve on Linux.

🇧🇷 [Leia em português](README.pt-BR.md)

<p align="center"><img src="docs/images/menu.png" alt="The creative-studio menu (Super+Ctrl+G)" width="560"></p>

## Why this exists

I make videos about technology, and I wanted to see how far open-source and free tools go on Linux before paying
for anything. The answer was: very far. DaVinci Resolve, Blender, Krita, a new editor that AI agents can drive,
frameworks that turn HTML or Python into video, image models that run on a gaming GPU. But each piece had its own
catch: Resolve on Linux imports phone videos with no sound, Python tools fight over versions, model licenses hide
non-commercial clauses. This repo is what I ended up with after sorting all of that out, as a single install.

It is meant for two kinds of people:

- **If you want to experiment:** open the menu, render a template, generate an image, and follow the
  [first-video tutorial](docs/FIRST-VIDEO.md). There is nothing to buy and no account to create.
- **If you want to produce:** a Resolve workflow that fixes audio and delivery, a brand kit (intro, lower third,
  outro) in 16:9 and 9:16, subtitles on the GPU, and only assets and models you can use in monetized videos.

**Built to work with AI agents.** Everything here is plain text and runs from the command line. Every script has
`--help`, `--dry-run` where it makes sense, and machine-readable output (`prepare-video` writes a `report.md` and
`outputs.json`). The templates are HTML, React and Python an agent can edit, and the [Drift](docs/DRIFT.md) editor
exposes an MCP server, so a coding agent such as Claude Code can import footage, cut, add captions and export.
This studio was built that way.

## What you get

| | |
|---|---|
| **Editing** | DaVinci Resolve (via Omarchy), Drift, Kdenlive, LosslessCut, HandBrake, OBS |
| **Motion & animation** | Blender, Friction, Glaxnimate, Inkscape, Krita, OpenToonz, Synfig |
| **Code to video** | HyperFrames, Remotion, Manim, Motion Canvas, with 15 starter templates in 16:9, 9:16 and 1:1 |
| **Automation** | `prepare-video` (probe, subtitles, cut suggestions, proxies), `resolve-prep`, `export-aac`, Faster Whisper on the GPU |
| **Local AI** | ComfyUI on 127.0.0.1 with text → image, editing with references and background removal; every model allows commercial use. [Models](docs/AI-MODELS.md) |
| **Assets** | Bebas Neue, Caveat, Inter, Montserrat, ~16,000 SVG icons (Lucide, Tabler, Phosphor), film overlays generated locally. [Licenses](docs/ASSET-LICENSES.md) |
| **Omarchy integration** | `creative-studio` menu, `Super+Ctrl+G`, launcher, Resolve menu scripts, `creative-studio diag` |

![Frames rendered by the starter templates](docs/images/templates.png)
<sub>Frames from the starter templates, rendered on a fresh install: HyperFrames intro and comparison table, a
Remotion chart, a Manim SQL lesson, a HyperFrames product card and Motion Canvas code.</sub>

## How it fits together

![Inputs → studio commands → Resolve or Drift → MP4](docs/images/workflow.png)

Your footage, code and prompts go through the studio's commands, and the results land in Resolve or in Drift. Then
`export-aac` makes the file you upload. The originals are only read, never changed.

## Install

```bash
git clone https://github.com/mariannedutra/omarchy-creative-studio.git ~/Projects/omarchy-creative-studio
cd ~/Projects/omarchy-creative-studio
./install.sh
```

Install DaVinci Resolve from the Omarchy menu (**Install > Editing**) and open it once, then run
`./install.sh integrate` again so its menu scripts are added. Run `creative-studio diag`: every line should show ✔.

<details><summary>What <code>creative-studio diag</code> looks like</summary>

![creative-studio diag output](docs/images/diag.png)

</details>

`install.sh` runs these steps in order, and you can run any of them on its own:

| Step | What it does | sudo |
|---|---|---|
| `update` | Full `omarchy-update` first, because installing on an outdated package database is a partial upgrade | yes |
| `packages` | Official repo packages ([why each one](docs/PACKAGES.md)) | yes |
| `aur` | `losslesscut-bin`, `friction` (review the PKGBUILDs yay shows you) | yes |
| `drift` | Latest Drift AppImage into `~/Applications`, checked against its SHA256SUMS | no |
| `integrate` | `~/CreativeStudio` folders, links to this repo, commands, launcher, keybinding, Resolve scripts | no |
| `envs` | Python (uv) and Node (npm) environments from the lockfiles | no |
| `comfyui` | ComfyUI at a pinned tag, reading models from `~/CreativeStudio/AI/Models` | no |
| `models` | The three essential models, 17 GB (asks first) | no |
| `assets` | Fonts, icons and overlays, each with its license | no |
| `verify` | Checks everything | no |

```bash
./install.sh integrate envs   # just the folders, commands and environments, no packages
```

Your files go in `~/CreativeStudio`. Set `CREATIVE_STUDIO_DIR` to use another folder. Code folders there are links
to this repo, so `git pull` updates them; starter projects and templates are copied once and are yours to change.
Nothing is ever overwritten.

## Daily use

| Keys | Command | |
|---|---|---|
| `Super+Ctrl+G` | `creative-studio` | Menu with everything |
| | `creative-studio diag` / `gpu` | Check the setup and the GPU |
| | `resolve-prep` / `resolve-status` | Get footage ready for Resolve |
| | `creative-studio render-brand <brand>` | Your intro, lower third and outro |
| | `creative-studio <script> --help` | Any of the 20 scripts in `Scripts/` |

If `Super+Ctrl+G` is already taken on your machine, the installer skips it and tells you.

**Hardware.** Tested on an NVIDIA RTX 5070 (12 GB). NVENC encoding, Faster Whisper and ComfyUI need an NVIDIA GPU;
the editors and templates run anywhere Omarchy does. Run one heavy thing at a time: `creative-studio comfyui stop`
before a big Resolve or Blender session.

## Docs

- [Guide](docs/GUIDE.md): the studio folder, workflows (Resolve on Linux, recordings, subtitles, code to video,
  brand kit, local AI, Drift, music), GPU and VRAM, troubleshooting
- [Your first video](docs/FIRST-VIDEO.md): from phone clip to upload, step by step
- [Drift and AI agents](docs/DRIFT.md): connecting an agent over MCP, templates, Drift or Resolve
- [Packages and decisions](docs/PACKAGES.md): what is installed, from where, and what was left out on purpose
- [AI models](docs/AI-MODELS.md) and [asset licenses](docs/ASSET-LICENSES.md)

Pairs well with [Omarchy Music Studio](https://github.com/mariannedutra/omarchy-music-studio): when both are
installed, its exports show up in `Assets/Music` and the menu opens it.

## Uninstall

```bash
./uninstall.sh
```

This removes the commands, launcher, keybinding and Resolve scripts, and the links from `~/CreativeStudio` into
this repo, and prints the command to remove the packages. Your projects, assets, models and renders are never
touched.

## License

The code, docs and templates are [MIT](LICENSE). The copy of GSAP inside each HyperFrames template keeps its own no-charge license (commercial use allowed). Downloaded fonts, icons and models keep their own licenses; see
[ASSET-LICENSES.md](docs/ASSET-LICENSES.md) and [AI-MODELS.md](docs/AI-MODELS.md).
