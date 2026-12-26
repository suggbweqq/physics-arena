extends Node
## PHYSICS ARENA — Global Configuration & Physics Constants

const GAME_VERSION := "2.8.0"
const MAX_ROOM_PLAYERS := 10
const MIN_ROOM_PLAYERS := 2
const DEFAULT_PORT := 9090
const SERVER_TICK_RATE := 30.0
const SNAPSHOT_RATE := 12.0
const RECONNECT_GRACE_SEC := 45.0
const MAX_RPC_PER_SEC := 45
const MAX_PLAYER_SPEED_CHECK := 24.0

# Player physics constants (shared between server & client prediction)
const GRAVITY := 26.0
const MOVE_SPEED := 9.2
const GROUND_ACCEL := 52.0
const GROUND_DECEL := 44.0
const AIR_ACCEL := 26.0
const AIR_DECEL := 8.0
const JUMP_VELOCITY := 12.2
const JUMP_CUT_MULT := 0.52
const COYOTE_TIME := 0.14
const JUMP_BUFFER_TIME := 0.15
const SLIDE_SPEED := 14.2
const SLIDE_DURATION := 0.52
const SLIDE_COOLDOWN := 0.9
const PLAYER_RADIUS := 0.58
const PLAYER_HEIGHT := 1.65
const MAX_STEP_UP := 0.65
const PUNCH_RANGE := 2.35
const PUNCH_COOLDOWN := 0.55
const PUNCH_IMPULSE := 14.5
const THROW_COOLDOWN := 1.0
const THROW_SPEED := 10.2
const THROW_UP_SPEED := 5.8
const RAGDOLL_KNOCK_THRESHOLD := 11.5
const MAX_THROWABLES_PER_ROOM := 18

# Default server presets (no secrets stored in client!)
const DEFAULT_SERVER_URL := "wss://physics-arena-server-hhqd.onrender.com/ws"
const SERVER_PRESETS := [
	{"label": "Cloud Server (Singapore — Fast!)", "url": "wss://physics-arena-server-hhqd.onrender.com/ws"},
	{"label": "Cloud Server (US Backup)", "url": "wss://physics-arena-server.onrender.com/ws"},
	{"label": "Local / LAN Server (9090)", "url": "ws://127.0.0.1:9090"},
]

# Distinct player ring colors for up to 10 players
const PLAYER_RING_COLORS := [
	Color(0.18, 0.78, 1.0),   # Sky Cyan
	Color(1.0, 0.34, 0.38),   # Coral Red
	Color(0.32, 0.94, 0.42),  # Lime Green
	Color(1.0, 0.82, 0.18),   # Sun Gold
	Color(0.76, 0.42, 1.0),   # Electric Violet
	Color(1.0, 0.56, 0.16),   # Tangerine
	Color(1.0, 0.42, 0.78),   # Bubblegum Pink
	Color(0.24, 0.92, 0.82),  # Mint Aqua
	Color(0.95, 0.95, 0.98),  # Pearl White
	Color(0.58, 0.68, 1.0),   # Periwinkle
]

func http_health_url_from_ws(ws_url: String) -> String:
	var u := ws_url.strip_edges()
	if u.ends_with("/ws"):
		u = u.substr(0, u.length() - 3)
	if u.begins_with("wss://"):
		return "https://" + u.substr(6) + "/health"
	elif u.begins_with("ws://"):
		return "http://" + u.substr(5) + "/health"
	return "https://" + u + "/health"
