#!/usr/bin/env bash
# update-studio.sh — only CHECKS for updates to the studio's parts. It installs nothing.
# It shows a suggested command for each one. Update one thing at a time and test before the next.
#   update-studio.sh [--skip-python]     (--skip-python skips the PyPI lookup, the slowest part)
set -uo pipefail
S="${CREATIVE_STUDIO_DIR:-$HOME/CreativeStudio}"
SKIP_PY=0; [[ ${1:-} == --skip-python ]] && SKIP_PY=1
ok()   { printf '  \e[32m✔\e[0m %s\n' "$*"; }
upd()  { printf '  \e[33m↑\e[0m %s\n' "$*"; }
info() { printf '  \e[2m%s\e[0m\n' "$*"; }
hdr()  { printf '\n\e[1;36m%s\e[0m\n' "$*"; }

PKGS='^(ffmpeg|kdenlive|blender|krita|inkscape|handbrake|glaxnimate|opentoonz|synfigstudio|uv|inter-font|otf-montserrat) '
hdr "Arch packages (checkupdates, no sudo)"
if command -v checkupdates >/dev/null; then
  u=$(checkupdates 2>/dev/null | grep -E "$PKGS")
  [[ -n $u ]] && { while read -r l; do upd "$l"; done <<<"$u"; info "→ omarchy-update (updates the whole system, never partially)"; } || ok "nothing pending for the studio's packages"
else info "checkupdates not found (pacman-contrib)"; fi

hdr "AUR"
u=$(yay -Qua 2>/dev/null | grep -E '^(losslesscut-bin|friction) ')
[[ -n $u ]] && { while read -r l; do upd "$l"; done <<<"$u"; info "→ yay -S <package> (review the PKGBUILD)"; } || ok "losslesscut-bin and friction are up to date"

hdr "ComfyUI (pinned to a tag)"
A="$S/AI/ComfyUI"; cur=$(git -C "$A" describe --tags 2>/dev/null)
last=$(git ls-remote --tags --refs https://github.com/comfyanonymous/ComfyUI.git 'v*' 2>/dev/null | awk -F/ '{print $NF}' | sort -V | tail -1)
if [[ -z $cur ]]; then info "ComfyUI not installed"
elif [[ -n $last && $last != "$cur" ]]; then upd "$cur → $last"; info "→ read the release notes; git -C $A fetch --tags && git -C $A checkout $last; then uv sync in AI/envs/comfyui and test comfy-run.sh"
else ok "on the latest tag ($cur)"; fi

hdr "npm projects (motion graphics)"
for p in "$S/MotionGraphics/HyperFrames" "$S/MotionGraphics/MotionCanvas" "$S/MotionGraphics/Remotion/studio"; do
  [[ -f $p/package.json ]] || continue
  o=$(cd "$p" && npm outdated --json 2>/dev/null | python3 -c '
import json,sys
raw=sys.stdin.read().strip()
d=json.loads(raw) if raw else {}
for k,v in d.items():
    if v.get("current")!=v.get("latest"): print("%s %s → %s" % (k, v.get("current"), v.get("latest")))' 2>/dev/null)
  [[ -n $o ]] && { upd "${p/#$S\//}:"; while read -r l; do info "    $l"; done <<<"$o"; info "    → npm install <package>@<version> in the project; run a test render (render-template.sh)"; } || ok "${p/#$S\//} up to date"
done

if (( ! SKIP_PY )); then
  hdr "Python environments (main packages)"
  check_py() {  # env, packages...
    local e=$1; shift
    [[ -x $e/.venv/bin/python ]] || return
    local o; o=$(uv pip list --outdated --python "$e/.venv/bin/python" 2>/dev/null | awk 'NR>2{print tolower($1),$2,$3}' | grep -E "^($(IFS='|'; echo "$*")) ")
    [[ -n $o ]] && { upd "${e/#$S\//}:"; while read -r n c l; do info "    $n $c → $l"; done <<<"$o"; info "    → edit pyproject.toml, uv lock, uv sync; test before moving on"; } || ok "${e/#$S\//} up to date ($*)"
  }
  check_py "$S/Automation/envs/audio-ai" whisperx faster-whisper demucs torch
  check_py "$S/Automation/envs/media" auto-editor scenedetect
  check_py "$S/MotionGraphics/Manim" manim
  check_py "$S/AI/envs/comfyui" torch comfyui-frontend-package
fi

hdr "Editors"
d=$(ls -1 "$HOME"/Applications/Drift-*-x86_64.AppImage 2>/dev/null | sort -V | tail -1)
if [[ -n $d ]]; then
  dcur=$(basename "$d" | sed 's/^Drift-//; s/-x86_64.AppImage$//')
  dlast=$(git ls-remote --tags --refs https://github.com/CutWire-Studios/Drift.git 'v*' 2>/dev/null | awk -F/ '{print $NF}' | sed 's/^v//' | sort -V | tail -1)
  if [[ -z $dlast ]]; then info "Drift $dcur: could not reach GitHub"
  elif [[ $dcur == "$dlast" ]]; then ok "Drift $dcur (latest)"
  else upd "Drift $dcur → $dlast"; info "→ ./install.sh drift downloads it next to the old AppImage (the old one stays)"; fi
fi
[[ -f /opt/resolve/docs/ReadMe.html ]] && info "$(grep -oE 'DaVinci Resolve [0-9.]+' /opt/resolve/docs/ReadMe.html | head -1): update it from Omarchy's installer, never in the middle of a project"
info "AI models: manage-models.sh list (the catalog pins sha256; changing a model is a decision, not an update)"
echo
