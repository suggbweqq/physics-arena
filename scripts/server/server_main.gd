extends Node
## PHYSICS ARENA — Dedicated Headless Authoritative Multiplayer Server
## Supports unlimited concurrent 2-10 player rooms, public quick-match, private room codes,
## session-token reconnection, rate-limiting, anti-cheat bounds, and 30Hz physics simulation.

const CODE_CHARS := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

var port: int = GameConfig.DEFAULT_PORT
var status_file: String = ""
var rooms: Dictionary = {}          # code -> RoomState
var peer_to_room: Dictionary = {}   # peer_id -> code
var token_to_room: Dictionary = {}  # session_token -> { code, peer_id, expire }
var rpc_counts: Dictionary = {}     # peer_id -> { count, window_t }
var _status_timer: float = 0.0
var _total_uptime: float = 0.0
var _next_item_id: int = 1
var _rng := RandomNumberGenerator.new()

class RoomState:
	var code: String = ""
	var is_public: bool = true
	var host_peer: int = 0
	var map_id: String = "sky_islands"
	var auto_map: bool = false
	var mode_id: String = "lps"
	var bomb_rain_enabled: bool = false
	var phase: String = "lobby" # lobby, countdown, playing, results
	var countdown: float = 0.0
	var match_time: float = 0.0
	var time_left: float = 150.0
	var members: Dictionary = {} # peer_id -> { peer_id, slot, name, character_id, color_index, accessory_id, ready, token, connected, dc_timer }
	var players: Dictionary = {} # peer_id -> PlayerPhysics
	var items: Array = []        # Array[ThrowableItem]
	var last_throw_seq: Dictionary = {} # peer_id -> last processed reliable throw_seq (prevents duplicate spawns!)
	var collision: ArenaCollision
	var snap_acc: float = 0.0
	var phys_acc: float = 0.0
	var bomb_rain_timer: float = 1.6
	var king_zone_idx: int = 0
	var king_zone_timer: float = 18.0
	var king_zone_pos: Vector3 = Vector3.ZERO
	var king_score_acc: float = 0.0
	var party_phase_timer: float = 20.0
	var party_event_idx: int = 0
	var team_scores: Array = [0, 0]
	var last_countdown_int: int = 4

func _ready() -> void:
	_rng.randomize()
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--port="):
			port = int(a.substr(7))
		elif a.begins_with("--status-file="):
			status_file = a.substr(14)

	var env_port := OS.get_environment("GODOT_PORT")
	if env_port != "":
		port = int(env_port)

	var err := NetworkManager.start_server(port)
	if err != OK:
		push_error("[SERVER] Failed to start WebSocket server on port %d (err=%d)" % [port, err])
		get_tree().quit(1)
		return

	print("[SERVER] PHYSICS ARENA dedicated server listening on ws://0.0.0.0:%d" % port)
	NetworkManager.srv_peer_connected.connect(_on_peer_connected)
	NetworkManager.srv_peer_disconnected.connect(_on_peer_disconnected)
	NetworkManager.srv_req_create_room.connect(_on_create_room)
	NetworkManager.srv_req_join_room.connect(_on_join_room)
	NetworkManager.srv_req_quick_match.connect(_on_quick_match)
	NetworkManager.srv_req_reconnect.connect(_on_reconnect)
	NetworkManager.srv_req_leave_room.connect(_on_leave_room)
	NetworkManager.srv_req_toggle_ready.connect(_on_toggle_ready)
	NetworkManager.srv_req_update_settings.connect(_on_update_settings)
	NetworkManager.srv_req_start_match.connect(_on_start_match)
	NetworkManager.srv_req_rematch.connect(_on_rematch)
	NetworkManager.srv_req_throw.connect(_on_req_throw)
	NetworkManager.srv_input_received.connect(_on_input)
	_dump_status()

func _check_rate(peer_id: int) -> bool:
	var now := Time.get_ticks_msec() * 0.001
	var entry: Dictionary = rpc_counts.get(peer_id, {"count": 0, "t": now})
	if now - float(entry["t"]) >= 1.0:
		entry = {"count": 1, "t": now}
	else:
		entry["count"] = int(entry["count"]) + 1
	rpc_counts[peer_id] = entry
	return int(entry["count"]) <= GameConfig.MAX_RPC_PER_SEC + 15

func _sanitize_profile(p: Dictionary) -> Dictionary:
	var nm := str(p.get("name", "Player")).strip_edges().substr(0, 16)
	if nm == "":
		nm = "Player"
	var cid := str(p.get("character_id", "nova_titan"))
	var ch := CharacterDB.get_character(cid)
	return {
		"name": nm,
		"character_id": ch["id"],
		"color_index": clampi(int(p.get("color_index", 0)), 0, CharacterDB.COLOR_VARIANTS.size() - 1),
		"accessory_id": str(p.get("accessory_id", "default")).substr(0, 16),
		"token": str(p.get("token", "")).substr(0, 48),
	}

