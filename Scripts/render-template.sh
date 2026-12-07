#!/usr/bin/env bash
# render-template.sh — render a code-to-video template through one interface.
#
#   render-template.sh list
#   render-template.sh <tool> <template> [format] [output] [--alpha] [--props JSON] [--dry-run]
#
#   tool:     hyperframes | remotion | manim | motioncanvas
#   format:   landscape (default) | portrait | square | 4k
#   --alpha   transparent background as ProRes 4444 (.mov), for Resolve and Drift
#   --props   Remotion only: JSON with the data (e.g. '{"title":"Sales"}')
#
# Default output: ~/CreativeStudio/Exports/templates/<tool>-<template>-<format>.<ext>
# Never overwrites: if the file exists, -2, -3... is added.
# Log: ~/CreativeStudio/.state/logs/render-template.log
set -euo pipefail
S="${CREATIVE_STUDIO_DIR:-$HOME/CreativeStudio}"
MG="$S/MotionGraphics"
LOG="$S/.state/logs/render-template.log"; mkdir -p "$(dirname "$LOG")"
export HYPERFRAMES_NO_TELEMETRY=1 PYTHONWARNINGS=ignore

die() { echo "✘ $*" >&2; exit 1; }
log() { printf '%s %s\n' "$(date '+%F %T')" "$*" >>"$LOG"; }

list() {
  echo "hyperframes:";  ls -1 "$MG/HyperFrames/templates" | sed 's/^/  /'
  echo "remotion:";     (cd "$MG/Remotion/studio" && grep -oE 'id=\{`[A-Za-z]+' src/Root.tsx | sed 's/id={`/  /' | sort -u)
  echo "manim:";        grep -oE '^class [A-Za-z]+\(Scene\)' "$MG/Manim/scenes.py" | sed -E 's/class ([A-Za-z]+).*/  \1/'
  echo "motioncanvas:"; echo "  project (src/project.ts — every scene in sequence)"
}

[[ ${1:-} == list || ${1:-} == "" ]] && { list; exit 0; }
[[ ${1:-} == -h || ${1:-} == --help ]] && { sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 0; }

tool=$1; tpl=${2:?template}; shift 2
fmt=landscape; out=""; alpha=0; props=""; dry=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --alpha) alpha=1 ;;
    --props) props=$2; shift ;;
    --dry-run) dry=1 ;;
    landscape|portrait|square|4k) fmt=$1 ;;
    *) out=$1 ;;
  esac
  shift
done
case "$fmt" in
  landscape) W=1920; H=1080 ;; portrait) W=1080; H=1920 ;; square) W=1080; H=1080 ;; 4k) W=3840; H=2160 ;;
esac
ext=mp4; (( alpha )) && ext=mov
if [[ -z $out ]]; then mkdir -p "$S/Exports/templates"; out="$S/Exports/templates/$tool-$tpl-$fmt.$ext"; fi
out=$(readlink -m "$out"); base=${out%.*}; e=${out##*.}; n=2
while [[ -e $out ]]; do out="$base-$n.$e"; n=$((n+1)); done
mkdir -p "$(dirname "$out")"

run() { echo "+ $*"; log "$*"; (( dry )) || "$@"; }
TMPS=(); trap 'rm -rf "${TMPS[@]}"' EXIT

to_prores4444() {  # convert a video with alpha (qtrle/png) to ProRes 4444
  run ffmpeg -v error -y -i "$1" -c:v prores_ks -profile:v 4444 -pix_fmt yuva444p10le -vendor apl0 "$2"
}

case "$tool" in
  hyperframes)
    src="$MG/HyperFrames/templates/$tpl"; [[ -d $src ]] || die "no such template: $tpl (render-template.sh list)"
    cd "$MG/HyperFrames"
    work="$src"
    if [[ $fmt == portrait || $fmt == square ]]; then
      t=$(mktemp -d); TMPS+=("$t"); work="$t/$tpl"; (( dry )) || ./hf-format "$tpl" "$fmt" "$work" >/dev/null
    fi
    extra=(); [[ $fmt == 4k ]] && extra+=(--resolution 4k)
    if (( alpha )); then run npx hyperframes render "$work" --format mov -o "$out" --quiet "${extra[@]}"
    else run npx hyperframes render "$work" -o "$out" --quiet --gpu "${extra[@]}"; fi
    ;;
  remotion)
    cd "$MG/Remotion/studio"
    rfmt=$fmt; [[ $fmt == 4k ]] && rfmt=uhd
    id="$tpl-$rfmt"
    p=(); [[ -n $props ]] && p=(--props="$props")
    if (( alpha )); then
      [[ -z $props ]] && p=(--props='{"transparent":true}')
      [[ -n $props ]] && p=(--props="$(python3 -c 'import json,sys; d=json.loads(sys.argv[1]); d["transparent"]=True; print(json.dumps(d))' "$props")")
      run npx remotion render "$id" "$out" --codec=prores --prores-profile=4444 --pixel-format=yuva444p10le --image-format=png --log=error "${p[@]}"
    else run npx remotion render "$id" "$out" --log=error "${p[@]}"; fi
    ;;
  manim)
    cd "$MG/Manim"
    grep -qE "^class $tpl\(Scene\)" scenes.py || die "no such scene: $tpl"
    tmpd=$(mktemp -d); TMPS+=("$tmpd")
    fl=(-r "$W,$H" --fps 30 -v WARNING --progress_bar none --media_dir "$tmpd" -o render)
    if (( alpha )); then
      run uv run manim "${fl[@]}" -t --format mov scenes.py "$tpl"
      (( dry )) || to_prores4444 "$(find "$tmpd" -name 'render.mov' | head -1)" "$out"
    else
      run uv run manim "${fl[@]}" scenes.py "$tpl"
      (( dry )) || run cp "$(find "$tmpd" -name 'render.mp4' -path '*videos*' | head -1)" "$out"
    fi
    ;;
  motioncanvas)
    (( alpha )) && die "Motion Canvas: transparency is not set up (use hyperframes/remotion/manim)"
    cd "$MG/MotionCanvas"
    run node render.mjs --size "${W}x${H}"
    (( dry )) || run cp output/project.mp4 "$out"
    ;;
  *) die "unknown tool: $tool (hyperframes | remotion | manim | motioncanvas)" ;;
esac
(( dry )) || { [[ -s $out ]] && echo "✔ $out" || die "the render produced no file"; }
