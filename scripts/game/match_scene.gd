extends Node3D
## PHYSICS ARENA — Main 3D Match Scene
## Runs either:
##   1. Real Online Authoritative Multiplayer (receiving 20Hz snapshots + reliable events from dedicated server)
##   2. Clearly labeled Offline Physics Practice Sandbox (solo physics playground)

var _world_env: WorldEnvironment
var _sun: DirectionalLight3D
var _camera: PartyCamera
var _map_builder: MapBuilder
var _vfx: VfxPool
var _hud: MatchHud
var _touch: TouchControls

var _collision: ArenaCollision
var _map_id: String = "sky_islands"
var _mode_id: String = "bomb_chaos"
var _players: Dictionary = {}      # peer_id -> PlayerPhysics
var _models: Dictionary = {}       # peer_id -> CharacterModel
var _item_meshes: Dictionary = {}  # item_id -> Node3D
var _item_pool: Dictionary = {}    # kind -> Array[Node3D]
var _item_shared_res: Dictionary = {} # pre-warmed meshes & materials (zero hitch on throw!)
var _sandbox_items: Array = []     # Array[ThrowableItem] (offline practice only)
var _sandbox_item_id: int = 1
var _pred_items: Array = []        # Local predicted bombs [{ item: ThrowableItem, age: float }] (online 0ms feedback!)
var _next_pred_id: int = -1
var _known_srv_item_ids: Dictionary = {} # tracks server IDs already matched to a predicted bomb
var last_throw_stats: Dictionary = {}    # 5-stage microsecond timestamps for throw latency diagnostics
var _sandbox_bomb_rain: bool = false
var _sandbox_rain_timer: float = 2.0
var _sandbox_king_timer: float = 14.0
var _sandbox_king_idx: int = 0
var _match_time: float = 0.0
var _visual_time: float = 0.0
var _time_left: float = 150.0
var _hud_update_acc: float = 0.0
var _match_active: bool = true
var _winner_peer: int = 0
var _input_send_acc: float = 0.0
var _king_pos: Vector3 = Vector3.ZERO
var _recorded_result: bool = false

func _ready() -> void:
	_setup_scene_nodes()
	_init_item_pool()
	_collision = ArenaCollision.new()

	if NetworkManager.is_offline_sandbox:
		_setup_offline_sandbox()
	else:
		_setup_online_match()

func _setup_scene_nodes() -> void:
	_world_env = WorldEnvironment.new()
	add_child(_world_env)
	_sun = DirectionalLight3D.new()
	add_child(_sun)
	_camera = PartyCamera.new()
	add_child(_camera)
	_camera.current = true
	_map_builder = MapBuilder.new()
	add_child(_map_builder)
	_vfx = VfxPool.new()
	add_child(_vfx)
	_hud = MatchHud.new()
	add_child(_hud)
	_hud.rematch_pressed.connect(_on_rematch)
	_hud.lobby_pressed.connect(_on_back_to_lobby)
	_hud.leave_pressed.connect(_on_leave_match)

	var touch_layer := CanvasLayer.new()
	touch_layer.layer = 4
	add_child(touch_layer)
	_touch = TouchControls.new()
	touch_layer.add_child(_touch)

func _setup_offline_sandbox() -> void:
	var cfg_map := str(SaveSystem.data.get("sandbox_map", "sky_islands"))
	if cfg_map == "auto":
		_map_id = MapDB.MAPS[randi() % MapDB.MAPS.size()]["id"]
	else:
		_map_id = cfg_map
	_mode_id = str(SaveSystem.data.get("sandbox_mode", "lps"))
	_sandbox_bomb_rain = bool(SaveSystem.data.get("sandbox_bomb_rain", false))
	var mode := ModeDB.get_mode(_mode_id)
	_collision.setup(_map_id)
	_map_builder.build_map(_map_id, _collision, _world_env, _sun)
	_hud.set_mode_label("PRACTICE: " + str(mode["short_name"]))
	_hud.set_ping_text("OFFLINE PRACTICE", Color(1.0, 0.86, 0.32))
	var rain_txt := "ON" if _sandbox_bomb_rain else "OFF"
	_hud.show_toast("%s • %s • Bomb Rain: %s" % [MapDB.get_map(_map_id)["name"], mode["short_name"], rain_txt], 2.8)

	var kpts: Array = _collision.map_data.get("king_points", [Vector3.ZERO])
	_king_pos = kpts[0]
	_map_builder.set_king_zone(bool(mode["king_zone"]), _king_pos)
	_map_builder.set_soccer_goals(bool(mode.get("soccer_ball", false)))
	if bool(mode.get("soccer_ball", false)):
		var ball := ThrowableItem.new()
		ball.setup(_sandbox_item_id, "ball", 0, Vector3(0, 3.0, 0), Vector3.ZERO)
		_sandbox_item_id += 1
		_sandbox_items.append(ball)

	var my_char := str(SaveSystem.data.get("character_id", "nova_titan"))
	var my_col := int(SaveSystem.data.get("color_index", 0))
	var my_acc := str(SaveSystem.data.get("accessory_id", "default"))
	var my_name := str(SaveSystem.data.get("player_name", "Brawler"))
	_add_player_entity(1, 0, my_name, my_char, my_col, my_acc, _collision.get_spawn(0), 99, true)
	var cls := CharacterDB.get_class_info(CharacterDB.get_character(my_char)["class_id"])
	_touch.set_ability_info(cls["name"], 0.0, float(cls["cooldown"]))
	_time_left = 999.0

