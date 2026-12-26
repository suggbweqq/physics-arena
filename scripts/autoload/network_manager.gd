extends Node
## PHYSICS ARENA — Real Online Multiplayer Network Manager (Godot 4 WebSocketMultiplayerPeer)
## Shared exact RPC contract between Android client and dedicated headless Godot 4 server.

signal connection_state_changed(state: String, detail: String)
signal room_state_updated(state: Dictionary)
signal room_error(message: String)
signal match_started(payload: Dictionary)
signal snapshot_received(snapshot: Dictionary)
signal match_event_received(event: Dictionary)
signal match_ended(results: Dictionary)
signal ping_updated(rtt_ms: int)

# Server-side signals (consumed by server_main.gd)
signal srv_peer_connected(peer_id: int)
signal srv_peer_disconnected(peer_id: int)
signal srv_req_create_room(peer_id: int, profile: Dictionary, is_public: bool, map_id: String, mode_id: String, bomb_rain: bool)
signal srv_req_join_room(peer_id: int, code: String, profile: Dictionary)
signal srv_req_quick_match(peer_id: int, profile: Dictionary)
signal srv_req_reconnect(peer_id: int, token: String, profile: Dictionary)
signal srv_req_leave_room(peer_id: int)
signal srv_req_toggle_ready(peer_id: int)
signal srv_req_update_settings(peer_id: int, map_id: String, mode_id: String, bomb_rain: bool)
signal srv_req_start_match(peer_id: int)
signal srv_req_rematch(peer_id: int)
signal srv_req_throw(peer_id: int, throw_seq: int)
signal srv_input_received(peer_id: int, inp: Dictionary)

var is_server: bool = false
var is_offline_sandbox: bool = false
var peer: WebSocketMultiplayerPeer
var conn_state: String = "disconnected" # disconnected, waking, connecting, connected
var current_server_url: String = ""
var current_room: Dictionary = {}
var last_match_payload: Dictionary = {}
var last_results: Dictionary = {}
var session_token: String = ""
var rtt_ms: int = 0
var _ping_timer: float = 0.0
var _http_wake: HTTPRequest
var _pending_after_connect: Callable
var _has_pending: bool = false
var _auto_reconnect_timer: float = 0.0
var _wants_connected: bool = false
var _last_room_code: String = ""

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	session_token = "tok_%x_%x" % [rng.randi(), rng.randi()]
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)

func build_profile() -> Dictionary:
	return {
		"player_id": str(SaveSystem.data.get("player_id", "pa_local")),
		"name": str(SaveSystem.data.get("player_name", "Brawler")).substr(0, 16),
		"character_id": str(SaveSystem.data.get("character_id", "nova_titan")),
		"color_index": int(SaveSystem.data.get("color_index", 0)),
		"accessory_id": str(SaveSystem.data.get("accessory_id", "default")),
		"token": session_token,
	}

# ---------------------------------------------------------------------------
# Dedicated Server Start (called by server_main.gd)
# ---------------------------------------------------------------------------
func start_server(port: int) -> Error:
	is_server = true
	is_offline_sandbox = false
	peer = WebSocketMultiplayerPeer.new()
	var err := peer.create_server(port, "0.0.0.0")
	if err == OK:
		multiplayer.multiplayer_peer = peer
		conn_state = "server"
	return err

# ---------------------------------------------------------------------------
# Client Connect + Free-Tier Wake-Up Ping
# ---------------------------------------------------------------------------
func connect_to_server(ws_url: String, after_connect: Callable = Callable()) -> void:
	is_server = false
	is_offline_sandbox = false
	_wants_connected = true
	current_server_url = ws_url.strip_edges()
	if current_server_url == "":
		current_server_url = GameConfig.DEFAULT_SERVER_URL
	if after_connect.is_valid():
		_pending_after_connect = after_connect
		_has_pending = true
	if is_online():
		if _has_pending:
			_has_pending = false
			_pending_after_connect.call()
		return

	# Try lightweight /health wake-up ping first for sleeping HTTPS/WSS hosts (Render Free etc.)
	if current_server_url.begins_with("wss://"):
		_set_state("waking", "Waking up cloud server...")
		_send_wake_ping(GameConfig.http_health_url_from_ws(current_server_url))
	else:
		_open_websocket()

