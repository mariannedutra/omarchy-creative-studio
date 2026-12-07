# DaVinci Resolve integration

Resolve installs to `/opt/resolve` (Omarchy menu: Install > Editing > DaVinci Resolve). It works the same with the
free version and Studio, except where noted.

## Menu scripts (free and Studio)
Installed by `./install.sh integrate` into `~/.local/share/DaVinciResolve/Fusion/Scripts/Edit/`, so they show up in
**Workspace > Scripts > Edit**:

| Script | What it does | Changes a project? |
|---|---|---|
| `CreativeStudio_Probe` | edition, version, database, projects, timelines, render codecs | no |
| `CreativeStudio_Backup` | exports every project (root and subfolders) as `.drp` into `~/CreativeStudio/Backups/resolve/` | no |

Read the result with `resolve-script-output`. Why it works this way (checked on Resolve 21.1 free, Linux):
- The Scripts menu only lists **Lua**, in the Comp/Edit/Color/Deliver folders. `.py` files and `Utility` do not show up.
- Lua runs sandboxed: no `io`, no `os.execute`; `print()` goes to /dev/null and `bmd.writestring` writes nothing.
- So the scripts hand back their result through `error()`, between `[CS-BEGIN]` and `[CS-END]`, in `ResolveDebug.txt`.
  The log cuts messages at about 2 KB, so the output has to stay short.
- The backup folder is fixed at install time (`@STUDIO@` is filled in), because that Lua cannot create folders or read
  your environment. A project that is open but never saved is not in the database yet: save it and run the script again.

## Python scripts (Studio only)
External scripting only connects in Studio (Preferences > System > General > External scripting using = Local).
Run them with `/opt/resolve/bin/ResolvePython`:

| Script | What it does | Changes a project? |
|---|---|---|
| `resolve_probe.py` | the same as the Lua probe, as text or `--json` | no |
| `resolve_backup.py` | `.drp` export of chosen projects | no |
| `resolve_import.py --yes` | imports renders/subtitles/alpha into a "Creative Studio" bin | **yes** (only adds) |

## Without the API (FFmpeg only), in `Scripts/`
- `resolve-prep` / `resolve-status`: turn phone and camera footage into DNxHR + PCM that Resolve on Linux edits well.
- `export-aac.sh`: takes Resolve's export (MOV/MP4 with PCM) and makes an MP4 with AAC for YouTube and social media,
  copying the video and keeping **every** audio track. It never overwrites the export.
- `media-info.sh`: technical properties of any file (codec, color, HDR, tracks, loudness).
- `prepare-video.sh --resolve`: DNxHR + PCM (the `resolve-prep` recipe), only for files that need it.

Resolve on Linux can neither decode nor encode AAC, so media goes in with PCM and the final delivery goes through
`export-aac.sh`. Rendering on free/Linux: MP4 only offers AV1 (NVIDIA) and APV, no H.264/H.265. For H.264, export
MOV/DNxHR and convert it with `export-aac.sh --encode` (NVENC).
