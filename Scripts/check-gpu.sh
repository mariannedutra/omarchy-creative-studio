#!/usr/bin/env bash
# check-gpu.sh — GPU diagnostics for the studio. Read-only; the encode test writes to /tmp and deletes it.
#   check-gpu.sh            summary
#   check-gpu.sh --full     adds an NVENC test (2 s of video) and Blender's devices (CUDA/OptiX)
set -uo pipefail
FULL=0; [[ ${1:-} == --full ]] && FULL=1

ok()   { printf '  \e[32m✔\e[0m %s\n' "$*"; }
warn() { printf '  \e[33m!\e[0m %s\n' "$*"; }
bad()  { printf '  \e[31m✘\e[0m %s\n' "$*"; }
hdr()  { printf '\n\e[1;36m%s\e[0m\n' "$*"; }

hdr "GPU"
if command -v nvidia-smi >/dev/null; then
  IFS=',' read -r name mem drv cc < <(nvidia-smi --query-gpu=name,memory.total,driver_version,compute_cap --format=csv,noheader,nounits | head -1)
  ok "$name — ${mem// /} MiB VRAM — driver ${drv// /}"
  cc=${cc// /}
  if [[ $cc == 12.* ]]; then ok "compute capability $cc (Blackwell, sm_120): PyTorch needs a CUDA ≥ 12.8 wheel"
  else ok "compute capability $cc"; fi
  cuda=$(nvidia-smi | grep -oE 'CUDA (UMD )?Version: [0-9.]+' | grep -oE '[0-9.]+$')
  [[ -n $cuda ]] && ok "driver supports CUDA up to $cuda"
  used=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits | head -1)
  ok "VRAM in use now: ${used// /} MiB"
  nvidia-smi --query-compute-apps=process_name,used_memory --format=csv,noheader 2>/dev/null \
    | awk -F', ' '{n=$1; sub(/ .*/,"",n); sub(/.*\//,"",n); printf "      %-24s %s\n", n, $NF}'
else
  bad "nvidia-smi not found (this studio is tuned for NVIDIA; AMD/Intel work without the GPU extras)"
fi

hdr "NVIDIA packages"
for p in nvidia-open nvidia-utils lib32-nvidia-utils libva-nvidia-driver; do
  v=$(pacman -Q "$p" 2>/dev/null) && ok "$v" || warn "$p not installed"
done
v=$(pacman -Q cuda 2>/dev/null) && ok "$v" || ok "no cuda toolkit — fine: PyTorch/ComfyUI bring the CUDA runtime inside their venv" 

hdr "FFmpeg"
if command -v ffmpeg >/dev/null; then
  ok "$(ffmpeg -hide_banner -version | head -1 | cut -d' ' -f1-3)"
  enc=$(ffmpeg -hide_banner -encoders 2>/dev/null | grep -oE '(h264|hevc|av1)_nvenc' | tr '\n' ' ')
  [[ -n $enc ]] && ok "NVENC: $enc" || bad "ffmpeg without NVENC"
  dec=$(ffmpeg -hide_banner -hwaccels 2>/dev/null | tail -n +2 | tr '\n' ' ')
  ok "hwaccels: $dec"
  if (( FULL )); then
    t=$(mktemp --suffix=.mp4)
    if ffmpeg -hide_banner -loglevel error -y -f lavfi -i testsrc2=s=1920x1080:r=30 -t 2 -c:v hevc_nvenc "$t" 2>/dev/null; then
      ok "hevc_nvenc 1080p test: works"
    else bad "hevc_nvenc test failed"; fi
    rm -f "$t"
  fi
fi

hdr "Video on Wayland"
ok "session: ${XDG_SESSION_TYPE:-?} / ${XDG_CURRENT_DESKTOP:-?}"
command -v vainfo >/dev/null && { vainfo 2>/dev/null | grep -m1 -i 'driver version' | sed 's/^/  ✔ VA-API /'; } || warn "vainfo not installed (libva-utils)"

if (( FULL )) && command -v blender >/dev/null; then
  hdr "Blender (Cycles)"
  blender -b --factory-startup --python-expr '
import bpy
p = bpy.context.preferences.addons["cycles"].preferences
for t in ("OPTIX", "CUDA"):
    try:
        p.compute_device_type = t
        p.get_devices()
        devs = [d.name for d in p.devices if d.type == t]
        print("CS_DEV", t, ", ".join(devs) if devs else "none")
    except Exception as e:
        print("CS_DEV", t, "error", e)
' 2>/dev/null | grep '^CS_DEV' | while read -r _ t rest; do
    [[ $rest == none* || $rest == error* ]] && bad "$t: $rest" || ok "$t: $rest"; done
fi
echo
