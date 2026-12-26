// PHYSICS ARENA — Zero-Dependency HTTP Health + WebSocket Upgrade Proxy Gateway
// Listens on $PORT (e.g. Render/Railway/Koyeb/HF Spaces).
//   GET /health, GET /status, GET /  -> 200 JSON health check + live room/player metrics
//   WS Upgrade (/ws or /)            -> raw TCP tunnel to headless Godot server on 127.0.0.1:$GODOT_PORT

import http from "node:http";
import net from "node:net";
import fs from "node:fs";

const PUBLIC_PORT = parseInt(process.env.PORT || "10000", 10);
const GODOT_HOST = process.env.GODOT_HOST || "127.0.0.1";
const GODOT_PORT = parseInt(process.env.GODOT_PORT || "9090", 10);
const STATUS_FILE = process.env.STATUS_FILE || "/app/status.json";

let activeWsConnections = 0;

function readGodotStatus() {
  try {
    if (fs.existsSync(STATUS_FILE)) {
      return JSON.parse(fs.readFileSync(STATUS_FILE, "utf8"));
    }
  } catch {
    // ignore transient read during write
  }
  return { status: "starting", rooms: 0, players: 0 };
}

const server = http.createServer((req, res) => {
  res.setHeader("Access-Control-Allow-Origin", "*");
  res.setHeader("Access-Control-Allow-Methods", "GET, HEAD, OPTIONS");
  if (req.method === "OPTIONS") {
    res.writeHead(204);
    res.end();
    return;
  }

  const urlPath = (req.url || "/").split("?")[0];
  if (urlPath === "/health" || urlPath === "/status" || urlPath === "/") {
    const g = readGodotStatus();
    res.writeHead(200, { "Content-Type": "application/json" });
    if (req.method === "HEAD") {
      res.end();
      return;
    }
    res.end(
      JSON.stringify({
        ok: true,
        service: "physics-arena-gateway",
        ws_connections: activeWsConnections,
        godot: g,
        note: "Free PaaS tiers sleep when idle; /health wakes this container before WebSocket connect.",
      })
    );
    return;
  }

  res.writeHead(404, { "Content-Type": "application/json" });
  res.end(JSON.stringify({ error: "not_found" }));
});

server.on("upgrade", (req, clientSocket, head) => {
  activeWsConnections++;
  clientSocket.setNoDelay(true);
  const upstream = net.connect(GODOT_PORT, GODOT_HOST, () => {
    upstream.setNoDelay(true);
    // Forward exact HTTP Upgrade handshake to Godot WebSocketMultiplayerPeer
    let rawHeaders = `${req.method} / HTTP/${req.httpVersion}\r\n`;
    for (let i = 0; i < req.rawHeaders.length; i += 2) {
      rawHeaders += `${req.rawHeaders[i]}: ${req.rawHeaders[i + 1]}\r\n`;
    }
    rawHeaders += "\r\n";
    upstream.write(rawHeaders);
    if (head && head.length > 0) upstream.write(head);
    upstream.pipe(clientSocket);
    clientSocket.pipe(upstream);
  });

  let closed = false;
  const cleanup = () => {
    if (closed) return;
    closed = true;
    activeWsConnections = Math.max(0, activeWsConnections - 1);
    clientSocket.destroy();
    upstream.destroy();
  };

  upstream.on("error", cleanup);
  clientSocket.on("error", cleanup);
  upstream.on("close", cleanup);
  clientSocket.on("close", cleanup);
});

server.listen(PUBLIC_PORT, "0.0.0.0", () => {
  console.log(`[GATEWAY] Listening on :${PUBLIC_PORT} -> Godot ws://${GODOT_HOST}:${GODOT_PORT}`);
});

process.on("SIGTERM", () => server.close(() => process.exit(0)));
process.on("SIGINT", () => server.close(() => process.exit(0)));
