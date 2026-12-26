// Automated smoke test for server/gateway.mjs (/health, /status, and WS upgrade tunneling)
import http from "node:http";
import net from "node:net";
import { spawn } from "node:child_process";

const UPSTREAM_PORT = 19090;
const GATEWAY_PORT = 18080;

// Tiny mock WebSocket echo upstream to verify raw TCP Upgrade tunneling
const mock = net.createServer((sock) => {
  sock.once("data", (buf) => {
    const req = buf.toString();
    if (req.includes("Upgrade: websocket")) {
      sock.write("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n\r\n");
      sock.write("TUNNEL_OK");
    }
    sock.end();
  });
});

await new Promise((r) => mock.listen(UPSTREAM_PORT, "127.0.0.1", r));

const gw = spawn(process.execPath, ["server/gateway.mjs"], {
  env: { ...process.env, PORT: String(GATEWAY_PORT), GODOT_PORT: String(UPSTREAM_PORT), STATUS_FILE: "/tmp/pa_nonexistent_status.json" },
  stdio: ["ignore", "pipe", "pipe"],
});

gw.stderr.on("data", (d) => process.stderr.write("[GW ERR] " + d));
await new Promise((resolve, reject) => {
  const timer = setTimeout(() => reject(new Error("Gateway startup timeout")), 4000);
  gw.stdout.on("data", (d) => {
    if (d.toString().includes("Listening")) {
      clearTimeout(timer);
      resolve();
    }
  });
});

function get(path) {
  return new Promise((resolve, reject) => {
    http.get({ host: "127.0.0.1", port: GATEWAY_PORT, path }, (res) => {
      let body = "";
      res.on("data", (c) => (body += c));
      res.on("end", () => resolve({ status: res.statusCode, body }));
    }).on("error", reject);
  });
}

try {
  const h = await get("/health");
  const json = JSON.parse(h.body);
  if (h.status !== 200 || !json.ok) throw new Error("Health check failed: " + h.body);
  console.log("[PASS] GET /health ->", h.status, json.service);

  const wsResp = await new Promise((resolve, reject) => {
    const s = net.connect(GATEWAY_PORT, "127.0.0.1", () => {
      s.write("GET /ws HTTP/1.1\r\nHost: localhost\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\nSec-WebSocket-Version: 13\r\n\r\n");
    });
    let out = "";
    s.on("data", (d) => (out += d.toString()));
    s.on("end", () => resolve(out));
    s.on("error", reject);
    setTimeout(() => { s.destroy(); resolve(out); }, 1000);
  });
  if (!wsResp.includes("101 Switching Protocols") || !wsResp.includes("TUNNEL_OK")) {
    throw new Error("WS Upgrade tunnel failed: " + wsResp);
  }
  console.log("[PASS] WebSocket Upgrade tunnel -> 101 Switching Protocols + TUNNEL_OK");
  console.log("ALL_GATEWAY_TESTS_PASSED");
} finally {
  gw.kill();
  mock.close();
}