func _setup_online_match() -> void:
	var payload := NetworkManager.last_match_payload
	_map_id = str(payload.get("map_id", "sky_islands"))
	_mode_id = str(payload.get("mode_id", "lps"))
	var mode := ModeDB.get_mode(_mode_id)
	_collision.setup(_map_id)
	_map_builder.build_map(_map_id, _collision, _world_env, _sun)
	_hud.set_mode_label(mode["short_name"])
	_time_left = float(payload.get("time_left", mode["duration"]))
	_king_pos = payload.get("king_pos", Vector3.ZERO)
	_map_builder.set_king_zone(bool(mode["king_zone"]), _king_pos)
	_map_builder.set_soccer_goals(bool(mode.get("soccer_ball", false)))

	var my_id := NetworkManager.get_my_peer_id()
	for pd in payload.get("players", []):
		var pid: int = int(pd["peer_id"])
		_add_player_entity(pid, int(pd["slot"]), str(pd["name"]), str(pd["character_id"]), int(pd["color_index"]), str(pd["accessory_id"]), pd["pos"], int(pd["lives"]), pid == my_id)

	if _players.has(my_id):
		var cls := CharacterDB.get_class_info(_players[my_id].class_id)
		_touch.set_ability_info(cls["name"], 0.0, float(cls["cooldown"]))

	NetworkManager.snapshot_received.connect(_on_snapshot)
	NetworkManager.match_event_received.connect(_on_match_event)
	NetworkManager.match_ended.connect(_on_match_ended)
	NetworkManager.ping_updated.connect(_on_ping_updated)
	NetworkManager.connection_state_changed.connect(_on_conn_state_changed)
	NetworkManager.room_state_updated.connect(_on_room_state_updated)
	_on_ping_updated(NetworkManager.rtt_ms if NetworkManager.rtt_ms > 0 else 40)

func _add_player_entity(pid: int, slot: int, nm: String, cid: String, cidx: int, acc: String, pos: Vector3, lives: int, is_local: bool) -> void:
	var p := PlayerPhysics.new()
	p.configure(pid, slot, nm, cid, cidx, acc, pos, lives)
	_players[pid] = p

	var model := CharacterModel.new()
	var rcol: Color = GameConfig.PLAYER_RING_COLORS[posmod(slot, GameConfig.PLAYER_RING_COLORS.size())]
	model.build(cid, cidx, acc, rcol, nm, is_local)
	model.global_position = pos
	add_child(model)
	_models[pid] = model

