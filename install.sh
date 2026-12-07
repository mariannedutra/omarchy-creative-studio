#!/usr/bin/env bash
# install.sh — set up a video, motion graphics and local-AI workstation on Omarchy.
# Run it in YOUR terminal (some steps ask for your sudo password):  ./install.sh
#
# Steps (run all of them, or any subset, in this order). Each one can run on its own, and again, safely:
#   update     full system update with omarchy-update. Installing packages on an outdated package database
#              would be a partial upgrade, which Arch does not support.
#   packages   official repository packages (editors, 2D/3D/animation apps, fonts, uv)
#   aur        AUR packages: losslesscut-bin, friction (review the PKGBUILDs yay shows you)
#   drift      Drift (open-source editor that AI agents drive over MCP): latest AppImage into ~/Applications,
#              checked against the release's SHA256SUMS
#   integrate  ~/CreativeStudio folders, code linked from this repo, starter projects, commands in ~/.local/bin,
#              launcher, keybinding, Resolve menu scripts
#   envs       Python (uv) and Node (npm ci) environments from the lockfiles
#   comfyui    ComfyUI at a pinned tag, listening on 127.0.0.1 only, with models kept outside it
#   models     the essential AI models (~23 GB: Z-Image Turbo, FLUX.2 klein 4B, BiRefNet), sha256-checked
#   assets     free fonts, icons and generated overlays (all allow commercial use)
#   verify     run the read-only diagnostics
#
#   ./install.sh                         everything
#   ./install.sh integrate envs assets   just those steps
#
# Environment: CREATIVE_STUDIO_DIR (default ~/CreativeStudio) is where your projects, assets and models live.
# Never: touches the NVIDIA driver, installs global npm/pip packages, or overwrites/deletes a file of yours.
set -euo pipefail

REPO="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
S="${CREATIVE_STUDIO_DIR:-$HOME/CreativeStudio}"
export CREATIVE_STUDIO_DIR="$S"

REPO_PKGS=(
  ffmpeg                         # everything video goes through it (NVENC included in Arch's build)
  kdenlive handbrake             # open-source editor; conversion/compression
  blender krita inkscape         # 3D/Grease Pencil, painting/frame-by-frame, vectors
  glaxnimate opentoonz synfigstudio   # vector/Lottie animation, traditional 2D, 2D with bones
  obs-studio                     # recording (ships with Omarchy; listed so verify can check it)
  inter-font otf-montserrat      # body fonts used by the templates (OFL-1.1)
  uv                             # per-project Python environments
  gum git zstd rsync             # menu, ComfyUI checkout, backups
)
AUR_PKGS=(losslesscut-bin friction)
COMFY_TAG=v0.47.0
ESSENTIAL_MODELS=(z-image-turbo flux2-klein-4b birefnet)
COMMANDS=(creative-studio resolve-prep resolve-status resolve-script-output)
UV_ENVS=(Automation/envs/audio-ai Automation/envs/media MotionGraphics/Manim AI/envs/comfyui)
NPM_PROJECTS=(MotionGraphics/HyperFrames MotionGraphics/MotionCanvas MotionGraphics/Remotion/studio)
# Code that stays in the repo (updates with git pull): linked into the studio folder
CODE_LINKS=(Scripts Automation/Pipelines Automation/Transcription Automation/Resolve Automation/Drift AI/Workflows
            AI/Models/manage_models.py AI/Models/catalog.json)
# Starter material that becomes yours to edit: copied once, never overwritten
STARTERS=(Automation/envs AI/envs MotionGraphics Templates)

BINDING_COMBO="SUPER CTRL"; BINDING_KEY=G; BINDING_DESC="Creative Studio"
MARK_BEGIN=">>> omarchy-creative-studio >>>"
MARK_END="<<< omarchy-creative-studio <<<"

step() { printf '\n\033[1;35m### %s\033[0m\n' "$*"; }
info() { printf '  %s\n' "$*"; }

pending_repo_updates() {  # number of pending official-repo updates, or "error"
  local out rc=0
  out=$(checkupdates 2>/dev/null) || rc=$?
  case $rc in 0) printf '%s\n' "$out" | grep -c . ;; 2) echo 0 ;; *) echo error ;; esac
}

reboot_needed() {  # installed kernel ≠ running kernel
  pacman -Qq linux-omarchy >/dev/null 2>&1 || return 1
  local ver; ver=$(pacman -Q linux-omarchy | awk '{print $2}' | sed 's/^[0-9]*://')
  [[ "$(uname -r)" != "${ver}-omarchy" ]]
}

