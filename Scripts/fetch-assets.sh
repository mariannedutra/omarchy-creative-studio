#!/usr/bin/env bash
# fetch-assets.sh — download the free asset library into ~/CreativeStudio/Assets, keeping each license file next to it.
#
#   fetch-assets.sh [fonts] [icons] [overlays] [--dry-run]      (no step = all of them)
#
#   fonts     Bebas Neue (titles) and Caveat (handwritten), both OFL-1.1, linked into ~/.local/share/fonts
#             (Inter and Montserrat come from the Arch packages inter-font and otf-montserrat)
#   icons     Lucide (ISC), Tabler (MIT), Phosphor (MIT): SVG, from the npm registry at pinned versions
#   overlays  film grain, vignette, light leaks and dust, synthesized locally (gen-overlays.sh, CC0)
#
# Everything here allows commercial use (monetized videos) without on-screen credit: see docs/ASSET-LICENSES.md.
# Never overwrites: a folder that already exists is skipped.
set -euo pipefail
S="${CREATIVE_STUDIO_DIR:-$HOME/CreativeStudio}"; A="$S/Assets"
LUCIDE=1.88.0; TABLER=3.55.0; PHOSPHOR=2.0.8
DRY=0; STEPS=()
for a in "$@"; do case $a in --dry-run) DRY=1;; -h|--help) sed -n 2,12p "$0"; exit 0;; fonts|icons|overlays) STEPS+=("$a");;
  *) echo "unknown step: $a" >&2; exit 1;; esac; done
[[ ${#STEPS[@]} -eq 0 ]] && STEPS=(fonts icons overlays)

ok()   { printf '  \e[32m✔\e[0m %s\n' "$*"; }
hdr()  { printf '\n\e[1;36m== %s\e[0m\n' "$*"; }
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

get() {  # get <url> <file>
  if (( DRY )); then echo "  [dry-run] download $1"; return; fi
  curl -fsSL --retry 3 -o "$2" "$1"
}

font() {  # font <name> <license-url> <font-url>...
  local name=$1 lic=$2; shift 2
  local d="$A/Fonts/$name"
  if [[ -d $d ]]; then ok "already there: Fonts/$name"
  else
    (( DRY )) || mkdir -p "$d"
    get "$lic" "$d/OFL.txt"
    for u in "$@"; do get "$u" "$d/$(basename "${u%%\?*}" | sed 's/%5B/[/; s/%5D/]/')"; done
    ok "Fonts/$name"
  fi
  if (( ! DRY )); then
    local l="$HOME/.local/share/fonts/CreativeStudio/$name"
    mkdir -p "$(dirname "$l")"
    [[ -e $l || -L $l ]] || ln -s "$d" "$l"
  fi
}

icons() {  # icons <name> <tarball-url> <path-inside-package> <dest-subfolder>
  local name=$1 url=$2 inner=$3 sub=$4
  local d="$A/Icons/$name"
  if [[ -d $d/$sub ]]; then ok "already there: Icons/$name/$sub"; return; fi
  if (( DRY )); then echo "  [dry-run] $url → Icons/$name/$sub"; return; fi
  [[ -f $TMP/$name.tgz ]] || get "$url" "$TMP/$name.tgz"
  mkdir -p "$TMP/$name" "$d"
  tar -xzf "$TMP/$name.tgz" -C "$TMP/$name"
  cp -rn "$TMP/$name/package/$inner" "$d/$sub"
  cp -n "$TMP/$name/package/LICENSE" "$d/LICENSE" 2>/dev/null || true
  ok "Icons/$name/$sub ($(find "$d/$sub" -name '*.svg' | wc -l) SVGs)"
}

for s in "${STEPS[@]}"; do case $s in
  fonts)
    hdr "Fonts"
    font BebasNeue https://raw.githubusercontent.com/dharmatype/Bebas-Neue/master/OFL.txt \
      "https://raw.githubusercontent.com/dharmatype/Bebas-Neue/master/fonts/BebasNeue(2018)ByDhamraType/otf/BebasNeue-Regular.otf"
    font Caveat https://raw.githubusercontent.com/google/fonts/main/ofl/caveat/OFL.txt \
      "https://raw.githubusercontent.com/google/fonts/main/ofl/caveat/Caveat%5Bwght%5D.ttf"
    (( DRY )) || fc-cache -f "$HOME/.local/share/fonts" >/dev/null
    ;;
  icons)
    hdr "Icons (SVG)"
    icons lucide   "https://registry.npmjs.org/lucide-static/-/lucide-static-$LUCIDE.tgz" icons svg
    icons tabler   "https://registry.npmjs.org/@tabler/icons/-/icons-$TABLER.tgz" icons/outline outline
    icons tabler   "https://registry.npmjs.org/@tabler/icons/-/icons-$TABLER.tgz" icons/filled filled
    for w in thin light regular bold fill duotone; do
      icons phosphor "https://registry.npmjs.org/@phosphor-icons/core/-/core-$PHOSPHOR.tgz" "assets/$w" "$w"
    done
    ;;
  overlays)
    hdr "Overlays (generated here)"
    if (( DRY )); then "$S/Scripts/gen-overlays.sh" --dry-run; else "$S/Scripts/gen-overlays.sh"; fi
    ;;
esac; done
echo