func _physics_process(dt: float) -> void:
	if not _match_active:
		return
	_match_time += dt
	var inp := _touch.consume_inputs()
	var my_id := NetworkManager.get_my_peer_id()

	if NetworkManager.is_offline_sandbox:
		var me: PlayerPhysics = _players.get(1)
		if me:
			me.in_move = inp["move"]
			me.in_jump_held = inp["jump_held"]
			if inp["jump_pressed"]: me.in_jump_pressed = true
			if inp["slide_pressed"]: me.in_slide_pressed = true
			if inp["attack_pressed"]: me.in_attack_pressed = true
			if inp["throw_pressed"]: me.in_throw_pressed = true
			if inp["ability_pressed"]: me.in_ability_pressed = true
			var ev := me.step(_collision, _match_time, dt)
			_play_local_step_fx(me, ev)
			if ev["threw"]:
				var t_proc: int = Time.get_ticks_usec()
				var fwd := Vector3(sin(me.yaw), 0.0, cos(me.yaw))
				var it := ThrowableItem.new()
				var s_kind: String = ["bomb", "bounce", "sticky", "freeze"][_sandbox_item_id % 4]
				it.setup(_sandbox_item_id, s_kind, 1, me.pos + fwd * 0.78 + Vector3(0, 1.05, 0), fwd * GameConfig.THROW_SPEED + Vector3(0, GameConfig.THROW_UP_SPEED, 0) + Vector3(me.vel.x, 0.0, me.vel.z) * 0.14)
				_sandbox_item_id += 1
				_sandbox_items.append(it)
				var t_inst: int = Time.get_ticks_usec()
				_update_single_item_mesh(it.id, it.kind, it.pos, it.vel)
				var t_vis: int = Time.get_ticks_usec()
				last_throw_stats = {
					"mode": "offline",
					"tap_usec": _touch.last_throw_tap_usec,
					"proc_usec": t_proc,
					"req_usec": t_proc,
					"inst_usec": t_inst,
					"vis_usec": t_vis,
					"srv_ack_usec": t_vis,
				}
			if ev["ability"] == "engineer":
				var fwd := Vector3(sin(me.yaw), 0.0, cos(me.yaw))
				var it := ThrowableItem.new()
				it.setup(_sandbox_item_id, "bumper", 1, me.pos + fwd * 1.4 + Vector3(0, 0.6, 0), Vector3.ZERO)
				_sandbox_item_id += 1
				_sandbox_items.append(it)
			if ev["ko"]:
				me.respawn_at(_collision.get_spawn(0))
				_hud.show_toast("RING OUT! Respawned", 1.2)
				AudioManager.play_sfx("ko")
		# Optional Sky Bomb Rain in Practice (OFF by default!)
		if _sandbox_bomb_rain:
			_sandbox_rain_timer -= dt
			if _sandbox_rain_timer <= 0.0 and _sandbox_items.size() < GameConfig.MAX_THROWABLES_PER_ROOM:
				_sandbox_rain_timer = randf_range(1.3, 2.2)
				var rain_it := ThrowableItem.new()
				rain_it.setup(_sandbox_item_id, ["bomb", "bounce", "sticky", "freeze"][_sandbox_item_id % 4], 0, Vector3(randf_range(-8.5, 8.5), 11.0, randf_range(-8.5, 8.5)), Vector3(randf_range(-1.0, 1.0), -2.0, randf_range(-1.0, 1.0)))
				_sandbox_item_id += 1
				_sandbox_items.append(rain_it)
		# Practice mode objectives (King Zone / Race Checkpoints / Soccer Ball kick)
		var p_mode := ModeDB.get_mode(_mode_id)
		if bool(p_mode["king_zone"]):
			_sandbox_king_timer -= dt
			if _sandbox_king_timer <= 0.0:
				_sandbox_king_timer = 12.0 if bool(p_mode.get("race_checkpoints", false)) else 18.0
				var kpts: Array = _collision.map_data.get("king_points", [Vector3.ZERO])
				_sandbox_king_idx = (_sandbox_king_idx + 1) % kpts.size()
				_king_pos = kpts[_sandbox_king_idx]
				_map_builder.set_king_zone(true, _king_pos)
				_hud.show_toast("ZONE MOVED!", 1.2)
			if me and me.pos.distance_to(_king_pos) <= 3.15 and int(round(_match_time * 10.0)) % 5 == 0:
				me.score += 1
		if bool(p_mode.get("soccer_ball", false)) and me:
			for raw_b in _sandbox_items:
				var sb: ThrowableItem = raw_b
				if sb.kind != "ball": continue
				var bdiff := sb.pos - me.pos
				if bdiff.length() < 1.95:
					var bdir := Vector3(bdiff.x, 0.25, bdiff.z).normalized()
					sb.vel = bdir * 13.5 + Vector3(0, 4.2, 0)
					AudioManager.play_sfx("bounce")
				if absf(sb.pos.x) > 10.5 and absf(sb.pos.z) < 4.5:
					me.score += 1
					_hud.show_toast("GOAL!", 1.6)
					sb.pos = Vector3(0, 3.2, 0); sb.vel = Vector3.ZERO
		# Step sandbox items
		var snaps := []
		var i := _sandbox_items.size() - 1
		while i >= 0:
			var it: ThrowableItem = _sandbox_items[i]
			if it.step(_collision, _match_time, dt):
				if it.kind == "freeze":
					_vfx.freeze_blast(it.pos)
					AudioManager.play_sfx("freeze")
				elif it.kind != "bumper":
					_vfx.explosion(it.pos)
					AudioManager.play_sfx("explosion")
					_camera.add_shake(0.55)
					if me and me.pos.distance_to(it.pos) <= it.blast_radius:
						var dir := (me.pos - it.pos).normalized()
						me.apply_knockback(dir * 17.0 + Vector3(0, 8.5, 0), 0, true)
				_sandbox_items.remove_at(i)
			else:
				snaps.append(it.to_snapshot())
			i -= 1
		_sync_item_meshes(snaps)
	else:
		# Send live inputs to authoritative server (~12Hz + instant on button events — eliminates TCP bloat!)
		var t_req: int = 0
		var urgent: bool = bool(inp["jump_pressed"]) or bool(inp["slide_pressed"]) or bool(inp["attack_pressed"]) or bool(inp["throw_pressed"]) or bool(inp["ability_pressed"])
		_input_send_acc += dt
		if NetworkManager.is_online() and (urgent or _input_send_acc >= 0.083):
			_input_send_acc = 0.0
			if bool(inp["throw_pressed"]):
				t_req = Time.get_ticks_usec()
			NetworkManager.send_input.rpc_id(1, inp["move"], inp["jump_held"], inp["jump_pressed"], inp["slide_pressed"], inp["attack_pressed"], inp["throw_pressed"], inp["ability_pressed"])

		# Instant 0ms local prediction for ALL controls (hits/KOs/scores remain 100% server-authoritative!)
		if _players.has(my_id):
			var me: PlayerPhysics = _players[my_id]
			me.in_move = inp["move"]
			me.in_jump_held = inp["jump_held"]
			if inp["jump_pressed"]: me.in_jump_pressed = true
			if inp["slide_pressed"]: me.in_slide_pressed = true
			if inp["attack_pressed"]: me.in_attack_pressed = true
			if inp["throw_pressed"]: me.in_throw_pressed = true
			if inp["ability_pressed"]: me.in_ability_pressed = true
			var t_proc: int = Time.get_ticks_usec()
			var ev := me.step(_collision, _match_time, dt)
			_play_local_step_fx(me, ev)
			# Instant 0ms local predicted bomb spawn (server remains 100% authoritative for blasts/KOs!)
			if bool(ev["threw"]):
				var fwd := Vector3(sin(me.yaw), 0.0, cos(me.yaw))
				var p_kind: String = "bomb"
				var p_it := ThrowableItem.new()
				p_it.setup(_next_pred_id, p_kind, my_id, me.pos + fwd * 0.78 + Vector3(0, 1.05, 0), fwd * GameConfig.THROW_SPEED + Vector3(0, GameConfig.THROW_UP_SPEED, 0) + Vector3(me.vel.x, 0.0, me.vel.z) * 0.14)
				_next_pred_id -= 1
				var t_inst: int = Time.get_ticks_usec()
				_pred_items.append({"item": p_it, "age": 0.0})
				# Show immediately on this exact physics tick (no wait for next snapshot!)
				_update_single_item_mesh(p_it.id, p_it.kind, p_it.pos, p_it.vel)
				var t_vis: int = Time.get_ticks_usec()
				last_throw_stats = {
					"mode": "online",
					"tap_usec": _touch.last_throw_tap_usec,
					"proc_usec": t_proc,
					"req_usec": t_req if t_req > 0 else t_proc,
					"inst_usec": t_inst,
					"vis_usec": t_vis,
					"srv_ack_usec": 0,
				}
		# Advance local predicted bombs smoothly until matched & handed off to authoritative server bomb
		var pi: int = _pred_items.size() - 1
		while pi >= 0:
			var entry: Dictionary = _pred_items[pi]
			entry["age"] = float(entry["age"]) + dt
			var p_it: ThrowableItem = entry["item"]
			p_it.step(_collision, _match_time, dt)
			# Safety TTL: discard cleanly if server never confirmed (e.g. KO'd/rate-limited) — never explodes locally!
			if float(entry["age"]) > 0.90:
				var old_id: int = p_it.id
				if _item_meshes.has(old_id):
					_return_item_mesh(old_id)
				_pred_items.remove_at(pi)
			else:
				_update_single_item_mesh(p_it.id, p_it.kind, p_it.pos, p_it.vel)
			pi -= 1