func _gen_code() -> String:
	for _try in range(20):
		var c := ""
		for _i in range(6):
			c += CODE_CHARS[_rng.randi() % CODE_CHARS.length()]
		if not rooms.has(c):
			return c
	return "ARENA1"

func _on_peer_connected(peer_id: int) -> void:
	print("[SERVER] Peer connected: %d" % peer_id)

func _on_peer_disconnected(peer_id: int) -> void:
	print("[SERVER] Peer disconnected: %d" % peer_id)
	rpc_counts.erase(peer_id)
	if not peer_to_room.has(peer_id):
		return
	var code: String = peer_to_room[peer_id]
	peer_to_room.erase(peer_id)
	if not rooms.has(code):
		return
	var r: RoomState = rooms[code]
	if not r.members.has(peer_id):
		return
	var m: Dictionary = r.members[peer_id]
	if r.phase == "playing" and str(m["token"]) != "":
		# Keep slot reserved during reconnect grace window
		m["connected"] = false
		m["dc_timer"] = GameConfig.RECONNECT_GRACE_SEC
		token_to_room[str(m["token"])] = {"code": code, "peer_id": peer_id}
		_broadcast_room_state(r)
	else:
		_remove_member_from_room(r, peer_id)

func _on_create_room(peer_id: int, raw_profile: Dictionary, is_public: bool, map_id: String, mode_id: String, bomb_rain: bool = false) -> void:
	if not _check_rate(peer_id): return
	_leave_if_in_room(peer_id)
	var r := RoomState.new()
	r.code = _gen_code()
	r.is_public = is_public
	r.host_peer = peer_id
	r.auto_map = (map_id == "auto")
	r.map_id = MapDB.MAPS[_rng.randi() % MapDB.MAPS.size()]["id"] if r.auto_map else MapDB.get_map(map_id)["id"]
	r.mode_id = ModeDB.get_mode(mode_id)["id"]
	r.bomb_rain_enabled = bomb_rain
	rooms[r.code] = r
	_add_member_to_room(r, peer_id, _sanitize_profile(raw_profile))
	print("[SERVER] Room created %s (public=%s map=%s mode=%s bomb_rain=%s) by %d" % [r.code, str(is_public), r.map_id, r.mode_id, str(r.bomb_rain_enabled), peer_id])
	_broadcast_room_state(r)

func _on_join_room(peer_id: int, code: String, raw_profile: Dictionary) -> void:
	if not _check_rate(peer_id): return
	if not rooms.has(code):
		NetworkManager.on_room_error.rpc_id(peer_id, "Room '%s' not found." % code)
		return
	var r: RoomState = rooms[code]
	if r.members.size() >= GameConfig.MAX_ROOM_PLAYERS:
		NetworkManager.on_room_error.rpc_id(peer_id, "Room '%s' is full (10/10)." % code)
		return
	if r.phase == "playing":
		NetworkManager.on_room_error.rpc_id(peer_id, "Match already in progress in '%s'." % code)
		return
	_leave_if_in_room(peer_id)
	_add_member_to_room(r, peer_id, _sanitize_profile(raw_profile))
	print("[SERVER] Peer %d joined room %s (%d/10)" % [peer_id, r.code, r.members.size()])
	_broadcast_room_state(r)

func _on_quick_match(peer_id: int, raw_profile: Dictionary) -> void:
	if not _check_rate(peer_id): return
	for code in rooms.keys():
		var r: RoomState = rooms[code]
		if r.is_public and r.phase == "lobby" and r.members.size() < GameConfig.MAX_ROOM_PLAYERS:
			_on_join_room(peer_id, code, raw_profile)
			return
	_on_create_room(peer_id, raw_profile, true, "sky_islands", "lps", false)

