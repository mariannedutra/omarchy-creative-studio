#!/usr/bin/env bash
# generate-subtitles.sh — transcribe and write SRT/VTT/word-by-word subtitles (Faster Whisper, on the GPU).
#   creative-studio generate-subtitles <media> [--language en] [--align] [--out DIR] [--prompt "terms"]
S="${CREATIVE_STUDIO_DIR:-$HOME/CreativeStudio}"
exec "$S/Automation/envs/audio-ai/run" python "$S/Automation/Transcription/transcribe.py" "$@"
