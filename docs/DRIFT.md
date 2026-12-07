# Drift: editing with an AI agent

[Drift](https://github.com/CutWire-Studios/Drift) (CutWire Studios, GPL-3.0) is a free, open-source video editor
built with Qt 6 and FFmpeg. What makes it special here: it ships an **MCP server**, so a coding agent can drive the
editor the way you would, from importing media to exporting the final file.

## Install and connect

```bash
./install.sh drift                               # latest AppImage into ~/Applications, checked against SHA256SUMS
claude mcp add --scope user drift -- ~/Applications/Drift-<version>-x86_64.AppImage --mcp-stdio
```
For Codex, add the same command under `[mcp_servers.drift]` in `~/.codex/config.toml`. The connection is stdio on
your machine: nothing listens on the network.

If the agent says "Drift MCP is off", open Drift with *Agent access* on, or let the agent start its own instance with
`launch_instance`.

## How an agent works with it

| Tool | What for |
|---|---|
| `catalog` / `search` | find the operation it needs (`catalog({guide:true})` returns the full guide) |
| `toolbox` | the JSON schema of each operation |
| `apply` | run a batch of operations (one batch = one undo step) |
| `inspect` | project state: clips, tracks, export jobs |
| `capture` / `frames` / `activity` | look at the result: a still, a contact sheet, where things change |
| `launch_instance` / `close_instance` | an **isolated** editor, so your open session is never touched |

What was tested end to end on Drift 0.9.4: importing media, placing clips, splitting and deleting a stretch and
closing the gap, a crossfade, a text track, exporting a 1080p MP4 with AAC, saving and reopening.

Lessons from that test:
- use `atomic:true` in `apply` for edit batches; ids created in a batch cannot be used in the same batch;
- `wait_idle` does not run inside `apply`: poll `export_status` instead;
- after `load_project` the project shows as modified, so `close_instance` asks for `discard:true`.

`Automation/Drift/drift_mcp.py` is a tiny MCP client for scripts and tests without an agent:
```bash
python3 drift_mcp.py '[["launch_instance", {"headless": true}], ["instances", {}]]'
python3 drift_mcp.py --instance <id> '[["inspect", {"clips": true}]]'
```

## Templates

A `.drift` project is a compressed binary that stores absolute paths, so the repo does not ship any: you make your
own once and reuse them. Ask the agent, for example:

> Render my brand's intro, lower third and outro (`creative-studio render-brand my-brand`), then in an isolated Drift
> instance create a 1920×1080 30 fps project with the intro at 0 s, the lower third on a track above at 8 s and the
> outro at the end, and save it as `~/CreativeStudio/Templates/Drift/youtube-16x9.drift`.

Do the same at 1080×1920 for `shorts-9x16.drift`. From then on, `creative-studio create-project youtube "Title" --drift`
copies the right template into the new project. Open a template and *Save As* into the project before editing it.

## Drift or Resolve?

| Use **Drift** when... | Use **Resolve** when... |
|---|---|
| an agent can do the edit: cuts from the transcript, text, captions, transitions, export | you need color grading, HDR, Fusion or Fairlight |
| quick Shorts/Reels, burned-in captions, highlights | finishing a long video with a careful mix |
| you want AAC straight out of the editor | the footage is already in `resolve_ready/` |

They work well together: the agent makes the rough cut in Drift, and Resolve gets the result (or the originals plus
an FCPXML from `prepare-video --silence`) for color and mixing.

Drift's own AI add-ons (transcription, noise reduction, depth, a small local LLM) are packaged in its own formats and
are not shared with ComfyUI or Faster Whisper.