func _on_reconnect(new_peer_id: int, token: String, raw_profile: Dictionary) -> void:
	if not token_to_room.has(token):
		NetworkManager.on_room_error.rpc_id(new_peer_id, "Session expired. Join again.")
		return
	var info: Dictionary = token_to_room[token]
	var code: String = info["code"]
	var old_peer_id: int = info["peer_id"]
	token_to_room.erase(token)
	if not rooms.has(code):
		NetworkManager.on_room_error.rpc_id(new_peer_id, "Room no longer exists.")
		return
	var r: RoomState = rooms[code]
	if not r.members.has(old_peer_id):
		_on_join_room(new_peer_id, code, raw_profile)
		return
	# Rebind slot, member & live PlayerPhysics state to new peer ID
	var m: Dictionary = r.members[old_peer_id]
	r.members.erase(old_peer_id)
	m["peer_id"] = new_peer_id
	m["connected"] = true
	m["dc_timer"] = 0.0
	r.members[new_peer_id] = m
	peer_to_room[new_peer_id] = code
	if r.host_peer == old_peer_id:
		r.host_peer = new_peer_id
	if r.players.has(old_peer_id):
		var p: PlayerPhysics = r.players[old_peer_id]
		r.players.erase(old_peer_id)
		p.peer_id = new_peer_id
		r.players[new_peer_id] = p
	# Rebind throw_seq & ownership of any live bombs belonging to the reconnected player
	if r.last_throw_seq.has(old_peer_id):
		r.last_throw_seq[new_peer_id] = int(r.last_throw_seq[old_peer_id])
		r.last_throw_seq.erase(old_peer_id)
	for raw_it in r.items:
		var live_it: ThrowableItem = raw_it
		if live_it.owner_id == old_peer_id:
			live_it.owner_id = new_peer_id
	print("[SERVER] Peer %d reconnected to room %s (old=%d)" % [new_peer_id, code, old_peer_id])
	_broadcast_room_state(r)
	if r.phase == "playing":
		NetworkManager.on_match_start.rpc_id(new_peer_id, _build_match_payload(r))

func _on_leave_room(peer_id: int) -> void:
	_leave_if_in_room(peer_id)

func _on_toggle_ready(peer_id: int) -> void:
	if not _check_rate(peer_id) or not peer_to_room.has(peer_id): return
	var r: RoomState = rooms[peer_to_room[peer_id]]
	if r.phase != "lobby" or not r.members.has(peer_id): return
	r.members[peer_id]["ready"] = not bool(r.members[peer_id]["ready"])
	_broadcast_room_state(r)

func _on_update_settings(peer_id: int, map_id: String, mode_id: String, bomb_rain: bool = false) -> void:
	if not _check_rate(peer_id) or not peer_to_room.has(peer_id): return
	var r: RoomState = rooms[peer_to_room[peer_id]]
	if r.host_peer != peer_id or r.phase != "lobby": return
	r.auto_map = (map_id == "auto")
	if r.auto_map:
		r.map_id = MapDB.MAPS[_rng.randi() % MapDB.MAPS.size()]["id"]
	else:
		r.map_id = MapDB.get_map(map_id)["id"]
	r.mode_id = ModeDB.get_mode(mode_id)["id"]
	r.bomb_rain_enabled = bomb_rain
	_broadcast_room_state(r)

func _on_start_match(peer_id: int) -> void:
	if not _check_rate(peer_id) or not peer_to_room.has(peer_id): return
	var r: RoomState = rooms[peer_to_room[peer_id]]
	if r.host_peer != peer_id or r.phase != "lobby": return
	if r.members.size() < GameConfig.MIN_ROOM_PLAYERS:
		NetworkManager.on_room_error.rpc_id(peer_id, "Need at least 2 players to start online match.")
		return
	r.phase = "countdown"
	r.countdown = 3.0
	r.last_countdown_int = 4
	_broadcast_room_state(r)

func _on_rematch(peer_id: int) -> void:
	if not _check_rate(peer_id) or not peer_to_room.has(peer_id): return
	var r: RoomState = rooms[peer_to_room[peer_id]]
	if r.host_peer != peer_id: return
	r.phase = "lobby"
	r.items.clear()
	r.players.clear()
	r.last_throw_seq.clear()
	for pid in r.members.keys():
		r.members[pid]["ready"] = false
	_broadcast_room_state(r)

func _on_input(peer_id: int, inp: Dictionary) -> void:
	if not _check_rate(peer_id) or not peer_to_room.has(peer_id): return
	var r: RoomState = rooms[peer_to_room[peer_id]]
	if r.phase != "playing" or not r.players.has(peer_id): return
	var p: PlayerPhysics = r.players[peer_id]
	var mv: Vector2 = inp["move"]
	if not is_finite(mv.x) or not is_finite(mv.y):
		mv = Vector2.ZERO
	p.in_move = mv.limit_length(1.0)
	p.in_jump_held = bool(inp["jump_held"])
	if bool(inp["jump_pressed"]): p.in_jump_pressed = true
	if bool(inp["slide_pressed"]): p.in_slide_pressed = true
	if bool(inp["attack_pressed"]): p.in_attack_pressed = true
	# Thrown bombs use the single reliable, deduplicated req_throw(throw_seq) RPC — ignore throw_pressed here!
	if bool(inp["ability_pressed"]): p.in_ability_pressed = true

