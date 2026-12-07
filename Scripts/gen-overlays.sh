#!/usr/bin/env bash
# gen-overlays.sh — synthesize original overlays (no third-party license) into Assets/Overlays/studio-generated/.
#
#   gen-overlays.sh [--format 16x9|9x16|both] [--dur 10] [--dry-run]
#
# Outputs (never overwrites; files that already exist are skipped):
#   grain_<WxH>.mov        film grain over 50% gray → Overlay/Soft Light blend mode (ProRes 422 HQ)
#   vignette_<WxH>.png     black vignette with alpha → Normal, opacity to taste
#   leak-warm_<WxH>.mov    warm light leak over black → Screen/Add (ProRes 422 HQ)
#   leak-rose_<WxH>.mov    pink/violet light leak over black → Screen/Add
#   dust_<WxH>.mov         white dust and scratches over black → Screen/Add
# All at 24 fps. Grain and dust are random frame by frame, so they loop cleanly.
set -euo pipefail
OUT="${OVERLAYS_OUT:-${CREATIVE_STUDIO_DIR:-$HOME/CreativeStudio}/Assets/Overlays/studio-generated}"
fmt=both; dur=10; dry=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    --format) fmt=$2; shift ;; --dur) dur=$2; shift ;; --dry-run) dry=1 ;;
    -h|--help) sed -n 2,13p "$0"; exit 0 ;; *) echo "unknown option: $1" >&2; exit 1 ;;
  esac; shift
done
case $fmt in 16x9) sizes=(1920x1080) ;; 9x16) sizes=(1080x1920) ;; both) sizes=(1920x1080 1080x1920) ;;
  *) echo "format: 16x9|9x16|both" >&2; exit 1 ;; esac
mkdir -p "$OUT"
PRORES=(-c:v prores_ks -profile:v 3 -pix_fmt yuv422p10le)

run() {  # run <file> <ffmpeg args...>
  local f="$OUT/$1"; shift
  if [[ -e $f ]]; then echo "= already there: $(basename "$f")"; return; fi
  echo "+ $(basename "$f")"
  [[ $dry == 1 ]] && return
  ffmpeg -nostdin -hide_banner -loglevel error "$@" "$f"
}

for s in "${sizes[@]}"; do
  W=${s%x*}; H=${s#*x}
  # grain: mid gray + temporal monochrome noise, slightly softened ("organic" grain, not digital pixels)
  run "grain_${s}.mov" -f lavfi -i "color=c=0x808080:s=${s}:r=24:d=${dur}" \
    -vf "noise=alls=28:allf=t+u,gblur=sigma=0.6,format=gray,format=yuv422p10le" "${PRORES[@]}"
  # vignette: alpha grows from the center to the edges
  run "vignette_${s}.png" -f lavfi -i "color=c=black:s=${s}:d=1" -frames:v 1 \
    -vf "format=rgba,geq=r=0:g=0:b=0:a='255*min(1,pow(hypot((X-W/2)/(W/2),(Y-H/2)/(H/2))/1.25,2.2))'"
  # light leaks: two blobs of light that come in from the edges, drift slowly and pulse (computed at 1/8 size, then scaled up)
  # A = left blob (color 1), B = right blob (color 2)
  A='exp(-(pow(X-W*(0.02+0.22*sin(T*0.35)),2)+pow(Y-H*(0.30+0.25*sin(T*0.23)),2))/pow(W*0.30,2))'
  B='exp(-(pow(X-W*(0.98-0.18*sin(T*0.29+1)),2)+pow(Y-H*(0.75+0.20*cos(T*0.31)),2))/pow(W*0.26,2))'
  F='(0.85+0.15*sin(T*2.1)*sin(T*0.7))'
  for leak in "warm:255:110:25:255:205:120" "rose:255:55:140:150:90:255"; do
    IFS=: read -r name r1 g1 b1 r2 g2 b2 <<<"$leak"
    run "leak-${name}_${s}.mov" -f lavfi -i "color=c=black:s=$((W/8))x$((H/8)):r=24:d=${dur}" \
      -vf "format=gbrp,geq=r='min(255,$F*($r1*$A+$r2*$B))':g='min(255,$F*($g1*$A+$g2*$B))':b='min(255,$F*($b1*$A+$b2*$B))',scale=${W}:${H}:flags=bicubic,gblur=sigma=8,format=yuv422p10le" \
      "${PRORES[@]}"
  done
  # dust and scratches: sparse white specks (thresholded noise) + a vertical scratch on 2 of every 11 frames
  # (noise is made at half resolution over gray and thresholded: ~200 two-pixel specks per frame)
  run "dust_${s}.mov" -f lavfi -i "color=c=0x808080:s=$((W/2))x$((H/2)):r=24:d=${dur}" \
    -vf "noise=c0s=60:c0f=t,format=gray,lut=c0='if(gt(val,250),255,0)',scale=${W}:${H}:flags=neighbor,geq=lum='max(lum(X,Y),if(lt(abs(X-mod(N*137,W)),1.5)*lt(mod(N,11),2),170,0))',gblur=sigma=0.8,lut=c0='min(255,val*2.5)',format=gray,format=yuv422p10le" \
    "${PRORES[@]}"
done

[[ $dry == 1 ]] || cat >"$OUT/README.txt" <<EOF
Overlays made by Scripts/gen-overlays.sh on $(date +%F). Synthesized locally: no third-party license, free to use (CC0).
grain_*     → Overlay or Soft Light blend, 20–60% opacity
vignette_*  → Normal, opacity to taste
leak-*      → Screen or Add (Resolve: Composite Mode "Screen"; Drift: blend mode screen)
dust_*      → Screen or Add
EOF
echo "done: $OUT"
