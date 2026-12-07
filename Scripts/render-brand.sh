#!/usr/bin/env bash
# render-brand.sh — render a brand's HyperFrames templates in 16:9 and 9:16.
#
#   render-brand.sh <brand> [template...] [--format 16x9|9x16|both] [--dest DIR] [--dry-run]
#
# Brands live in Templates/Brands/<brand>/hyperframes/<template>/ (start by copying Templates/Brands/example).
# Default output: Templates/Brands/<brand>/renders/<template>_16x9.mp4 / _9x16.mp4. Templates with a transparent
# background (lower-third*) come out as .mov (ProRes 4444 + alpha).
# Never overwrites: if the file exists, -2, -3... is added.
set -euo pipefail
S="${CREATIVE_STUDIO_DIR:-$HOME/CreativeStudio}"; HF="$S/MotionGraphics/HyperFrames"
brand=${1:?usage: render-brand.sh <brand> [template...] [--format 16x9|9x16|both] [--dest DIR] [--dry-run]}; shift
B="$S/Templates/Brands/$brand"; [[ -d $B/hyperframes ]] || { echo "brand has no templates: $B/hyperframes" >&2; exit 1; }
tpls=(); fmt=both; dest="$B/renders"; dry=0
while [[ $# -gt 0 ]]; do
  case "$1" in --format) fmt=$2; shift ;; --dest) dest=$2; shift ;; --dry-run) dry=1 ;; *) tpls+=("$1") ;; esac; shift
done
[[ ${#tpls[@]} -eq 0 ]] && mapfile -t tpls < <(ls "$B/hyperframes")
case $fmt in 16x9) fmts=(16x9) ;; 9x16) fmts=(9x16) ;; both) fmts=(16x9 9x16) ;; *) echo "format: 16x9|9x16|both" >&2; exit 1 ;; esac
mkdir -p "$dest"; export HYPERFRAMES_NO_TELEMETRY=1
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
cd "$HF"   # uses the local hyperframes (version pinned in package.json)
for t in "${tpls[@]}"; do
  src="$B/hyperframes/$t"; [[ -f $src/index.html ]] || { echo "✘ does not exist: $src" >&2; continue; }
  alpha=0; [[ $t == lower-third* ]] && alpha=1
  for f in "${fmts[@]}"; do
    ext=mp4; (( alpha )) && ext=mov
    out="$dest/${t}_${f}.$ext"; n=2; while [[ -e $out ]]; do out="$dest/${t}_${f}-$n.$ext"; n=$((n+1)); done
    work="$src"
    if [[ $f == 9x16 ]]; then
      work="$tmp/$t-9x16"; cp -r "$src" "$work"; rm -rf "$work/.hyperframes"
      sed -i -E -e 's/content="width=[0-9]+, height=[0-9]+"/content="width=1080, height=1920"/' \
        -e 's/width: 1920px; height: 1080px;/width: 1080px; height: 1920px;/' \
        -e 's/data-width="[0-9]+" data-height="[0-9]+"/data-width="1080" data-height="1920"/' "$work/index.html"
    fi
    echo "+ $t $f → $out"
    (( dry )) && continue
    if (( alpha )); then npx hyperframes render "$work" --format mov -o "$out" --quiet
    else npx hyperframes render "$work" -o "$out" --quiet --gpu; fi
    [[ -s $out ]] || { echo "✘ render failed: $t $f" >&2; exit 1; }
  done
done
echo "done: $dest"
