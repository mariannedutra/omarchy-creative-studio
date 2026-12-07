#!/usr/bin/env bash
# media-info.sh — technical properties of media files, as readable text or JSON.
#   media-info.sh <file...> [--json] [--loudness]
set -uo pipefail
json=0; loud=0; files=()
for a in "$@"; do case "$a" in --json) json=1 ;; --loudness) loud=1 ;; *) files+=("$a") ;; esac; done
[[ ${#files[@]} -gt 0 ]] || { echo "usage: media-info.sh <file...> [--json] [--loudness]"; exit 2; }
for f in "${files[@]}"; do
  if (( json )); then ffprobe -v error -print_format json -show_format -show_streams "$f"; continue; fi
  echo "── $f"
  ffprobe -v error -show_entries format=format_name,duration,bit_rate,size -of default=nw=1 "$f" | sed 's/^/   /'
  ffprobe -v error -select_streams v -show_entries stream=index,codec_name,profile,width,height,avg_frame_rate,pix_fmt,color_primaries,color_transfer,color_space:stream_side_data=rotation -of compact=p=0 "$f" | sed 's/^/   video  /'
  ffprobe -v error -select_streams a -show_entries stream=index,codec_name,channels,channel_layout,sample_rate:stream_tags=language,title -of compact=p=0 "$f" | sed 's/^/   audio  /'
  ffprobe -v error -select_streams s -show_entries stream=index,codec_name:stream_tags=language -of compact=p=0 "$f" | sed 's/^/   subs   /'
  if ffprobe -v error -select_streams a -show_entries stream=codec_name -of csv=p=0 "$f" | grep -q '^aac'; then
    echo "   ! AAC audio: Resolve on Linux cannot decode it (use prepare-video --resolve or resolve-prep)"
  fi
  if (( loud )); then
    ffmpeg -nostdin -hide_banner -i "$f" -map 0:a:0 -af ebur128=peak=true -f null - 2>&1 | sed -n '/Summary:/,$p' | grep -E 'I:|LRA:|Peak:' | sed 's/^ */   loudness /'
  fi
done
