#!/usr/bin/env bash
# prepare-video.sh — shortcut for Automation/Pipelines/prepare_video.py (see --help).
#   creative-studio prepare-video ./recordings --language en --proxies --subtitles [--dry-run]
exec python3 "${CREATIVE_STUDIO_DIR:-$HOME/CreativeStudio}/Automation/Pipelines/prepare_video.py" "$@"
