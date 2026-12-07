#!/usr/bin/env bash
# uninstall.sh — undo what `install.sh integrate` did: commands, launcher, keybinding, Resolve menu scripts, and the
# links from ~/CreativeStudio into this repo. Your projects, assets, models and renders are NEVER touched.
# Packages, environments and ComfyUI are not removed automatically; the commands for that are printed at the end.
set -euo pipefail

REPO="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
S="${CREATIVE_STUDIO_DIR:-$HOME/CreativeStudio}"

for c in creative-studio resolve-prep resolve-status resolve-script-output; do
  dst="$HOME/.local/bin/$c"
  if [[ -L $dst && "$(readlink -f "$dst")" == "$REPO/Scripts/$c" ]]; then rm "$dst"; echo "✔ removed ~/.local/bin/$c"; fi
done

rm -f "$HOME/.local/share/applications/creative-studio.desktop" && echo "✔ removed the Creative Studio launcher"

for f in "$HOME/.config/hypr/bindings.lua" "$HOME/.config/hypr/bindings.conf"; do
  [[ -f $f ]] && grep -q '>>> omarchy-creative-studio >>>' "$f" || continue
  cp -a "$f" "$f.bak.$(date +%s)"
  sed -i '/>>> omarchy-creative-studio >>>/,/<<< omarchy-creative-studio <<</d' "$f"
  echo "✔ removed the keybinding from $f (backup next to it)"
done

R="$HOME/.local/share/DaVinciResolve/Fusion/Scripts/Edit"
for f in "$REPO"/Automation/Resolve/menu/*.lua; do
  [[ -f $R/$(basename "$f") ]] && rm "$R/$(basename "$f")" && echo "✔ removed Resolve script $(basename "$f")"
done

# Links from the studio folder into this repo (only links that point here)
while IFS= read -r l; do
  [[ $(readlink "$l") == "$REPO"/* ]] && rm "$l" && echo "✔ removed link ${l#"$S"/}"
done < <(find "$S" -maxdepth 3 -type l 2>/dev/null)

cat <<EOF

Left in place (remove by hand if you want):
  $S              your projects, assets, models, renders and backups
  $S/AI/ComfyUI   ComfyUI checkout (and its .venv in AI/envs/comfyui)
  ~/Applications/Drift-*.AppImage
  ~/.local/share/fonts/CreativeStudio   links to the fonts in Assets/Fonts

Remove the packages:
  sudo pacman -Rns kdenlive handbrake blender krita inkscape glaxnimate opentoonz synfigstudio
  yay -Rns losslesscut-bin friction
(ffmpeg, obs-studio, uv, gum, git, fonts and the others may be used by other apps; keep them unless you know.)
EOF