do_update() {
  step "Full system update (omarchy-update)"
  local n; n=$(pending_repo_updates)
  if [[ "$n" == 0 ]]; then info "System already in sync with the official repositories."; return; fi
  omarchy-update || info "⚠ omarchy-update exited with an error; checking whether the official repos are up to date..."
  n=$(pending_repo_updates)
  if [[ "$n" != 0 ]]; then
    info "✘ Official updates still pending ($n). Installing now would be a partial upgrade."
    info "  Fix the omarchy-update error and run again."; exit 1
  fi
  reboot_needed && info "⚠ New kernel installed; you can keep going and reboot at the end." || true
}

do_packages() {
  step "Official packages"
  local p; for p in "${REPO_PKGS[@]}"; do pacman -Si "$p" >/dev/null || { info "Package not found: $p"; exit 1; }; done
  sudo pacman -S --needed "${REPO_PKGS[@]}"
}

do_aur() {
  step "AUR"
  command -v yay >/dev/null || { info "yay not found (it ships with Omarchy)."; exit 1; }
  yay -S --needed "${AUR_PKGS[@]}"   # yay shows the PKGBUILD/diff before building: review it
}

do_drift() {
  step "Drift (AppImage in ~/Applications)"
  local tag name dir="$HOME/Applications" tmp
  tag=$(curl -fsSL https://api.github.com/repos/CutWire-Studios/Drift/releases/latest | python3 -c 'import json,sys; print(json.load(sys.stdin)["tag_name"])')
  name="Drift-${tag#v}-x86_64.AppImage"
  if [[ -x $dir/$name ]]; then info "✔ $name already there"; return; fi
  mkdir -p "$dir"; tmp=$(mktemp -d)
  local base="https://github.com/CutWire-Studios/Drift/releases/download/$tag"
  curl -fL --progress-bar -o "$tmp/$name" "$base/$name"
  curl -fsSL -o "$tmp/SHA256SUMS" "$base/SHA256SUMS"
  (cd "$tmp" && grep " $name\$" SHA256SUMS | sha256sum -c --quiet -) || { info "✘ checksum mismatch: not installed"; rm -rf "$tmp"; exit 1; }
  install -m 755 "$tmp/$name" "$dir/$name"; rm -rf "$tmp"
  info "✔ $dir/$name (older AppImages are kept)"
  info "  To let Claude Code drive it: claude mcp add --scope user drift -- \"$dir/$name\" --mcp-stdio"
}

# --- integrate -------------------------------------------------------------------
link_one() {  # link_one <target> <link>: create it; never replace a real file or folder
  local t=$1 l=$2
  mkdir -p "$(dirname "$l")"
  if [[ -L $l ]]; then ln -sfn "$t" "$l"
  elif [[ -e $l ]]; then info "! ${l/#$HOME/\~} exists and is not a link; left alone"; return
  else ln -s "$t" "$l"; fi
}

make_folders() {
  mkdir -p "$S"/{Projects/{YouTube,Clients,Experiments},Characters,Presets,Exports/templates,Backups/{studio,resolve},.state/logs} \
           "$S"/Assets/{Fonts,Icons,Overlays,LUTs,Music,SoundEffects,Images,Videos,Textures,HDRIs,Models3D} \
           "$S"/AI/{Inputs,Outputs,Models,user} "$S"/Automation "$S"/Templates/Drift
  info "✔ folders in ${S/#$HOME/\~}"
}

link_code() {
  local c; for c in "${CODE_LINKS[@]}"; do link_one "$REPO/$c" "$S/$c"; done
  info "✔ code linked from the repo (Scripts, Automation, AI/Workflows, model catalog)"
}

copy_starters() {
  local d
  for d in "${STARTERS[@]}"; do
    mkdir -p "$S/$d"
    cp -rn "$REPO/$d/." "$S/$d/"
  done
  info "✔ starter projects copied (existing files kept): envs, MotionGraphics, Templates"
}

link_existing_media() {  # optional links to folders you may already have
  local V="${VIDEOS_DIR:-$HOME/Videos}" sec
  for sec in ${RESOLVE_SECTIONS:-a-roll b-roll animation}; do
    [[ -d $V/$sec ]] && link_one "$V/$sec" "$S/Assets/Videos/$sec"
  done
  [[ -d "$V/Drift Projects" ]] && link_one "$V/Drift Projects" "$S/Projects/Drift"
  if [[ -d $HOME/Music/Studio ]]; then   # omarchy-music-studio
    [[ -d $HOME/Music/Studio/Exports ]] && link_one "$HOME/Music/Studio/Exports" "$S/Assets/Music/music-studio-exports"
    [[ -d $HOME/Music/Studio/Samples ]] && link_one "$HOME/Music/Studio/Samples" "$S/Assets/SoundEffects/music-studio-samples"
    info "✔ Music Studio exports and samples linked into Assets/"
  fi
  return 0
}

link_commands() {
  mkdir -p "$HOME/.local/bin"
  local c dst
  for c in "${COMMANDS[@]}"; do
    dst="$HOME/.local/bin/$c"
    if [[ -e $dst && ! -L $dst ]]; then info "! $dst exists and is not a link; left alone"; continue; fi
    if [[ -L $dst && $(readlink -f "$dst") != "$REPO/Scripts/$c" ]]; then info "! ${dst/#$HOME/\~} already points elsewhere ($(readlink "$dst")); left alone"; continue; fi
    ln -sfn "$REPO/Scripts/$c" "$dst"
  done
  info "✔ commands in ~/.local/bin: ${COMMANDS[*]}"
}

install_launcher() {
  local d="$HOME/.local/share/applications/creative-studio.desktop"
  mkdir -p "$(dirname "$d")"
  if [[ -e $d ]]; then info "✔ launcher already there"; else install -m 644 "$REPO/share/creative-studio.desktop" "$d"; info "✔ launcher: Creative Studio"; fi
}

combo_taken() {  # combo_taken "<MODS>" <KEY> <description>: bound to something else already?
  local mods="$1" key="$2" desc="$3"
  command -v omarchy >/dev/null || return 1
  omarchy menu keybindings --print 2>/dev/null | awk -v want="$mods" -v key="$key" -v desc="$desc" '
    function norm(s,   a, n, i, j, t) { n = split(s, a, " "); for (i = 1; i <= n; i++) for (j = i + 1; j <= n; j++) if (a[j] < a[i]) { t = a[i]; a[i] = a[j]; a[j] = t }; s = ""; for (i = 1; i <= n; i++) s = s a[i] " "; return s }
    { split($0, lr, "→"); split(lr[1], c, "+"); m = c[1]; k = c[2]; gsub(/ /, "", k); d = lr[2]; sub(/^ +/, "", d); sub(/ +$/, "", d)
      if (norm(m) == norm(want) && k == key && d != desc) found = 1 }
    END { exit !found }'
}

install_binding() {
  local lua="$HOME/.config/hypr/bindings.lua" conf="$HOME/.config/hypr/bindings.conf" file kind line
  if [[ -f $lua ]]; then file=$lua; kind=lua
  elif [[ -f $conf ]]; then file=$conf; kind=conf
  else info "! no ~/.config/hypr/bindings.lua or bindings.conf; skipping the keybinding"; return; fi
  if grep -qF "$MARK_BEGIN" "$file" || grep -q 'omarchy-launch-or-focus-tui creative-studio' "$file"; then
    info "✔ keybinding already present in ${file/#$HOME/\~}"; return
  fi
  if combo_taken "$BINDING_COMBO" "$BINDING_KEY" "$BINDING_DESC"; then
    info "! ${BINDING_COMBO// / + } + $BINDING_KEY is already in use: no keybinding added (open the menu with: creative-studio)"; return
  fi
  local c="#"
  if [[ $kind == lua ]]; then c="--"; line="o.bind(\"${BINDING_COMBO// / + } + $BINDING_KEY\", \"$BINDING_DESC\", \"omarchy-launch-or-focus-tui creative-studio\")"
  else line="bindd = $BINDING_COMBO, $BINDING_KEY, $BINDING_DESC, exec, omarchy-launch-or-focus-tui creative-studio"; fi
  cp -a "$file" "$file.bak.$(date +%s)"
  { echo; echo "$c $MARK_BEGIN"; echo "$line"; echo "$c $MARK_END"; } >>"$file"
  info "✔ ${BINDING_COMBO// / + } + $BINDING_KEY added to ${file/#$HOME/\~} (backup next to it)"
}

install_resolve_scripts() {
  local R="$HOME/.local/share/DaVinciResolve/Fusion/Scripts/Edit" f b
  if [[ ! -d $HOME/.local/share/DaVinciResolve ]]; then
    info "! Resolve has not been opened yet: open it once, then run ./install.sh integrate again for its menu scripts"; return
  fi
  mkdir -p "$R"
  for f in "$REPO"/Automation/Resolve/menu/*.lua; do
    b=$(basename "$f")
    if [[ -e $R/$b ]]; then info "✔ Resolve script already there: $b"; continue; fi
    sed "s|@STUDIO@|$S|g" "$f" >"$R/$b"; info "✔ Resolve: Workspace > Scripts > Edit > ${b%.lua}"
  done
}

do_integrate() {
  step "Integration with Omarchy"
  make_folders; link_code; copy_starters; link_existing_media
  link_commands; install_launcher; install_binding; install_resolve_scripts
}

do_envs() {
  step "Environments (uv sync --frozen, npm ci)"
  command -v uv >/dev/null || { info "✘ uv not found (./install.sh packages)"; exit 1; }
  local e p
  for e in "${UV_ENVS[@]}"; do
    [[ -f $S/$e/uv.lock ]] || { info "! no uv.lock in $e (./install.sh integrate first)"; continue; }
    (cd "$S/$e" && uv sync --frozen -q) && info "✔ $e" || { info "✘ uv sync failed: $e"; exit 1; }
  done
  if ! command -v npm >/dev/null; then
    info "✘ npm not found. Install Node.js (Omarchy menu: Install > Development > Node.js), then run: ./install.sh envs"; exit 1
  fi
  for p in "${NPM_PROJECTS[@]}"; do
    if [[ -d $S/$p/node_modules ]]; then info "✔ $p (node_modules present; to redo: npm ci there)"; continue; fi
    (cd "$S/$p" && npm ci --no-audit --no-fund --loglevel=error) && info "✔ $p" || { info "✘ npm ci failed: $p"; exit 1; }
  done
}

do_comfyui() {
  step "ComfyUI $COMFY_TAG (127.0.0.1 only)"
  local A="$S/AI/ComfyUI"
  if [[ -d $A/.git ]]; then
    local cur; cur=$(git -C "$A" describe --tags 2>/dev/null || true)
    [[ $cur == "$COMFY_TAG" ]] && info "✔ on tag $cur" || info "! on ${cur:-?} (pinned: $COMFY_TAG): left as it is"
  else
    git clone -q --depth 1 --branch "$COMFY_TAG" https://github.com/comfyanonymous/ComfyUI.git "$A" && info "✔ cloned $COMFY_TAG"
  fi
  if [[ -e $A/extra_model_paths.yaml ]]; then info "✔ extra_model_paths.yaml already there"
  else sed "s|@STUDIO@|$S|g" "$REPO/share/extra_model_paths.yaml.in" >"$A/extra_model_paths.yaml"; info "✔ models are read from $S/AI/Models"; fi
  [[ -x $S/AI/envs/comfyui/.venv/bin/python ]] || info "  next: ./install.sh envs (creates the ComfyUI environment)"
}

do_models() {
  step "Essential AI models"
  "$S/Scripts/manage-models.sh" plan "${ESSENTIAL_MODELS[@]}"
  if [[ -t 0 ]]; then
    read -r -p "  Download them now? [y/N] " a
    [[ ${a,,} == y ]] || { info "skipped (later: creative-studio manage-models install ${ESSENTIAL_MODELS[*]})"; return; }
  fi
  "$S/Scripts/manage-models.sh" install "${ESSENTIAL_MODELS[@]}"
  info "Optional models: creative-studio manage-models list"
}

do_assets() {
  step "Free assets (fonts, icons, overlays)"
  "$S/Scripts/fetch-assets.sh"
}

do_verify() {
  step "Verify"
  local miss=() p
  for p in "${REPO_PKGS[@]}" "${AUR_PKGS[@]}"; do pacman -Qq "$p" >/dev/null 2>&1 || miss+=("$p"); done
  (( ${#miss[@]} )) && info "✘ Missing packages: ${miss[*]}" || info "✔ All studio packages installed."
  if [[ -x $S/Scripts/check-studio.sh ]]; then "$S/Scripts/check-studio.sh"; else info "✘ run ./install.sh integrate first"; fi
  reboot_needed && info "⚠ Reboot to use the new kernel." || true
  (( ${#miss[@]} == 0 ))
}

usage() { sed -n '2,26p' "$0"; }

(( $# )) || set -- all
for s in "$@"; do
  case "$s" in
    update)    do_update ;;
    packages)  do_packages ;;
    aur)       do_aur ;;
    drift)     do_drift ;;
    integrate) do_integrate ;;
    envs)      do_envs ;;
    comfyui)   do_comfyui ;;
    models)    do_models ;;
    assets)    do_assets ;;
    verify)    do_verify ;;
    all)       do_update; do_packages; do_aur; do_drift; do_integrate; do_envs; do_comfyui; do_models; do_assets
               do_verify || true
               step "Done. Press Super+Ctrl+G (or run creative-studio)" ;;
    -h|--help|help) usage ;;
    *) usage; exit 2 ;;
  esac
done
