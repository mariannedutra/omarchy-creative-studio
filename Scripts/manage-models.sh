#!/usr/bin/env bash
# manage-models.sh — AI model catalog, disk budget and verified downloads. See --help.
exec python3 "${CREATIVE_STUDIO_DIR:-$HOME/CreativeStudio}/AI/Models/manage_models.py" "$@"
