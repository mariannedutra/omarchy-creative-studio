#!/usr/bin/env bash
# comfyui.sh — run the studio's ComfyUI on 127.0.0.1 ONLY (never exposed to the network).
#   comfyui.sh [start|stop|status|open] [--manager] [--port 8188] [-- extra ComfyUI args]
# --manager turns on ComfyUI-Manager (installs custom nodes from the internet: check where they come from first).
set -euo pipefail
CS="${CREATIVE_STUDIO_DIR:-$HOME/CreativeStudio}"; APP=$CS/AI/ComfyUI; ENV=$CS/AI/envs/comfyui
STATE=$CS/.state; LOG=$STATE/logs/comfyui.log; PIDF=$STATE/comfyui.pid; mkdir -p "$STATE/logs"
cmd=${1:-start}; [[ $# -gt 0 ]] && shift
port=8188; extra=(); manager=0
while [[ $# -gt 0 ]]; do case "$1" in --manager) manager=1;; --port) port=$2; shift;; --) shift; extra+=("$@"); break;; *) extra+=("$1");; esac; shift; done
running() { [[ -f $PIDF ]] && kill -0 "$(cat "$PIDF")" 2>/dev/null; }
case $cmd in
  start)
    [[ -d $APP ]] || { echo "✘ ComfyUI is not installed: ./install.sh comfyui" >&2; exit 1; }
    if running; then echo "✔ already running: http://127.0.0.1:$port (pid $(cat "$PIDF"))"; exit 0; fi
    args=(--listen 127.0.0.1 --port "$port" --input-directory "$CS/AI/Inputs" --output-directory "$CS/AI/Outputs"
          --user-directory "$CS/AI/user" --disable-auto-launch)
    (( manager )) && args+=(--enable-manager)
    cd "$APP"
    nohup uv run --project "$ENV" --frozen python main.py "${args[@]}" "${extra[@]}" >"$LOG" 2>&1 &
    echo $! >"$PIDF"
    for _ in $(seq 1 90); do curl -s "http://127.0.0.1:$port/system_stats" >/dev/null && break; sleep 1; done
    if curl -s "http://127.0.0.1:$port/system_stats" >/dev/null; then echo "✔ ComfyUI at http://127.0.0.1:$port  (log: $LOG)"
    else echo "✘ it did not start; see $LOG" >&2; tail -20 "$LOG" >&2; exit 1; fi ;;
  stop) if running; then pkill -TERM -P "$(cat "$PIDF")" 2>/dev/null || true; kill "$(cat "$PIDF")" 2>/dev/null || true; rm -f "$PIDF"; echo "✔ stopped"; else echo "not running"; fi ;;
  status) running && { echo "running (pid $(cat "$PIDF"))"; curl -s "http://127.0.0.1:$port/system_stats" | python3 -m json.tool | head -30; } || echo "stopped" ;;
  open) running || "$0" start; xdg-open "http://127.0.0.1:$port" >/dev/null 2>&1 & ;;
  *) sed -n 2,4p "$0"; exit 1 ;;
esac