func _play_local_step_fx(me: PlayerPhysics, ev: Dictionary) -> void:
	if ev["jumped"]: AudioManager.play_sfx("jump"); _vfx.dust(me.pos)
	if ev["landed"]: AudioManager.play_sfx("land"); _camera.trigger_land_dip(0.38); _vfx.dust(me.pos)
	if ev["slid"]: AudioManager.play_sfx("slide"); _vfx.dust(me.pos)
	if ev["attacked"]: AudioManager.play_sfx("attack")
	if ev["threw"]: AudioManager.play_sfx("throw")
	if ev["hit_pad"]: AudioManager.play_sfx("bounce")
	if ev["hit_bumper"]: AudioManager.play_sfx("hit"); _camera.add_shake(0.18); _vfx.hit_sparks(me.pos)
	if ev["ability"] != "": AudioManager.play_sfx("ability"); _vfx.burst(me.pos + Vector3(0, 0.8, 0), UITheme.COL_CYAN, 10, 8.0)

func _process(dt: float) -> void:
	_visual_time += clampf(dt, 0.001, 0.05)
	_map_builder.update_visuals(_collision, _visual_time, dt)
	var alive_sum := Vector3.ZERO
	var alive_cnt := 0
	var my_id := NetworkManager.get_my_peer_id()
	for pid in _players.keys():
		var p: PlayerPhysics = _players[pid]
		# Single clean frame-rate-independent remote interpolation (zero mid-frame snapping!)
		if not NetworkManager.is_offline_sandbox and pid != my_id:
			p.interpolate_remote(dt)
		var m: CharacterModel = _models.get(pid)
		if m:
			if not _match_active and pid == _winner_peer:
				m.play_victory_dance(dt)
			else:
				m.update_from_physics(p, dt)
		if p.alive:
			alive_sum += m.global_position if m else p.pos
			alive_cnt += 1

	var focus := Vector3.ZERO
	if _players.has(my_id):
		var me: PlayerPhysics = _players[my_id]
		# Follow the silky interpolated visual character position (never raw jittering physics pos!)
		focus = _models[my_id].global_position if _models.has(my_id) else me.pos
		var cls := CharacterDB.get_class_info(me.class_id)
		_touch.set_ability_info(cls["name"], me.ability_cd, float(cls["cooldown"]))
	var center := alive_sum / float(alive_cnt) if alive_cnt > 0 else Vector3.ZERO
	if not _match_active and _models.has(_winner_peer):
		_camera.focus_mode = "podium"
		_camera.update_camera(_models[_winner_peer].global_position, dt)
	else:
		_camera.focus_mode = "follow"
		_camera.update_camera(focus, dt, center)

	# Throttle HUD scoreboard sorting & Label updates to ~8Hz (kills 60fps GC micro-stutter!)
	_hud_update_acc += dt
	if _hud_update_acc >= 0.12:
		_hud_update_acc = 0.0
		var t_val := _time_left if not NetworkManager.is_offline_sandbox else -1.0
		_hud.update_scores(_players.values(), t_val)