func _on_req_throw(peer_id: int, throw_seq: int) -> void:
	if not _check_rate(peer_id) or not peer_to_room.has(peer_id): return
	var r: RoomState = rooms[peer_to_room[peer_id]]
	if r.phase != "playing" or not r.players.has(peer_id): return
	var p: PlayerPhysics = r.players[peer_id]
	if not p.alive or p.ragdoll_timer > 0.0: return
	# Strict sequence deduplication: never allow the same throw_seq to spawn twice!
	var prev_seq: int = int(r.last_throw_seq.get(peer_id, 0))
	if throw_seq <= prev_seq:
		return
	r.last_throw_seq[peer_id] = throw_seq
	# Legitimate server-authoritative cooldown check
	if p.throw_cd > 0.0:
		return
	p.throw_cd = GameConfig.THROW_COOLDOWN
	p.throw_anim_timer = 0.26
	_spawn_throwable(r, p, _pick_throwable_kind(r.mode_id))

func _add_member_to_room(r: RoomState, peer_id: int, prof: Dictionary) -> void:
	var used_slots := {}
	for m in r.members.values():
		used_slots[int(m["slot"])] = true
	var slot := 0
	for s in range(GameConfig.MAX_ROOM_PLAYERS):
		if not used_slots.has(s):
			slot = s
			break
	r.members[peer_id] = {
		"peer_id": peer_id,
		"slot": slot,
		"name": prof["name"],
		"character_id": prof["character_id"],
		"color_index": prof["color_index"],
		"accessory_id": prof["accessory_id"],
		"ready": false,
		"token": prof["token"],
		"connected": true,
		"dc_timer": 0.0,
	}
	peer_to_room[peer_id] = r.code

func _leave_if_in_room(peer_id: int) -> void:
	if not peer_to_room.has(peer_id):
		return
	var code: String = peer_to_room[peer_id]
	peer_to_room.erase(peer_id)
	if rooms.has(code):
		_remove_member_from_room(rooms[code], peer_id)

func _remove_member_from_room(r: RoomState, peer_id: int) -> void:
	r.members.erase(peer_id)
	r.players.erase(peer_id)
	if r.members.is_empty():
		rooms.erase(r.code)
		print("[SERVER] Room %s closed (empty)" % r.code)
		return
	if r.host_peer == peer_id:
		for pid in r.members.keys():
			r.host_peer = pid
			break
	_broadcast_room_state(r)

func _broadcast_room_state(r: RoomState) -> void:
	var mem_list := []
	for m in r.members.values():
		mem_list.append({
			"peer_id": m["peer_id"],
			"slot": m["slot"],
			"name": m["name"],
			"character_id": m["character_id"],
			"color_index": m["color_index"],
			"accessory_id": m["accessory_id"],
			"ready": m["ready"],
			"connected": m["connected"],
		})
	mem_list.sort_custom(func(a, b): return int(a["slot"]) < int(b["slot"]))
	var st := {
		"code": r.code,
		"is_public": r.is_public,
		"host_peer": r.host_peer,
		"map_id": r.map_id,
		"auto_map": r.auto_map,
		"mode_id": r.mode_id,
		"bomb_rain": r.bomb_rain_enabled,
		"phase": r.phase,
		"countdown": r.countdown,
		"members": mem_list,
	}
	for pid in r.members.keys():
		if bool(r.members[pid]["connected"]):
			NetworkManager.on_room_state.rpc_id(pid, st)

func _build_match_payload(r: RoomState) -> Dictionary:
	var plist := []
	for p in r.players.values():
		plist.append({
			"peer_id": p.peer_id,
			"slot": p.slot,
			"name": p.player_name,
			"character_id": p.character_id,
			"color_index": p.color_index,
			"accessory_id": p.accessory_id,
			"pos": p.pos,
			"lives": p.lives,
		})
	return {
		"code": r.code,
		"map_id": r.map_id,
		"auto_map": r.auto_map,
		"mode_id": r.mode_id,
		"time_left": r.time_left,
		"players": plist,
		"king_pos": r.king_zone_pos,
	}