func _send_wake_ping(url: String) -> void:
	if _http_wake:
		_http_wake.queue_free()
	_http_wake = HTTPRequest.new()
	_http_wake.timeout = 55.0
	add_child(_http_wake)
	_http_wake.request_completed.connect(_on_wake_done)
	var err := _http_wake.request(url)
	if err != OK:
		_open_websocket()

func _on_wake_done(_result: int, _response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if _http_wake:
		_http_wake.queue_free()
		_http_wake = null
	if not _wants_connected:
		return
	_open_websocket()

func _open_websocket() -> void:
	disconnect_net(false)
	_set_state("connecting", "Connecting to " + current_server_url)
	peer = WebSocketMultiplayerPeer.new()
	var err := peer.create_client(current_server_url)
	if err != OK:
		_set_state("disconnected", "Connection failed (err %d)" % err)
		room_error.emit("Could not connect to server: " + current_server_url)
		return
	multiplayer.multiplayer_peer = peer

func disconnect_net(clear_intent := true) -> void:
	if clear_intent:
		_wants_connected = false
		_has_pending = false
		_last_room_code = ""
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	peer = null
	if clear_intent:
		current_room = {}
		_set_state("disconnected", "Disconnected")

func is_online() -> bool:
	return not is_server and not is_offline_sandbox and conn_state == "connected" and multiplayer.multiplayer_peer != null

func leave_room() -> void:
	_last_room_code = ""
	current_room = {}
	if is_online():
		req_leave_room.rpc_id(1)

func get_my_peer_id() -> int:
	if is_offline_sandbox or multiplayer.multiplayer_peer == null:
		return 1
	return multiplayer.get_unique_id()

func _set_state(s: String, detail: String) -> void:
	conn_state = s
	connection_state_changed.emit(s, detail)

func _on_connected_to_server() -> void:
	if is_server:
		return
	_auto_reconnect_timer = 0.0
	_set_state("connected", "Connected!")
	if _last_room_code != "":
		# Always prefer session-token reconnection when returning to an active room
		_has_pending = false
		req_reconnect.rpc_id(1, session_token, build_profile())
	elif _has_pending:
		_has_pending = false
		_pending_after_connect.call()

func _on_connection_failed() -> void:
	if is_server:
		return
	if _wants_connected and _last_room_code != "":
		_set_state("connecting", "Server waking up... retrying automatically")
		_auto_reconnect_timer = 2.5
		return
	_set_state("disconnected", "Could not reach server. Retry in a moment.")
	room_error.emit("Server unreachable. If Render Free Tier is waking up, wait ~30s and retry.")

func _on_server_disconnected() -> void:
	if is_server:
		return
	_set_state("disconnected", "Lost connection to server.")
	if _wants_connected and _last_room_code != "":
		_auto_reconnect_timer = 2.0

func _on_peer_connected(id: int) -> void:
	if is_server:
		srv_peer_connected.emit(id)

func _on_peer_disconnected(id: int) -> void:
	if is_server:
		srv_peer_disconnected.emit(id)

func _process(dt: float) -> void:
	if is_server:
		return
	if is_online():
		_ping_timer -= dt
		if _ping_timer <= 0.0:
			_ping_timer = 2.0
			req_ping.rpc_id(1, Time.get_ticks_msec())
	elif _auto_reconnect_timer > 0.0 and _wants_connected:
		_auto_reconnect_timer -= dt
		if _auto_reconnect_timer <= 0.0:
			_open_websocket()

func _notification(what: int) -> void:
	if is_server:
		return
	if what == NOTIFICATION_APPLICATION_RESUMED:
		if _wants_connected and _last_room_code != "" and not is_online():
			_set_state("connecting", "Reconnecting after resume...")
			_open_websocket()

# ---------------------------------------------------------------------------
# Client -> Server RPCs
# ---------------------------------------------------------------------------
@rpc("any_peer", "reliable")
func req_create_room(profile: Dictionary, is_public: bool, map_id: String, mode_id: String, bomb_rain: bool = false) -> void:
	if is_server:
		srv_req_create_room.emit(multiplayer.get_remote_sender_id(), profile, is_public, map_id, mode_id, bomb_rain)

@rpc("any_peer", "reliable")
func req_join_room(code: String, profile: Dictionary) -> void:
	if is_server:
		srv_req_join_room.emit(multiplayer.get_remote_sender_id(), code.to_upper().strip_edges(), profile)

@rpc("any_peer", "reliable")
func req_quick_match(profile: Dictionary) -> void:
	if is_server:
		srv_req_quick_match.emit(multiplayer.get_remote_sender_id(), profile)

@rpc("any_peer", "reliable")
func req_reconnect(token: String, profile: Dictionary) -> void:
	if is_server:
		srv_req_reconnect.emit(multiplayer.get_remote_sender_id(), token, profile)

@rpc("any_peer", "reliable")
func req_leave_room() -> void:
	if is_server:
		srv_req_leave_room.emit(multiplayer.get_remote_sender_id())

@rpc("any_peer", "reliable")
func req_toggle_ready() -> void:
	if is_server:
		srv_req_toggle_ready.emit(multiplayer.get_remote_sender_id())

@rpc("any_peer", "reliable")
func req_update_room_settings(map_id: String, mode_id: String, bomb_rain: bool = false) -> void:
	if is_server:
		srv_req_update_settings.emit(multiplayer.get_remote_sender_id(), map_id, mode_id, bomb_rain)

@rpc("any_peer", "reliable")
func req_start_match() -> void:
	if is_server:
		srv_req_start_match.emit(multiplayer.get_remote_sender_id())

@rpc("any_peer", "reliable")
func req_rematch() -> void:
	if is_server:
		srv_req_rematch.emit(multiplayer.get_remote_sender_id())

@rpc("any_peer", "reliable")
func req_throw(throw_seq: int) -> void:
	if is_server:
		srv_req_throw.emit(multiplayer.get_remote_sender_id(), throw_seq)

@rpc("any_peer", "unreliable_ordered")
func req_ping(client_msec: int) -> void:
	if is_server:
		on_pong.rpc_id(multiplayer.get_remote_sender_id(), client_msec)

@rpc("any_peer", "unreliable_ordered")
func send_input(move_vec: Vector2, jump_held: bool, jump_pressed: bool, slide_pressed: bool, attack_pressed: bool, throw_pressed: bool, ability_pressed: bool) -> void:
	if is_server:
		srv_input_received.emit(multiplayer.get_remote_sender_id(), {
			"move": move_vec,
			"jump_held": jump_held,
			"jump_pressed": jump_pressed,
			"slide_pressed": slide_pressed,
			"attack_pressed": attack_pressed,
			"throw_pressed": throw_pressed,
			"ability_pressed": ability_pressed,
		})

# ---------------------------------------------------------------------------
# Server -> Client RPCs
# ---------------------------------------------------------------------------
@rpc("authority", "unreliable_ordered")
func on_pong(client_msec: int) -> void:
	rtt_ms = maxi(1, Time.get_ticks_msec() - client_msec)
	ping_updated.emit(rtt_ms)

@rpc("authority", "reliable")
func on_room_error(msg: String) -> void:
	room_error.emit(msg)

@rpc("authority", "reliable")
func on_room_state(state: Dictionary) -> void:
	current_room = state
	_last_room_code = str(state.get("code", ""))
	room_state_updated.emit(state)

@rpc("authority", "reliable")
func on_match_start(payload: Dictionary) -> void:
	last_match_payload = payload
	match_started.emit(payload)

@rpc("authority", "unreliable_ordered")
func on_snapshot(snap: Dictionary) -> void:
	snapshot_received.emit(snap)

@rpc("authority", "reliable")
func on_match_event(ev: Dictionary) -> void:
	match_event_received.emit(ev)

@rpc("authority", "reliable")
func on_match_end(results: Dictionary) -> void:
	last_results = results
	match_ended.emit(results)