func _on_snapshot(snap: Dictionary) -> void:
	# Keep _match_time & _visual_time strictly monotonic — only snap on initial join or huge drift!
	var srv_mt := float(snap["mt"])
	if _match_time < 0.01 or absf(srv_mt - _match_time) > 1.5:
		_match_time = srv_mt
		_visual_time = srv_mt
	_time_left = float(snap["tl"])
	_king_pos = snap.get("kp", Vector3.ZERO)
	if _mode_id == "king_arena":
		_map_builder.set_king_zone(true, _king_pos)
	var my_id := NetworkManager.get_my_peer_id()
	for ps in snap.get("pl", []):
		var pid: int = int(ps["id"])
		if _players.has(pid):
			if pid == my_id:
				_players[pid].apply_local_reconcile(ps)
			else:
				_players[pid].apply_snapshot(ps, 0.36)
	# Reconcile any new authoritative server bombs belonging to us against local predicted bombs (never duplicate!)
	var srv_list: Array = snap.get("it", [])
	var active_srv_ids: Dictionary = {}
	for raw_it in srv_list:
		var sid: int = int(raw_it["i"])
		active_srv_ids[sid] = true
		if not _known_srv_item_ids.has(sid):
			_known_srv_item_ids[sid] = true
			var srv_kind: String = str(raw_it.get("k", "bomb"))
			if int(raw_it.get("o", 0)) == my_id and srv_kind != "bumper" and not _pred_items.is_empty():
				var matched: Dictionary = _pred_items.pop_front()
				var p_it: ThrowableItem = matched["item"]
				if int(last_throw_stats.get("srv_ack_usec", 0)) == 0:
					last_throw_stats["srv_ack_usec"] = Time.get_ticks_usec()
				# Seamlessly hand off the already-visible predicted mesh node to the authoritative server ID!
				if _item_meshes.has(p_it.id):
					var pred_node: Node3D = _item_meshes[p_it.id]
					var pred_kind: String = str(pred_node.get_meta("pool_kind", "bomb"))
					if pred_kind == srv_kind:
						_item_meshes[sid] = pred_node
						_item_meshes.erase(p_it.id)
					else:
						# In bomb_chaos, server may select bounce/sticky/freeze — swap cleanly with zero duplication!
						var carry_pos: Vector3 = pred_node.position
						_return_item_mesh(p_it.id)
						var swapped: Node3D = _borrow_item_mesh(srv_kind)
						swapped.position = carry_pos
						_item_meshes[sid] = swapped
	# Prevent unbounded growth of _known_srv_item_ids over long matches
	if _known_srv_item_ids.size() > 128:
		for old_sid in _known_srv_item_ids.keys().duplicate():
			if not active_srv_ids.has(old_sid):
				_known_srv_item_ids.erase(old_sid)
	# Keep active predicted bombs visible alongside authoritative server items
	var combined: Array = srv_list.duplicate()
	for entry in _pred_items:
		var p_it: ThrowableItem = entry["item"]
		combined.append(p_it.to_snapshot())
	_sync_item_meshes(combined)