func _begin_match(r: RoomState) -> void:
	r.phase = "playing"
	if r.auto_map:
		# Pick a fresh random map every match/rematch without repeating the previous one!
		var prev_id := r.map_id
		for _try in range(6):
			var cand: String = MapDB.MAPS[_rng.randi() % MapDB.MAPS.size()]["id"]
			if cand != prev_id:
				r.map_id = cand
				break
	r.collision = ArenaCollision.new()
	r.collision.setup(r.map_id)
	var mode := ModeDB.get_mode(r.mode_id)
	r.match_time = 0.0
	r.time_left = float(mode["duration"])
	r.items.clear()
	r.players.clear()
	r.last_throw_seq.clear()
	r.bomb_rain_timer = 1.4
	r.king_zone_idx = 0
	r.king_zone_timer = 18.0
	r.party_phase_timer = 20.0
	r.party_event_idx = 0
	r.team_scores = [0, 0]
	var kpts: Array = r.collision.map_data.get("king_points", [Vector3.ZERO])
	r.king_zone_pos = kpts[0]
	if bool(mode.get("soccer_ball", false)):
		var ball := ThrowableItem.new()
		ball.setup(_next_item_id, "ball", 0, Vector3(0, 3.0, 0), Vector3.ZERO)
		_next_item_id += 1
		r.items.append(ball)

	for pid in r.members.keys():
		var m: Dictionary = r.members[pid]
		var p := PlayerPhysics.new()
		p.configure(pid, int(m["slot"]), str(m["name"]), str(m["character_id"]), int(m["color_index"]), str(m["accessory_id"]), r.collision.get_spawn(int(m["slot"])), int(mode["lives"]))
		r.players[pid] = p

	var payload := _build_match_payload(r)
	for pid in r.members.keys():
		if bool(r.members[pid]["connected"]):
			NetworkManager.on_match_start.rpc_id(pid, payload)
	_broadcast_event(r, {"t": "start"})
	print("[SERVER] Match started in room %s (%s / %s / %d players)" % [r.code, r.map_id, r.mode_id, r.players.size()])

func _physics_process(dt: float) -> void:
	_total_uptime += dt
	_status_timer += dt
	if _status_timer >= 3.0:
		_status_timer = 0.0
		_dump_status()

	var fixed_dt := 1.0 / GameConfig.SERVER_TICK_RATE
	for code in rooms.keys().duplicate():
		if not rooms.has(code): continue
		var r: RoomState = rooms[code]

		# Reconnect grace timers
		for pid in r.members.keys().duplicate():
			var m: Dictionary = r.members[pid]
			if not bool(m["connected"]):
				m["dc_timer"] = float(m["dc_timer"]) - dt
				if float(m["dc_timer"]) <= 0.0:
					token_to_room.erase(str(m["token"]))
					_remove_member_from_room(r, pid)
		if not rooms.has(code): continue

		if r.phase == "countdown":
			r.countdown -= dt
			var ci := ceili(r.countdown)
			if ci < r.last_countdown_int and ci > 0:
				r.last_countdown_int = ci
				_broadcast_event(r, {"t": "countdown", "v": ci})
			if r.countdown <= 0.0:
				_begin_match(r)
		elif r.phase == "playing":
			r.phys_acc += dt
			while r.phys_acc >= fixed_dt:
				r.phys_acc -= fixed_dt
				_step_room_match(r, fixed_dt)
				if r.phase != "playing":
					break
			if r.phase == "playing":
				r.snap_acc += dt
				if r.snap_acc >= 1.0 / GameConfig.SNAPSHOT_RATE:
					r.snap_acc = 0.0
					_broadcast_snapshot(r)

