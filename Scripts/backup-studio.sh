#!/usr/bin/env bash
# backup-studio.sh — back up what is YOURS in the studio folder (what cannot be downloaded or reinstalled).
#
#   backup-studio.sh [--dest DIR] [--with-outputs] [--dry-run] [--keep N]
#
# In:   projects, characters, templates, presets, assets you added, ComfyUI settings (AI/user), and from outside the
#       folder: the launcher, the keybinding block and the Resolve Lua scripts.
# Out (and why):
#   AI/Models (sha256 in the catalog: manage-models.sh install), .venv and node_modules (lockfiles: install.sh envs),
#   AI/ComfyUI (pinned tag), Backups/ (this destination), AI/Outputs (intermediate results; --with-outputs adds them),
#   regenerable overlays (gen-overlays.sh), and the code linked from the repo (it lives in git).
# Symlinks (to ~/Videos, ~/Music...) are stored as LINKS, not copies.
# Resolve projects: run CreativeStudio_Backup from Resolve's Scripts menu (exports .drp files).
#
# Output: <dest>/creative-studio_<date-time>.tar.zst (default: ~/CreativeStudio/Backups/studio). Never overwrites.
# --keep N deletes the OLDEST backups in that folder, keeping the newest N (only when you ask for it).
set -euo pipefail
S="${CREATIVE_STUDIO_DIR:-$HOME/CreativeStudio}"
DEST="$S/Backups/studio"; OUTPUTS=0; DRY=0; KEEP=0
while [[ $# -gt 0 ]]; do case $1 in
  --dest) DEST=$2; shift;; --with-outputs) OUTPUTS=1;; --dry-run) DRY=1;; --keep) KEEP=$2; shift;;
  -h|--help) sed -n 2,18p "$0"; exit 0;; *) echo "unknown option: $1" >&2; exit 1;; esac; shift; done

STAMP=$(date +%Y-%m-%d_%H%M%S); OUT="$DEST/creative-studio_$STAMP.tar.zst"
[[ -e $OUT ]] && { echo "✘ already exists: $OUT" >&2; exit 1; }

EXCL=(--exclude="./AI/ComfyUI" --exclude="./Backups" --exclude="*/.venv" --exclude="*/node_modules"
      --exclude="*/__pycache__" --exclude="./.state" --exclude="./Assets/Overlays/studio-generated/*.mov")
(( OUTPUTS )) || EXCL+=(--exclude="./AI/Outputs")
# AI/Models: only the catalog (the folders with the weights stay out)
while IFS= read -r d; do EXCL+=(--exclude="./${d#"$S"/}"); done < <(find "$S/AI/Models" -mindepth 1 -maxdepth 1 -type d 2>/dev/null)

# From outside the folder: copied into a temporary "_system" folder inside the archive
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
SYS="$TMP/_system"; mkdir -p "$SYS"
cp -a "$HOME/.local/share/applications/creative-studio.desktop" "$SYS/" 2>/dev/null || true
sed -n '/>>> omarchy-creative-studio >>>/,/<<< omarchy-creative-studio <<</p' "$HOME/.config/hypr/bindings.lua" >"$SYS/bindings-creative-studio.lua" 2>/dev/null || true
cp -a "$HOME"/.local/share/DaVinciResolve/Fusion/Scripts/Edit/CreativeStudio_*.lua "$SYS/" 2>/dev/null || true
( cd "$S/AI/ComfyUI" && git describe --tags ) >"$SYS/comfyui-version.txt" 2>/dev/null || true
cat >"$SYS/README.txt" <<EOF
Creative Studio backup from $STAMP.
To restore on a new machine:
  1. clone omarchy-creative-studio and run ./install.sh (packages, environments, ComfyUI, models)
  2. extract into ~ (creates ~/CreativeStudio; the system files land in ~/CreativeStudio/_system):
       tar --zstd -xf $(basename "$OUT") -C ~
  3. ./install.sh integrate puts the launcher, keybinding and Resolve scripts back.
Links to ~/Videos or ~/Music only work if those originals exist.
EOF

TARGS=("${EXCL[@]}" --transform 's|^\./|CreativeStudio/|' --transform 's|^_system|CreativeStudio/_system|' -C "$S" . -C "$TMP" _system)
if (( DRY )); then
  echo "[dry-run] destination: $OUT"
  printf '[dry-run] left out: %s\n' "${EXCL[@]#--exclude=}"
  echo "[dry-run] size before compression: $(tar -cf - "${TARGS[@]}" 2>/dev/null | wc -c | numfmt --to=iec)"
  echo "[dry-run] from outside the folder (go to CreativeStudio/_system):"; ls -1 "$SYS" | sed 's/^/    /'
  exit 0
fi

mkdir -p "$DEST"
echo "→ creating $OUT"
tar --zstd -cf "$OUT" "${TARGS[@]}" 2>&1 | grep -v "file changed as we read it" || true
echo "✔ $(du -h "$OUT" | cut -f1)  $OUT"
echo "  check it: tar --zstd -tf \"$OUT\" | less"

if (( KEEP > 0 )); then
  mapfile -t old < <(ls -1t "$DEST"/creative-studio_*.tar.zst 2>/dev/null | tail -n +$((KEEP + 1)))
  for f in "${old[@]}"; do rm -v -- "$f"; done
fi