func _init_item_pool() -> void:
	# Pre-allocate shared meshes & materials ONCE in _ready() so throwing a bomb causes ZERO main-thread hitch!
	var sp_bomb := SphereMesh.new(); sp_bomb.radius = 0.44; sp_bomb.height = 0.88; sp_bomb.radial_segments = 12; sp_bomb.rings = 6
	var sp_ball := SphereMesh.new(); sp_ball.radius = 1.25; sp_ball.height = 2.5; sp_ball.radial_segments = 16; sp_ball.rings = 8
	var bm_sticky := BoxMesh.new(); bm_sticky.size = Vector3(0.68, 0.68, 0.68)
	var cm_bump := CylinderMesh.new(); cm_bump.top_radius = 0.85; cm_bump.bottom_radius = 0.92; cm_bump.height = 0.75; cm_bump.radial_segments = 12
	var cm_cap := CylinderMesh.new(); cm_cap.top_radius = 0.14; cm_cap.bottom_radius = 0.18; cm_cap.height = 0.22; cm_cap.radial_segments = 8
	var tm_ring := TorusMesh.new(); tm_ring.inner_radius = 0.56; tm_ring.outer_radius = 0.66; tm_ring.rings = 16; tm_ring.ring_segments = 6
	var tm_band := TorusMesh.new(); tm_band.inner_radius = 1.18; tm_band.outer_radius = 1.29; tm_band.rings = 16; tm_band.ring_segments = 6

	var m_bomb := StandardMaterial3D.new(); m_bomb.albedo_color = Color(0.12, 0.13, 0.18); m_bomb.roughness = 0.32; m_bomb.emission_enabled = true; m_bomb.emission = Color(1.0, 0.36, 0.10); m_bomb.emission_energy_multiplier = 0.45
	var m_cap := StandardMaterial3D.new(); m_cap.albedo_color = Color(1.0, 0.80, 0.18); m_cap.emission_enabled = true; m_cap.emission = Color(1.0, 0.52, 0.08); m_cap.emission_energy_multiplier = 0.9
	var m_ring := StandardMaterial3D.new(); m_ring.albedo_color = Color(1.0, 0.42, 0.14, 0.55); m_ring.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m_ring.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var m_bounce := StandardMaterial3D.new(); m_bounce.albedo_color = Color(1.0, 0.40, 0.76); m_bounce.roughness = 0.25; m_bounce.emission_enabled = true; m_bounce.emission = Color(1.0, 0.22, 0.58); m_bounce.emission_energy_multiplier = 0.45
	var m_sticky := StandardMaterial3D.new(); m_sticky.albedo_color = Color(0.24, 0.90, 0.38); m_sticky.roughness = 0.35; m_sticky.emission_enabled = true; m_sticky.emission = Color(0.16, 0.76, 0.28); m_sticky.emission_energy_multiplier = 0.42
	var m_freeze := StandardMaterial3D.new(); m_freeze.albedo_color = Color(0.32, 0.88, 1.0); m_freeze.roughness = 0.18; m_freeze.emission_enabled = true; m_freeze.emission = Color(0.20, 0.76, 1.0); m_freeze.emission_energy_multiplier = 0.55
	var m_bump := StandardMaterial3D.new(); m_bump.albedo_color = Color(0.24, 0.88, 0.58); m_bump.emission_enabled = true; m_bump.emission = Color(0.18, 0.78, 0.50); m_bump.emission_energy_multiplier = 0.35
	var m_ball := StandardMaterial3D.new(); m_ball.albedo_color = Color(0.95, 0.96, 1.0); m_ball.roughness = 0.42
	var m_band := StandardMaterial3D.new(); m_band.albedo_color = Color(0.14, 0.16, 0.24)

	_item_shared_res = {
		"sp_bomb": sp_bomb, "sp_ball": sp_ball, "bm_sticky": bm_sticky, "cm_bump": cm_bump,
		"cm_cap": cm_cap, "tm_ring": tm_ring, "tm_band": tm_band,
		"m_bomb": m_bomb, "m_cap": m_cap, "m_ring": m_ring, "m_bounce": m_bounce,
		"m_sticky": m_sticky, "m_freeze": m_freeze, "m_bump": m_bump, "m_ball": m_ball, "m_band": m_band,
	}
	for k in ["bomb", "bounce", "sticky", "freeze"]:
		_item_pool[k] = []
		var count := 8 if k == "bomb" else 3
		for _i in range(count):
			var node := _create_item_mesh(k)
			node.visible = false
			node.set_meta("pool_kind", k)
			add_child(node)
			_item_pool[k].append(node)

