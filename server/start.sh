#!/usr/bin/env bash
set -euo pipefail

export GODOT_PORT="${GODOT_PORT:-9090}"
export STATUS_FILE="${STATUS_FILE:-/app/status.json}"
export PORT="${PORT:-10000}"

echo "[START] Launching Godot 4.3 headless Physics Arena server on :$GODOT_PORT..."
godot4 --headless --path /app res://scenes/server/server_main.tscn -- --port="$GODOT_PORT" --status-file="$STATUS_FILE" &
GODOT_PID=$!

echo "[START] Launching HTTP/WebSocket gateway on :$PORT..."
node /app/gateway.mjs &
GW_PID=$!

cleanup() {
  echo "[START] Shutting down (godot=$GODOT_PID gateway=$GW_PID)..."
  kill "$GW_PID" "$GODOT_PID" 2>/dev/null || true
  wait "$GW_PID" "$GODOT_PID" 2>/dev/null || true
}
trap cleanup EXIT INT TERM

# Exit container if either Godot or gateway terminates unexpectedly so Render restarts cleanly
wait -n "$GODOT_PID" "$GW_PID"
EXIT_CODE=$?
echo "[START] Child process exited with code $EXIT_CODE — stopping container."
exit "$EXIT_CODE"
