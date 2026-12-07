#!/usr/bin/env bash
# create-project.sh — create an organized folder for a new project. Never overwrites: if it exists, it stops.
#
#   create-project.sh <youtube|clients|experiments> "<name>" [--format 16x9|9x16] [--drift]
#
# Creates Projects/<Category>/<YYYY-MM-DD>_<name>/ with:
#   PROJECT.md   brief (format, goal, deadline) + a checklist of the studio workflow
#   script/      script and notes            assets/     images, logos, graphics for this project
#   audio/       music, voice-over, sfx      subtitles/  .srt files (generate-subtitles.sh)
#   renders/     final exports               drift/      (--drift) a copy of the Drift template for the format,
#                                                        if you saved one in Templates/Drift/
# Raw footage stays in ~/Videos/<section>/_inbox → resolve-prep (see docs/GUIDE.md).
# Resolve project: create it inside Resolve with the same name (Resolve's database is not a folder).
set -euo pipefail
S="${CREATIVE_STUDIO_DIR:-$HOME/CreativeStudio}"
[[ $# -lt 2 ]] && { sed -n 2,15p "$0"; exit 1; }
cat=$1 name=$2; shift 2; fmt=16x9; drift=0
while [[ $# -gt 0 ]]; do case $1 in --format) fmt=$2; shift;; --drift) drift=1;; *) echo "unknown option: $1" >&2; exit 1;; esac; shift; done
case $cat in youtube) C=YouTube;; clients) C=Clients;; experiments) C=Experiments;;
  *) echo "invalid category: $cat (youtube|clients|experiments)" >&2; exit 1;; esac
[[ $fmt == 16x9 || $fmt == 9x16 ]] || { echo "invalid format: $fmt (16x9|9x16)" >&2; exit 1; }

slug=$(printf '%s' "$name" | iconv -f utf-8 -t ascii//TRANSLIT 2>/dev/null | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+|-+$//g')
[[ -n $slug ]] || { echo "name is empty after cleaning: $name" >&2; exit 1; }
P="$S/Projects/$C/$(date +%F)_$slug"
[[ -e $P ]] && { echo "✘ already exists: $P" >&2; exit 1; }

mkdir -p "$P"/{script,assets,audio,subtitles,renders}
if (( drift )); then
  T="$S/Templates/Drift/$([[ $fmt == 16x9 ]] && echo youtube-16x9 || echo shorts-9x16).drift"
  if [[ -f $T ]]; then mkdir -p "$P/drift"; cp -n "$T" "$P/drift/$slug.drift"
  else echo "! no Drift template at $T: skipped (docs/DRIFT.md shows how to make one)"; drift=0; fi
fi
w=$([[ $fmt == 16x9 ]] && echo "1920x1080" || echo "1080x1920")
cat >"$P/PROJECT.md" <<EOF
# $name

| | |
|---|---|
| Category | $C |
| Created | $(date +%F) |
| Format | $fmt ($w, 24 fps) |
| Goal | |
| Deadline | |
| Resolve project | (create it in Resolve with the name "$name") |
$( (( drift )) && echo "| Drift project | drift/$slug.drift (template $fmt) |" )

## Workflow
- [ ] Script in \`script/\`
- [ ] Raw footage in \`~/Videos/<section>/_inbox/<topic>/\` → \`resolve-prep\`
- [ ] (optional) \`creative-studio prepare-video\`: suggested cuts, silences, scenes
- [ ] Subtitles: \`creative-studio generate-subtitles\` → \`subtitles/\`
- [ ] Edit: Drift (an agent over MCP) or Resolve (color, Fairlight, finishing)
- [ ] Motion graphics: \`creative-studio render-template\` / HyperFrames → \`assets/\`
- [ ] Final export → \`renders/\` (from Resolve: export MOV/DNxHR, then \`creative-studio export-aac\`)
- [ ] Licenses of everything that came from outside → note them next to the file
EOF
echo "✔ $P"; find "$P" -mindepth 1 | sed "s|$P/|  |" | sort