func _borrow_item_mesh(kind: String) -> Node3D:
	if _item_pool.has(kind) and not _item_pool[kind].is_empty():
		var n: Node3D = _item_pool[kind].pop_back()
		var bp := n.get_node_or_null("RollPivot") as Node3D
		if bp:
			bp.rotation = Vector3.ZERO
		n.visible = true
		return n
	var fresh := _create_item_mesh(kind)
	fresh.set_meta("pool_kind", kind)
	add_child(fresh)
	return fresh

func _return_item_mesh(iid: int) -> void:
	if not _item_meshes.has(iid):
		return
	var node: Node3D = _item_meshes[iid]
	_item_meshes.erase(iid)
	var k: String = str(node.get_meta("pool_kind", "bomb"))
	node.visible = false
	var bp := node.get_node_or_null("RollPivot") as Node3D
	if bp:
		bp.rotation = Vector3.ZERO
	if _item_pool.has(k) and _item_pool[k].size() < 12:
		_item_pool[k].append(node)
	else:
		node.queue_free()

func _update_single_item_mesh(iid: int, kind: String, pos: Vector3, iv: Vector3) -> void:
	if not _item_meshes.has(iid):
		_item_meshes[iid] = _borrow_item_mesh(kind)
	var node: Node3D = _item_meshes[iid]
	node.position = pos
	var horiz := Vector3(iv.x, 0.0, iv.z)
	var spd := horiz.length()
	var ball_pivot := node.get_node_or_null("RollPivot") as Node3D
	if ball_pivot and spd > 0.22:
		var r_rad := 1.25 if kind == "ball" else 0.44
		var axis := Vector3.UP.cross(horiz / spd).normalized()
		var ang := clampf(spd * get_process_delta_time() / r_rad, 0.0, 0.35)
		ball_pivot.rotate(axis, ang)

func _sync_item_meshes(items_list: Array) -> void:
	var seen := {}
	for it in items_list:
		var iid: int = int(it["i"])
		seen[iid] = true
		_update_single_item_mesh(iid, str(it["k"]), it["p"], it.get("v", Vector3.ZERO))
	for iid in _item_meshes.keys().duplicate():
		if not seen.has(iid):
			_return_item_mesh(iid)

func _create_item_mesh(kind: String) -> Node3D:
	var n := Node3D.new()
	var pivot := Node3D.new()
	pivot.name = "RollPivot"
	n.add_child(pivot)
	var m := MeshInstance3D.new()
	match kind:
		"bounce":
			m.mesh = _item_shared_res["sp_bomb"]
			m.material_override = _item_shared_res["m_bounce"]
		"sticky":
			m.mesh = _item_shared_res["bm_sticky"]
			m.material_override = _item_shared_res["m_sticky"]
		"freeze":
			m.mesh = _item_shared_res["sp_bomb"]
			m.material_override = _item_shared_res["m_freeze"]
		"bumper":
			m.mesh = _item_shared_res["cm_bump"]
			m.material_override = _item_shared_res["m_bump"]
		"ball":
			m.mesh = _item_shared_res["sp_ball"]
			m.material_override = _item_shared_res["m_ball"]
			var band := MeshInstance3D.new()
			band.mesh = _item_shared_res["tm_band"]
			band.material_override = _item_shared_res["m_band"]
			pivot.add_child(band)
		_:
			m.mesh = _item_shared_res["sp_bomb"]
			m.material_override = _item_shared_res["m_bomb"]
			var cap := MeshInstance3D.new()
			cap.mesh = _item_shared_res["cm_cap"]
			cap.material_override = _item_shared_res["m_cap"]
			cap.position = Vector3(0, 0.42, 0)
			pivot.add_child(cap)
			var ring := MeshInstance3D.new()
			ring.mesh = _item_shared_res["tm_ring"]
			ring.material_override = _item_shared_res["m_ring"]
			ring.scale = Vector3(1, 0.22, 1)
			ring.position = Vector3(0, -0.34, 0)
			n.add_child(ring)
	pivot.add_child(m)
	return n

