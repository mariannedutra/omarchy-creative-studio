# Your first video, start to finish

A short talking-head video with your own intro, a name card, subtitles and an end screen, edited in DaVinci Resolve
and delivered as an MP4 ready for YouTube. About an hour the first time. Every command below was tested on a fresh
install; the Resolve steps (section 5) are done by hand in its interface.

You need: `./install.sh` done, DaVinci Resolve installed and opened once, and a clip recorded on your phone or camera.

## 1. Make a project
```bash
creative-studio create-project youtube "My first video"
```
This creates `~/CreativeStudio/Projects/YouTube/<date>_my-first-video/` with `script/`, `assets/`, `audio/`,
`subtitles/`, `renders/` and a `PROJECT.md` checklist.

## 2. Bring in the footage
Copy your clips (never move the only copy) into an inbox folder, then convert them:
```bash
mkdir -p ~/Videos/a-roll/_inbox/my-first-video
cp /path/to/phone/IMG_0001.MOV ~/Videos/a-roll/_inbox/my-first-video/
resolve-prep --dry-run        # shows what it will do
resolve-prep                  # DNxHR + PCM in ~/Videos/a-roll/resolve_ready/my-first-video/
resolve-status                # everything should be ✔
```
Why: Resolve on Linux plays phone audio (AAC) as silence. The converted `.mov` files edit smoothly and keep the
original's color tags. The original goes to `~/Videos/a-roll/originals/`, untouched.

## 3. Subtitles
```bash
creative-studio generate-subtitles ~/Videos/a-roll/resolve_ready/my-first-video/IMG_0001.mov --language en \
  --out ~/CreativeStudio/Projects/YouTube/*_my-first-video/subtitles
```
You get `IMG_0001.srt` (readable lines, at most two per subtitle) plus a word-by-word version. Skim the `.srt`:
names and jargon are where transcription slips. `--prompt "Omarchy, Hyprland"` helps next time.

## 4. Your intro, name card and end screen
```bash
cp -r ~/CreativeStudio/Templates/Brands/example ~/CreativeStudio/Templates/Brands/me
```
Open `~/CreativeStudio/Templates/Brands/me/hyperframes/intro/index.html` in your editor:
- in `:root`, set your colors (`--bg`, `--ink`, `--accent`, `--accent-2`) and fonts;
- in the `CONTENT` block, change "YOUR CHANNEL" and the subtitle.

Do the same in `lower-third` (your name and role) and `outro` (your handles). Then:
```bash
creative-studio render-brand me --format 16x9
```
Renders land in `Templates/Brands/me/renders/`: `intro_16x9.mp4`, `outro_16x9.mp4` and `lower-third_16x9.mov`
(transparent). To preview a template while you edit it:
`cd ~/CreativeStudio/MotionGraphics/HyperFrames && npx hyperframes snapshot ~/CreativeStudio/Templates/Brands/me/hyperframes/intro --at 1,3`.

## 5. Edit in Resolve
1. New project named "My first video", 1920×1080, 24 or 30 fps (match your footage).
2. Media page: import the clips from `resolve_ready/my-first-video/`, the three renders and the `.srt`.
3. Edit page: intro at the start; your clips; the lower third on the track above, around the 8-second mark (its
   transparency just works); the outro at the end; the `.srt` on a subtitle track.
4. Fairlight (optional): a little compression and EQ on your voice.
5. Deliver page: **QuickTime, DNxHR HQ, audio Linear PCM**, into the project's `renders/` folder.

## 6. Deliver
```bash
creative-studio export-aac ~/CreativeStudio/Projects/YouTube/*_my-first-video/renders/My\ first\ video.mov --normalize
```
This writes `My first video_aac.mp4` next to it: H.264 encoded on the GPU, AAC audio at 48 kHz, loudness at
-14 LUFS. That is the file you upload. `creative-studio media-info <file> --loudness` shows what you got.

## 7. Keep it safe
- In Resolve: **Workspace > Scripts > Edit > CreativeStudio_Backup** exports every project as `.drp` to
  `~/CreativeStudio/Backups/resolve/`; `resolve-script-output` shows what it did.
- `creative-studio backup-studio` packs your projects, templates and assets (not the re-downloadable parts) into a
  `.tar.zst`.

## Next
- Hand the rough cut to an agent in Drift ([DRIFT.md](DRIFT.md)), or let `prepare-video --silence` suggest cuts.
- Make a vertical version: `creative-studio render-brand me --format 9x16` and a 1080×1920 timeline.
- Add a chart (`render-template remotion BarChart`) or a code walkthrough (`render-template manim CodeWalkthrough`).
