# PHYSICS ARENA — Dedicated Multiplayer Server & ₹0 Hosting Guide

This folder contains the **real authoritative Godot 4.3 headless multiplayer server** (`scenes/server/server_main.tscn`) plus a zero-dependency Node.js HTTP/WebSocket gateway (`server/gateway.mjs`).

## Honest Cost & Free-Tier Breakdown (₹0 Budget)

| Category | Option | Cost | Always-On? | Notes |
|---|---|---|---|---|
| **Free software** | Godot 4.3 headless + Node.js gateway | ₹0 | N/A | MIT / open-source, self-hostable anywhere |
| **Free sleeping cloud tier** | **Render Free Web Service** (`server/render.yaml`) | ₹0 | **No** (sleeps after ~15 min idle) | Cold start takes ~20–50s. Game client automatically calls `GET /health` to wake it up and retries WebSocket connect. |
| **Free always-on VPS** | Oracle Cloud Always Free (ARM Ampere) | ₹0 | Yes (if account approved) | Best free option for zero sleep, requires card verification |
| **Paid always-on tier** | Render Starter / Railway Hobby / Hetzner VPS | Paid | Yes | No cold starts, lowest jitter |

> **Never trust claims of "free forever zero-sleep hosting" without checking provider limits.** Render Free works out-of-the-box for ₹0 with zero credit card using `server/render.yaml`, and this game includes a built-in wake-up ping & reconnect UI specifically for that sleep behavior.

## Deploy on Render Free Tier (Phone Browser Only — 3 Minutes)

1. Open [https://dashboard.render.com](https://dashboard.render.com) on your phone and sign in with GitHub.
2. Tap **New + → Blueprint** and select this GitHub repository (`physics-arena`).
3. Render automatically reads `server/render.yaml`, builds `server/Dockerfile`, and starts:
   - Godot 4.3 headless server on internal port `9090`
   - Node.js gateway on public HTTPS/WSS `$PORT`
4. Copy your assigned public URL, e.g. `https://physics-arena-xxxx.onrender.com`.
5. In the **Physics Arena** Android app → **Settings → Online Multiplayer Server**, enter:
   ```
   wss://physics-arena-xxxx.onrender.com/ws
   ```
6. Tap **CHECK / WAKE SERVER** → verify `✓ Server ONLINE (HTTP 200)` → go back and tap **QUICK MATCH ONLINE** or **CREATE ROOM**!

## Security Notes
- No private API keys or credentials are stored inside the Android APK.
- All room access, scores, knockbacks, KOs, timers, and winners are validated **server-side**.
- Per-peer RPC rate-limiting guards against packet flooding.