func _on_match_event(ev: Dictionary) -> void:
	var t := str(ev.get("t", ""))
	match t:
		"start":
			AudioManager.play_sfx("start")
			_hud.show_countdown(0)
		"countdown":
			AudioManager.play_sfx("countdown")
			_hud.show_countdown(int(ev["v"]))
		"explosion":
			_vfx.explosion(ev["p"])
			AudioManager.play_sfx("explosion")
			_camera.add_shake(0.32)
		"freeze":
			_vfx.freeze_blast(ev["p"])
			AudioManager.play_sfx("freeze")
		"hit":
			_vfx.hit_sparks(ev["p"])
			AudioManager.play_sfx("hit")
		"ability":
			if int(ev.get("id", -1)) != NetworkManager.get_my_peer_id():
				AudioManager.play_sfx("ability")
				_vfx.burst(ev.get("p", Vector3.ZERO), UITheme.COL_PURPLE, 10, 8.5)
		"ko":
			AudioManager.play_sfx("ko")
			_camera.add_shake(0.24)
			var vic_id := int(ev["id"])
			if _players.has(vic_id):
				_hud.show_toast("%s KNOCKED OUT!" % _players[vic_id].player_name, 1.8)
		"king_move":
			_king_pos = ev["p"]
			_map_builder.set_king_zone(true, _king_pos)
			_hud.show_toast("CROWN ZONE MOVED!", 1.5)
		"toast":
			_hud.show_toast(str(ev.get("msg", "")), 2.0)
		"sfx":
			# Avoid double-playing sounds already triggered by local 0ms prediction
			if int(ev.get("id", -1)) == NetworkManager.get_my_peer_id() and str(ev["k"]) in ["jump", "slide", "attack", "throw"]:
				return
			AudioManager.play_sfx(str(ev["k"]), 0.08, 0.7)

func _on_match_ended(results: Dictionary) -> void:
	_match_active = false
	_touch.visible = false
	var standings: Array = results.get("standings", [])
	var my_id := NetworkManager.get_my_peer_id()
	if not standings.is_empty():
		_winner_peer = int(standings[0]["peer_id"])
	var is_host := int(NetworkManager.current_room.get("host_peer", 0)) == my_id
	_hud.show_results(standings, my_id, is_host)

	var my_place := standings.size()
	var my_score := 0
	var my_kos := 0
	for i in range(standings.size()):
		if int(standings[i]["peer_id"]) == my_id:
			my_place = i + 1
			my_score = int(standings[i]["score"])
			my_kos = int(standings[i]["kos"])
	AudioManager.play_sfx("victory" if my_place == 1 else "defeat")
	if not _recorded_result:
		_recorded_result = true
		SaveSystem.record_match(ModeDB.get_mode(_mode_id)["name"], MapDB.get_map(_map_id)["name"], my_place, my_score, my_kos, standings.size())

func _on_ping_updated(ms: int) -> void:
	var col := Color(0.45, 0.98, 0.58) if ms < 90 else (Color(1.0, 0.84, 0.24) if ms < 180 else Color(1.0, 0.36, 0.34))
	_hud.set_ping_text("%d ms" % ms, col)

func _on_conn_state_changed(state: String, detail: String) -> void:
	if state == "connected":
		_hud.set_status_overlay(false)
	else:
		_hud.set_status_overlay(true, detail)

func _on_room_state_updated(state: Dictionary) -> void:
	if str(state.get("phase", "")) == "lobby":
		get_tree().change_scene_to_file("res://scenes/main/online_lobby.tscn")

func _on_rematch() -> void:
	if NetworkManager.is_online():
		NetworkManager.req_rematch.rpc_id(1)
	else:
		get_tree().change_scene_to_file("res://scenes/game/match_scene.tscn")

func _on_back_to_lobby() -> void:
	if NetworkManager.is_online():
		NetworkManager.req_rematch.rpc_id(1)
		get_tree().change_scene_to_file("res://scenes/main/online_lobby.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")

func _on_leave_match() -> void:
	NetworkManager.leave_room()
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_leave_match()
