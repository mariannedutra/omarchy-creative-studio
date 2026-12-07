#!/usr/bin/env bash
# export-aac.sh — final delivery with AAC audio from a Resolve export (Resolve on Linux cannot write AAC).
#
#   export-aac.sh <export.mov|mp4> [output.mp4] [--bitrate 320k] [--normalize] [--encode] [--dry-run]
#
# - Video is copied without re-encoding (H.264/HEVC/AV1). DNxHR/ProRes do not fit in MP4: they are encoded to H.264 NVENC
#   (--encode forces that for any codec).
# - EVERY audio track becomes AAC, in the same order, keeping titles and languages.
# - --normalize: loudnorm to -14 LUFS / -1 dBTP (YouTube and social media), two passes.
# - Never overwrites: the default output is <name>_aac.mp4 next to the export; if it exists, -2, -3... is added.
set -euo pipefail
in=${1:?usage: export-aac.sh <export> [output.mp4] [--bitrate 320k] [--normalize] [--encode] [--dry-run]}; shift
out=""; br=320k; norm=0; enc=0; dry=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --bitrate) br=$2; shift ;; --normalize) norm=1 ;; --encode) enc=1 ;; --dry-run) dry=1 ;; *) out=$1 ;;
  esac; shift
done
[[ -f $in ]] || { echo "✘ not found: $in" >&2; exit 1; }
[[ -z $out ]] && out="${in%.*}_aac.mp4"
base=${out%.*}; n=2; while [[ -e $out ]]; do out="$base-$n.mp4"; n=$((n+1)); done
[[ $(readlink -f "$in") == $(readlink -f "$out") ]] && { echo "✘ output is the same as the input" >&2; exit 1; }

vcodec=$(ffprobe -v error -select_streams v:0 -show_entries stream=codec_name -of csv=p=0 "$in")
na=$(ffprobe -v error -select_streams a -show_entries stream=index -of csv=p=0 "$in" | wc -l)
v=(-c:v copy)
if [[ $enc == 1 || ! $vcodec =~ ^(h264|hevc|av1)$ ]]; then
  [[ $enc == 1 ]] || echo "! $vcodec video does not fit in MP4: encoding to H.264 NVENC (high quality)"
  v=(-c:v h264_nvenc -preset p7 -tune hq -rc vbr -cq 18 -b:v 0 -pix_fmt yuv420p)
fi
af=()
if [[ $norm == 1 && $na -ge 1 ]]; then
  # pass 1 measures track 1; pass 2 applies the measured values (every track gets the same target)
  m=$(ffmpeg -nostdin -hide_banner -i "$in" -map 0:a:0 -af loudnorm=I=-14:TP=-1:LRA=11:print_format=json -f null - 2>&1 | sed -n '/^{/,/^}/p')
  get() { echo "$m" | python3 -c "import json,sys; print(json.load(sys.stdin)['$1'])"; }
  af=(-af "loudnorm=I=-14:TP=-1:LRA=11:measured_I=$(get input_i):measured_TP=$(get input_tp):measured_LRA=$(get input_lra):measured_thresh=$(get input_thresh):offset=$(get target_offset):linear=true")
fi
# MP4 keeps a track's name in handler_name (not title): copy each audio track's title
names=(); i=0
while IFS= read -r t; do
  [[ -n $t ]] && names+=(-metadata:s:a:$i "handler_name=$t" -metadata:s:a:$i "title=$t")
  i=$((i+1))
done < <(ffprobe -v error -select_streams a -show_entries stream_tags=title,name -of csv=p=0 "$in" | cut -d, -f1)
cmd=(ffmpeg -nostdin -v error -stats -i "$in" -map 0:v:0 -map '0:a?' -map_metadata 0 -map_metadata:s:a 0:s:a "${names[@]}" "${v[@]}" -c:a aac -b:a "$br" -ar 48000 "${af[@]}" -movflags +faststart "$out")
echo "+ ${cmd[*]}"
(( dry )) && exit 0
"${cmd[@]}"
echo "✔ $out  ($na AAC audio track(s) at $br)"