func _step_room_match(r: RoomState, dt: float) -> void:
	r.match_time += dt
	r.time_left = maxf(0.0, r.time_left - dt)
	var mode := ModeDB.get_mode(r.mode_id)
	var p_list: Array = r.players.values()

	# 1. Step all players
	for raw_p in p_list:
		var p: PlayerPhysics = raw_p
		var ev: Dictionary = p.step(r.collision, r.match_time, dt)
		if ev["jumped"]:
			_broadcast_event(r, {"t": "sfx", "k": "jump", "id": p.peer_id})
		if ev["slid"]:
			_broadcast_event(r, {"t": "sfx", "k": "slide", "id": p.peer_id})
		if ev["hit_pad"]:
			_broadcast_event(r, {"t": "sfx", "k": "bounce", "id": p.peer_id, "p": p.pos})
		if ev["hit_bumper"]:
			_broadcast_event(r, {"t": "hit", "p": p.pos, "id": p.peer_id})
		if ev["attacked"]:
			_resolve_punch(r, p)
		var ab: String = ev["ability"]
		if ab != "":
			_trigger_ability(r, p, ab)
		if ev["ko"]:
			_handle_ko(r, p, bool(mode["respawn"]))
		elif not p.alive and bool(mode["respawn"]) and p.respawn_timer <= 0.0:
			p.respawn_at(r.collision.get_spawn(p.slot))
			_broadcast_event(r, {"t": "respawn", "id": p.peer_id, "p": p.pos})

	# 2. Player-to-player bouncy collisions
	for i in range(p_list.size()):
		for j in range(i + 1, p_list.size()):
			var a: PlayerPhysics = p_list[i]
			var b: PlayerPhysics = p_list[j]
			if not a.alive or not b.alive: continue
			if absf(a.pos.y - b.pos.y) > GameConfig.PLAYER_HEIGHT * 0.9: continue
			var diff := Vector3(b.pos.x - a.pos.x, 0.0, b.pos.z - a.pos.z)
			var dist := diff.length()
			var min_d := GameConfig.PLAYER_RADIUS * 2.0
			if dist < min_d and dist > 0.001:
				var n := diff / dist
				var push := (min_d - dist) * 0.5
				a.pos -= n * push
				b.pos += n * push
				var rel := (a.vel - b.vel).dot(n)
				if rel > 0.0:
					var imp := rel * 0.65
					a.vel -= n * imp
					b.vel += n * imp

	# 3. Mode-specific logic (Sky bomb rain is strictly opt-in via r.bomb_rain_enabled!)
	if bool(mode.get("party_events", false)):
		r.party_phase_timer -= dt
		if r.party_phase_timer <= 0.0:
			r.party_phase_timer = 20.0
			r.party_event_idx = (r.party_event_idx + 1) % 3
			var labels := ["SPEED SURGE!" if not r.bomb_rain_enabled else "BOMB RAIN!", "CROWN RUSH!", "TURBO CHAOS!"]
			_broadcast_event(r, {"t": "toast", "msg": labels[r.party_event_idx]})

	if r.bomb_rain_enabled:
		r.bomb_rain_timer -= dt
		var min_gap := 0.95
		var max_gap := 1.85
		if bool(mode.get("survival_wave", false)):
			var wave := minf(0.6, r.match_time * 0.008)
			min_gap = maxf(0.35, 1.0 - wave)
			max_gap = maxf(0.75, 1.8 - wave)
		if r.bomb_rain_timer <= 0.0 and r.items.size() < GameConfig.MAX_THROWABLES_PER_ROOM:
			r.bomb_rain_timer = _rng.randf_range(min_gap, max_gap)
			var it := ThrowableItem.new()
			var kinds := ["bomb", "bounce", "sticky", "freeze"]
			it.setup(_next_item_id, kinds[_rng.randi() % kinds.size()], 0, Vector3(_rng.randf_range(-9.5, 9.5), 11.5, _rng.randf_range(-9.5, 9.5)), Vector3(_rng.randf_range(-1.2, 1.2), -2, _rng.randf_range(-1.2, 1.2)))
			_next_item_id += 1
			r.items.append(it)

	if bool(mode["king_zone"]):
		r.king_zone_timer -= dt
		if r.king_zone_timer <= 0.0:
			r.king_zone_timer = 10.0 if bool(mode.get("race_checkpoints", false)) else 18.0
			var kpts: Array = r.collision.map_data.get("king_points", [Vector3.ZERO])
			r.king_zone_idx = (r.king_zone_idx + 1) % kpts.size()
			r.king_zone_pos = kpts[r.king_zone_idx]
			_broadcast_event(r, {"t": "king_move", "p": r.king_zone_pos})
		r.king_score_acc += dt
		if r.king_score_acc >= 0.45:
			r.king_score_acc = 0.0
			for raw_pk in p_list:
				var p: PlayerPhysics = raw_pk
				if p.alive and p.pos.distance_to(r.king_zone_pos) <= 3.15:
					var pts := 6 if bool(mode.get("race_checkpoints", false)) else 3
					p.score += pts
					if int(mode["target_score"]) > 0 and p.score >= int(mode["target_score"]):
						_finish_match(r)
						return

	if bool(mode.get("soccer_ball", false)):
		for raw_it in r.items:
			var b: ThrowableItem = raw_it
			if b.kind != "ball": continue
			for raw_ps in p_list:
				var p: PlayerPhysics = raw_ps
				if not p.alive: continue
				var diff: Vector3 = b.pos - p.pos
				if diff.length() < 1.95:
					var dir := Vector3(diff.x, 0.25, diff.z).normalized()
					b.vel = dir * 13.5 + Vector3(0, 4.2, 0)
					_broadcast_event(r, {"t": "sfx", "k": "bounce", "id": p.peer_id})
			if b.pos.x > 10.5 and absf(b.pos.z) < 4.5:
				r.team_scores[0] = int(r.team_scores[0]) + 1
				for raw_pt in p_list:
					if raw_pt.slot % 2 == 0: raw_pt.score += 1
				_broadcast_event(r, {"t": "toast", "msg": "GOAL! CYAN SCORES!"})
				b.pos = Vector3(0, 3.2, 0); b.vel = Vector3.ZERO
				if int(r.team_scores[0]) >= int(mode["target_score"]):
					_finish_match(r); return
			elif b.pos.x < -10.5 and absf(b.pos.z) < 4.5:
				r.team_scores[1] = int(r.team_scores[1]) + 1
				for raw_pt in p_list:
					if raw_pt.slot % 2 == 1: raw_pt.score += 1
				_broadcast_event(r, {"t": "toast", "msg": "GOAL! CORAL SCORES!"})
				b.pos = Vector3(0, 3.2, 0); b.vel = Vector3.ZERO
				if int(r.team_scores[1]) >= int(mode["target_score"]):
					_finish_match(r); return

	# 4. Step throwables & gadgets
	var i := r.items.size() - 1
	while i >= 0:
		var item: ThrowableItem = r.items[i]
		if item.kind == "bumper":
			for raw_p2 in p_list:
				var p: PlayerPhysics = raw_p2
				if p.alive and p.peer_id != item.owner_id and p.pos.distance_to(item.pos) < 1.35:
					var dir: Vector3 = (p.pos - item.pos)
					dir.y = 0.0
					dir = dir.normalized() if dir.length() > 0.01 else Vector3(1, 0, 0)
					p.apply_knockback(dir * 16.5 + Vector3(0, 7.5, 0), item.owner_id, true)
					_broadcast_event(r, {"t": "hit", "p": p.pos, "id": p.peer_id})
		if item.step(r.collision, r.match_time, dt):
			_detonate_item(r, item)
			r.items.remove_at(i)
		i -= 1

	# 5. Win condition check
	if r.mode_id == "lps" or r.mode_id == "survival":
		var alive_count := 0
		for p in p_list:
			if p.alive:
				alive_count += 1
		if alive_count <= 1 and p_list.size() >= 2:
			_finish_match(r)
			return
	if r.time_left <= 0.0:
		_finish_match(r)

