#!/usr/bin/env bash
set -euo pipefail

export GODOT_PORT="${GODOT_PORT:-9090}"
export STATUS_FILE="${STATUS_FILE:-/app/status.json}"
export PORT="${PORT:-10000}"

echo "[START] Launching Godot 4.3 headless Physics Arena server on :$GODOT_PORT..."
godot4 --headless --path /app res://scenes/server/server_main.tscn -- --port="$GODOT_PORT" --status-file="$STATUS_FILE" &
GODOT_PID=$!

cleanup() {
  echo "[START] Stopping Godot server ($GODOT_PID)..."
  kill "$GODOT_PID" 2>/dev/null || true
}
trap cleanup EXIT INT TERM

sleep 1.2
echo "[START] Launching HTTP/WebSocket gateway on :$PORT..."
exec node /app/gateway.mjs
