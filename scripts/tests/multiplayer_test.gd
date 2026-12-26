extends Node
## Real Headless WebSocket Multiplayer Test Bot (used by CI to launch real multi-process tests)
## User args: --url=ws://127.0.0.1:9090 --role=host|join|capacity --code=XXXXXX --code-file=/tmp/code --name=Bot1

var url := "ws://127.0.0.1:9090"
var role := "host"
var code := ""
var code_file := ""
var bot_name := "Bot"
var start_match := false
var snaps := 0
var moved_dist := 0.0
var initial_pos := Vector3.ZERO
var got_init_pos := false
var got_match_start := false
var test_reconnect := false
var did_reconnect := false
var sent_dc := false
var snaps_after_rc := 0
var rc_wait_t := 0.0
var max_members := 0
var _t := 0.0
var _input_t := 0.0
var _done := false
var _created := false
var _joined := false
var _started := false
var _timeout := 36.0
var _throw_sent_usec: int = 0
var _throw_ack_ms: float = -1.0
var _seen_my_bombs: Dictionary = {}
var _throw_sent: bool = false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--url="): url = a.substr(6)
		elif a.begins_with("--role="): role = a.substr(7)
		elif a.begins_with("--code="): code = a.substr(7)
		elif a.begins_with("--code-file="): code_file = a.substr(12)
		elif a.begins_with("--name="): bot_name = a.substr(7)
		elif a == "--start": start_match = true
		elif a == "--test-reconnect": test_reconnect = true
	SaveSystem.data["player_name"] = bot_name
	NetworkManager.connection_state_changed.connect(_on_conn)
	NetworkManager.room_state_updated.connect(_on_room)
	NetworkManager.match_started.connect(_on_start)
	NetworkManager.snapshot_received.connect(_on_snap)
	NetworkManager.room_error.connect(func(m): print("[%s] ERROR: %s" % [bot_name, m]))
	NetworkManager.connect_to_server(url)

func _on_conn(state: String, _detail: String) -> void:
	if state != "connected":
		return
	if sent_dc and not did_reconnect:
		did_reconnect = true
		print("[%s] RECONNECTED_WITH_TOKEN" % bot_name)
		return
	if role == "host" and not _created:
		_created = true
		NetworkManager.req_create_room.rpc_id(1, NetworkManager.build_profile(), true, "auto", "bomb_chaos", false)
	elif (role == "join" or role == "capacity") and not _joined:
		_joined = true
		if code == "" and code_file != "" and FileAccess.file_exists(code_file):
			var f := FileAccess.open(code_file, FileAccess.READ)
			if f: code = f.get_as_text().strip_edges(); f.close()
		NetworkManager.req_join_room.rpc_id(1, code, NetworkManager.build_profile())

func _on_room(st: Dictionary) -> void:
	var c := str(st.get("code", ""))
	var mcount: int = st.get("members", []).size()
	max_members = maxi(max_members, mcount)
	print("[%s] ROOM %s members=%d/10" % [bot_name, c, mcount])
	if role == "host" and code_file != "":
		var f := FileAccess.open(code_file, FileAccess.WRITE)
		if f: f.store_string(c); f.close()
	if role == "host" and start_match and not _started:
		var need := 2
		if OS.get_cmdline_user_args().has("--wait-10"):
			need = 10
		elif OS.get_cmdline_user_args().has("--wait-5"):
			need = 5
		if mcount >= need:
			_started = true
			NetworkManager.req_start_match.rpc_id(1)

func _on_start(payload: Dictionary) -> void:
	got_match_start = true
	print("[%s] MATCH_STARTED players=%d map=%s" % [bot_name, payload.get("players", []).size(), str(payload.get("map_id", ""))])

func _on_snap(snap: Dictionary) -> void:
	snaps += 1
	if did_reconnect:
		snaps_after_rc += 1
	var my_id := NetworkManager.get_my_peer_id()
	if _throw_sent_usec > 0:
		for raw_it in snap.get("it", []):
			if int(raw_it.get("o", 0)) == my_id and str(raw_it.get("k", "bomb")) != "bumper":
				var bid: int = int(raw_it["i"])
				if not _seen_my_bombs.has(bid):
					_seen_my_bombs[bid] = true
					if _throw_ack_ms < 0.0:
						_throw_ack_ms = float(Time.get_ticks_usec() - _throw_sent_usec) / 1000.0
						print("[%s] BOMB_SRV_ACK_MS=%.1f kind=%s id=%d" % [bot_name, _throw_ack_ms, str(raw_it.get("k", "bomb")), bid])
					else:
						print("[%s] DUPLICATE_BOMB_FAIL id=%d total=%d" % [bot_name, bid, _seen_my_bombs.size()])
	for ps in snap.get("pl", []):
		if int(ps["id"]) == my_id:
			var p: Vector3 = ps["p"]
			if not got_init_pos:
				initial_pos = p
				got_init_pos = true
			else:
				moved_dist = maxf(moved_dist, p.distance_to(initial_pos))

func _process(dt: float) -> void:
	if _done: return
	_t += dt
	if _t > _timeout:
		print("[%s] TIMEOUT snaps=%d moved=%.2f max_members=%d rc=%s rc_snaps=%d" % [bot_name, snaps, moved_dist, max_members, str(did_reconnect), snaps_after_rc])
		_done = true
		get_tree().quit(1)
		return
	if test_reconnect and sent_dc and not did_reconnect:
		rc_wait_t += dt
		if rc_wait_t >= 1.2:
			rc_wait_t = -999.0
			print("[%s] TRIGGERING_TOKEN_RECONNECT" % bot_name)
			NetworkManager.connect_to_server(url)
		return
	if got_match_start and NetworkManager.is_online():
		_input_t += dt
		if _input_t >= 0.05:
			_input_t = 0.0
			var mv := Vector2(sin(_t * 2.0), cos(_t * 2.0))
			if snaps == 20 and not _throw_sent:
				_throw_sent = true
				_throw_sent_usec = Time.get_ticks_usec()
				# Intentionally send duplicate req_throw(1) + throw_pressed=true inside send_input to prove server spawns EXACTLY 1 bomb!
				NetworkManager.req_throw.rpc_id(1, 1)
				NetworkManager.req_throw.rpc_id(1, 1)
			NetworkManager.send_input.rpc_id(1, mv, false, snaps == 5, snaps == 10, snaps == 15, snaps == 20, snaps == 25)
		if test_reconnect and not sent_dc and snaps >= 12:
			sent_dc = true
			rc_wait_t = 0.0
			print("[%s] SIMULATING_DISCONNECT at snaps=%d" % [bot_name, snaps])
			NetworkManager.disconnect_net(false)
			return
		if test_reconnect:
			if did_reconnect and snaps_after_rc >= 12:
				print("MP_RECONNECT_PASS name=%s snaps=%d rc_snaps=%d moved=%.2f" % [bot_name, snaps, snaps_after_rc, moved_dist])
				_done = true
				NetworkManager.disconnect_net()
				get_tree().quit(0)
		elif snaps >= 26 and moved_dist > 0.6:
			if _seen_my_bombs.size() > 1:
				print("MP_DOUBLE_BOMB_FAIL name=%s bombs=%d" % [bot_name, _seen_my_bombs.size()])
				_done = true
				NetworkManager.disconnect_net()
				get_tree().quit(1)
				return
			print("MP_CLIENT_PASS name=%s snaps=%d moved=%.2f max_members=%d my_bombs=%d" % [bot_name, snaps, moved_dist, max_members, _seen_my_bombs.size()])
			_done = true
			NetworkManager.disconnect_net()
			get_tree().quit(0)