func _resolve_punch(r: RoomState, attacker: PlayerPhysics) -> void:
	var mode := ModeDB.get_mode(r.mode_id)
	var teams_on := bool(mode.get("teams", false))
	var fwd := Vector3(sin(attacker.yaw), 0.0, cos(attacker.yaw))
	var hit_any := false
	for raw_other in r.players.values():
		var other: PlayerPhysics = raw_other
		if other.peer_id == attacker.peer_id or not other.alive: continue
		if teams_on and (other.slot % 2) == (attacker.slot % 2): continue
		var diff: Vector3 = other.pos - attacker.pos
		if diff.length() <= GameConfig.PUNCH_RANGE and diff.normalized().dot(fwd) > 0.12:
			var imp := fwd * GameConfig.PUNCH_IMPULSE + Vector3(0, 6.2, 0)
			if other.apply_knockback(imp, attacker.peer_id, false):
				attacker.score += 5
			hit_any = true
			_broadcast_event(r, {"t": "hit", "p": other.pos + Vector3(0, 0.8, 0), "id": other.peer_id})
	if not hit_any:
		_broadcast_event(r, {"t": "sfx", "k": "attack", "id": attacker.peer_id})

func _pick_throwable_kind(mode_id: String) -> String:
	if mode_id == "bomb_chaos":
		var ks := ["bomb", "bounce", "sticky", "freeze"]
		return ks[_rng.randi() % ks.size()]
	return "bomb"

func _spawn_throwable(r: RoomState, p: PlayerPhysics, kind: String) -> void:
	if r.items.size() >= GameConfig.MAX_THROWABLES_PER_ROOM:
		return
	var fwd := Vector3(sin(p.yaw), 0.0, cos(p.yaw))
	var it := ThrowableItem.new()
	it.setup(_next_item_id, kind, p.peer_id, p.pos + fwd * 0.78 + Vector3(0, 1.05, 0), fwd * GameConfig.THROW_SPEED + Vector3(0, GameConfig.THROW_UP_SPEED, 0) + Vector3(p.vel.x, 0.0, p.vel.z) * 0.14)
	_next_item_id += 1
	r.items.append(it)
	# Trigger immediate next-tick snapshot so all clients receive thrown bombs with minimal delay!
	r.snap_acc = 1.0
	_broadcast_event(r, {"t": "sfx", "k": "throw", "id": p.peer_id})

