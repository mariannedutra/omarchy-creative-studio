#!/usr/bin/env bash
# comfy-run.sh — generate/edit images and remove backgrounds with the local ComfyUI, without opening its UI. See --help.
exec python3 "${CREATIVE_STUDIO_DIR:-$HOME/CreativeStudio}/AI/Workflows/comfy_run.py" "$@"
