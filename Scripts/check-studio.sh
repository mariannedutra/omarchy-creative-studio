#!/usr/bin/env bash
# check-studio.sh — read-only diagnostics: apps, folders, links, environments, ComfyUI, Drift, Resolve, disk.
# Every line shows ✔ (fine), ! (worth a look) or ✘ (broken or missing).
set -uo pipefail
S="${CREATIVE_STUDIO_DIR:-$HOME/CreativeStudio}"

ok()   { printf '  \e[32m✔\e[0m %s\n' "$*"; }
warn() { printf '  \e[33m!\e[0m %s\n' "$*"; }
bad()  { printf '  \e[31m✘\e[0m %s\n' "$*"; }
hdr()  { printf '\n\e[1;36m%s\e[0m\n' "$*"; }

hdr "Apps"
"$S/Scripts/creative-studio" apps

hdr "Folders and links"
[[ -d $S ]] && ok "${S/#$HOME/\~}" || bad "$S does not exist (./install.sh integrate)"
while IFS= read -r l; do
  if [[ -e $l ]]; then ok "${l#"$S"/} → $(readlink "$l" | sed "s|^$HOME|~|")"; else bad "broken link: ${l#"$S"/} → $(readlink "$l")"; fi
done < <(find "$S" -maxdepth 3 -type l 2>/dev/null | sort)

hdr "Commands"
for c in creative-studio resolve-prep resolve-status resolve-script-output; do
  [[ $(readlink -f "$HOME/.local/bin/$c" 2>/dev/null) == "$(readlink -f "$S/Scripts/$c")" ]] && ok "$c" || warn "$c is not linked in ~/.local/bin (./install.sh integrate)"
done

hdr "Drift (optional)"
d=$(ls -1 "$HOME"/Applications/Drift-*-x86_64.AppImage 2>/dev/null | sort -V | tail -1)
if [[ -n $d ]]; then
  ok "AppImage: $(basename "$d")"
  if command -v claude >/dev/null; then
    grep -q '"drift"' "$HOME/.claude.json" 2>/dev/null && ok "drift MCP registered in Claude Code" || warn "drift MCP not registered in Claude Code (docs/DRIFT.md)"
  fi
  pgrep -f 'Drift-.*AppImage' >/dev/null && ok "Drift is open now" || ok "Drift closed (opens on demand)"
else warn "Drift not installed (./install.sh drift)"; fi

hdr "DaVinci Resolve (optional)"
if [[ -x /opt/resolve/bin/resolve ]]; then
  v=$(grep -oE 'DaVinci Resolve [0-9]+\.[0-9]+(\.[0-9]+)?' /opt/resolve/docs/ReadMe.html 2>/dev/null | head -1)
  ok "${v:-DaVinci Resolve} in /opt/resolve"
  pgrep -x resolve >/dev/null && warn "Resolve is open now" || ok "Resolve closed"
  R="$HOME/.local/share/DaVinciResolve/Fusion/Scripts/Edit"
  for f in "$S"/Automation/Resolve/menu/*.lua; do
    b=$(basename "$f"); [[ -e $R/$b ]] && ok "Workspace > Scripts > Edit > ${b%.lua}" || warn "missing in Resolve: $b (./install.sh integrate, after opening Resolve once)"
  done
else warn "Resolve not installed (Omarchy menu: Install > Editing > DaVinci Resolve)"; fi

hdr "Environments (uv and npm)"
for e in Automation/envs/audio-ai Automation/envs/media MotionGraphics/Manim AI/envs/comfyui; do
  if [[ -x $S/$e/.venv/bin/python ]]; then ok "$e ($("$S/$e/.venv/bin/python" -V 2>&1))"; else bad "$e has no .venv (./install.sh envs)"; fi
done
for p in MotionGraphics/HyperFrames MotionGraphics/MotionCanvas MotionGraphics/Remotion/studio; do
  [[ -d $S/$p/node_modules ]] && ok "$p (node_modules)" || bad "$p has no node_modules (./install.sh envs)"
done

hdr "ComfyUI and models"
A="$S/AI/ComfyUI"
[[ -d $A/.git ]] && ok "ComfyUI $(git -C "$A" describe --tags 2>/dev/null)" || bad "ComfyUI missing (./install.sh comfyui)"
if [[ -f $S/.state/comfyui.pid ]] && kill -0 "$(cat "$S/.state/comfyui.pid")" 2>/dev/null; then
  warn "ComfyUI is running (it holds ~10 GB of VRAM: creative-studio comfyui stop before Resolve/Blender)"
else ok "ComfyUI stopped (opens on demand)"; fi
[[ -d $HOME/.insightface || -d $A/models/insightface ]] && warn "InsightFace present: NON-commercial license, do not use it" || ok "no InsightFace (non-commercial license)"
"$S/Scripts/manage-models.sh" status 2>/dev/null | grep -E "^Total|^Installed" | sed 's/^/  ✔ /'

hdr "Backups"
lb=$(ls -1t "$S"/Backups/studio/creative-studio_*.tar.zst 2>/dev/null | head -1)
if [[ -n $lb ]]; then
  age=$(( ( $(date +%s) - $(stat -c %Y "$lb") ) / 86400 ))
  (( age <= 7 )) && ok "last studio backup: $(basename "$lb") ($age days old)" || warn "last studio backup is $age days old: creative-studio backup-studio"
else warn "no studio backup yet: creative-studio backup-studio"; fi

hdr "Music Studio (optional)"
command -v music-studio >/dev/null && ok "music-studio" || warn "music-studio not found (github.com/mariannedutra/omarchy-music-studio)"

hdr "Disk"
df -h "$HOME" | awk 'NR==2{print "  ✔ free: "$4" of "$2" ("$5" used)"}'
[[ -e $S/AI/Models ]] && printf '  ✔ %-30s %s\n' "AI/Models" "$(du -sh "$S/AI/Models" 2>/dev/null | cut -f1)"
echo