func _trigger_ability(r: RoomState, p: PlayerPhysics, ab: String) -> void:
	_broadcast_event(r, {"t": "ability", "k": ab, "id": p.peer_id, "p": p.pos})
	if ab == "engineer":
		var it := ThrowableItem.new()
		var fwd := Vector3(sin(p.yaw), 0.0, cos(p.yaw))
		it.setup(_next_item_id, "bumper", p.peer_id, p.pos + fwd * 1.3 + Vector3(0, 0.6, 0), Vector3.ZERO)
		_next_item_id += 1
		r.items.append(it)
	elif ab == "frost":
		for o in r.players.values():
			if o.peer_id != p.peer_id and o.alive and o.pos.distance_to(p.pos) <= 5.8:
				o.slow_timer = 3.2
	elif ab == "ninja":
		var fwd := Vector3(sin(p.yaw), 0.0, cos(p.yaw))
		for o in r.players.values():
			if o.peer_id != p.peer_id and o.alive and o.pos.distance_to(p.pos) <= 2.6:
				o.apply_knockback(fwd * 15.0 + Vector3(0, 5.5, 0), p.peer_id, false)

func _detonate_item(r: RoomState, item: ThrowableItem) -> void:
	if item.kind == "bumper":
		return
	var is_freeze := item.kind == "freeze"
	_broadcast_event(r, {"t": "freeze" if is_freeze else "explosion", "p": item.pos, "k": item.kind})
	for raw_p in r.players.values():
		var p: PlayerPhysics = raw_p
		if not p.alive: continue
		var diff: Vector3 = p.pos - item.pos
		var d: float = diff.length()
		if d <= item.blast_radius:
			var falloff: float = 1.0 - (d / item.blast_radius) * 0.65
			var dir: Vector3 = diff.normalized() if d > 0.05 else Vector3(0, 1, 0)
			if is_freeze:
				p.slow_timer = 3.4
				p.apply_knockback(dir * item.blast_impulse * falloff + Vector3(0, 3.8, 0), item.owner_id, false)
			else:
				p.apply_knockback(dir * item.blast_impulse * falloff + Vector3(0, 9.2 * falloff, 0), item.owner_id, true)

func _handle_ko(r: RoomState, victim: PlayerPhysics, respawn: bool) -> void:
	if victim.last_attacker_id != 0 and r.players.has(victim.last_attacker_id):
		var atk: PlayerPhysics = r.players[victim.last_attacker_id]
		atk.kos += 1
		atk.score += 25
	if respawn:
		victim.respawn_timer = 2.0
		victim.lives = 99
	_broadcast_event(r, {"t": "ko", "id": victim.peer_id, "by": victim.last_attacker_id, "p": victim.pos})

func _finish_match(r: RoomState) -> void:
	r.phase = "results"
	var standings := []
	for p in r.players.values():
		standings.append({
			"peer_id": p.peer_id,
			"slot": p.slot,
			"name": p.player_name,
			"character_id": p.character_id,
			"color_index": p.color_index,
			"accessory_id": p.accessory_id,
			"score": p.score,
			"kos": p.kos,
			"alive": p.alive,
		})
	standings.sort_custom(func(a, b):
		if r.mode_id == "lps" and bool(a["alive"]) != bool(b["alive"]):
			return bool(a["alive"])
		if int(a["score"]) != int(b["score"]):
			return int(a["score"]) > int(b["score"])
		return int(a["kos"]) > int(b["kos"])
	)
	var res := {
		"map_id": r.map_id,
		"auto_map": r.auto_map,
		"mode_id": r.mode_id,
		"standings": standings,
	}
	for pid in r.members.keys():
		if bool(r.members[pid]["connected"]):
			NetworkManager.on_match_end.rpc_id(pid, res)
	print("[SERVER] Match ended in room %s — winner: %s" % [r.code, str(standings[0]["name"]) if not standings.is_empty() else "none"])

func _broadcast_snapshot(r: RoomState) -> void:
	var ps := []
	for p in r.players.values():
		ps.append(p.to_snapshot())
	var its := []
	for it in r.items:
		its.append(it.to_snapshot())
	var snap := {
		"mt": r.match_time,
		"tl": r.time_left,
		"kp": r.king_zone_pos,
		"pl": ps,
		"it": its,
	}
	for pid in r.members.keys():
		if bool(r.members[pid]["connected"]):
			NetworkManager.on_snapshot.rpc_id(pid, snap)

func _broadcast_event(r: RoomState, ev: Dictionary) -> void:
	for pid in r.members.keys():
		if bool(r.members[pid]["connected"]):
			NetworkManager.on_match_event.rpc_id(pid, ev)

func _dump_status() -> void:
	if status_file == "": return
	var f := FileAccess.open(status_file, FileAccess.WRITE)
	if not f: return
	var total_players := peer_to_room.size()
	var payload := {
		"status": "ok",
		"service": "physics-arena-server",
		"version": GameConfig.GAME_VERSION,
		"uptime_sec": int(_total_uptime),
		"rooms": rooms.size(),
		"players": total_players,
		"max_players_per_room": GameConfig.MAX_ROOM_PLAYERS,
	}
	f.store_string(JSON.stringify(payload))
	f.close()
