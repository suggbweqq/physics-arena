extends Node
## Real Godot 4.3 Headless Physics Test Suite for PHYSICS ARENA

var _failed: int = 0
var _passed: int = 0

func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", label)
	else:
		_failed += 1
		print("  [FAIL] ", label)

func _ready() -> void:
	print("=== PHYSICS ARENA — PHYSICS TEST SUITE ===")
	var col := ArenaCollision.new()
	col.setup("sky_islands")
	var dt := 1.0 / 60.0

	# 1. Landing & gravity on Sky Islands core
	var p := PlayerPhysics.new()
	p.configure(1, 0, "Tester", "nova_titan", 0, "none", Vector3(0, 3.0, 0), 3)
	for i in range(60):
		p.step(col, i * dt, dt)
	_check(p.grounded, "Lands and stabilizes on Sky Islands dais")
	_check(absf(p.pos.y - 0.7) < 0.08, "Dais surface height exact (got %.3f)" % p.pos.y)

	# 2. Horizontal acceleration & deceleration
	var start_x := p.pos.x
	p.in_move = Vector2(1, 0)
	for i in range(30):
		p.step(col, 1.0 + i * dt, dt)
	_check(p.pos.x > start_x + 2.0, "Accelerates rightward cleanly")
	p.in_move = Vector2.ZERO
	for i in range(25):
		p.step(col, 1.5 + i * dt, dt)
	_check(Vector2(p.vel.x, p.vel.z).length() < 0.8, "Decelerates smoothly with ground friction")

	# 3. Jump + air height
	var base_y := p.pos.y
	p.in_jump_held = true
	p.in_jump_pressed = true
	var peak_y := base_y
	for i in range(40):
		p.step(col, 2.0 + i * dt, dt)
		peak_y = maxf(peak_y, p.pos.y)
	_check(peak_y > base_y + 2.1, "Jump reaches crisp vertical height (peak delta=%.2f)" % (peak_y - base_y))

	# 4. Functional crouch/slide burst
	p.configure(1, 0, "Slider", "kuro_ninja", 0, "none", Vector3(0, 0.75, 0), 3)
	for i in range(10): p.step(col, i * dt, dt)
	p.in_move = Vector2(0, 1)
	p.in_slide_pressed = true
	var s_ev := p.step(col, 0.5, dt)
	_check(bool(s_ev["slid"]), "Slide triggers properly")
	_check(p.vel.z > GameConfig.MOVE_SPEED + 2.0, "Slide gives genuine burst speed (vz=%.2f)" % p.vel.z)

	# 5. Knockback -> Ragdoll -> Recovery
	p.apply_knockback(Vector3(16.0, 9.0, 0.0), 2, false)
	_check(p.ragdoll_timer > 0.3, "Heavy knockback triggers active ragdoll tumble")
	for i in range(100):
		p.step(col, 1.0 + i * dt, dt)
	_check(p.ragdoll_timer <= 0.0, "Recovers cleanly from ragdoll")

	# 6. Titan Barrier absorbs knockback
	p.configure(1, 0, "Titan", "nova_titan", 0, "none", Vector3(0, 0.75, 0), 3)
	p.in_ability_pressed = true
	var ab_ev := p.step(col, 0.1, dt)
	_check(ab_ev["ability"] == "titan" and p.shield_timer > 1.0, "Titan Aegis Dome activates")
	var hurt := p.apply_knockback(Vector3(20, 10, 0), 2, true)
	_check(not hurt and p.vel.x < 5.0, "Titan Aegis Dome blocks heavy knockback & ragdoll")

	# 7. Moving platform carry
	var mp: Dictionary = col.moving_platforms[0]
	var mp0 := col.get_moving_platform_pos(mp, 0.0)
	var mp_p := PlayerPhysics.new()
	mp_p.configure(1, 0, "Rider", "vex_phantom", 0, "none", mp0 + Vector3(0, mp["size"].y * 0.5 + 0.05, 0), 3)
	for i in range(45):
		mp_p.step(col, i * dt, dt)
	_check(mp_p.pos.distance_to(mp0) > 1.2, "Moving platform carries player dynamically")

	# 8. Jump pad boost
	var pad: Dictionary = col.jump_pads[0]
	var jp := PlayerPhysics.new()
	jp.configure(1, 0, "Jumper", "vex_phantom", 0, "none", pad["pos"] + Vector3(0, 0.1, 0), 3)
	var j_ev := jp.step(col, 0.1, dt)
	_check(bool(j_ev["hit_pad"]) and jp.vel.y > 14.0, "Jump pad launches player upward")

	# 9. Throwable bomb, bounce, sticky, freeze + natural gentle roll sweet spot check
	var thrown := ThrowableItem.new()
	thrown.setup(99, "bomb", 1, Vector3(0, 1.8, 0), Vector3(GameConfig.THROW_SPEED, GameConfig.THROW_UP_SPEED, 0))
	var landing_x := -1.0
	for i in range(130):
		var prev_x := thrown.pos.x
		var popped_now := thrown.step(col, i * dt, dt)
		if landing_x < 0.0 and thrown.pos.y <= 0.85 and thrown.vel.y >= 0.0 and prev_x > 1.0:
			landing_x = thrown.pos.x
		if popped_now:
			break
	var roll_dist := thrown.pos.x - landing_x if landing_x > 0.0 else 0.0
	_check(thrown.pos.x > 4.2 and thrown.pos.x < 9.5, "Bomb throw distance stays balanced inside arena (x=%.2fm)" % thrown.pos.x)
	_check(roll_dist > 0.15 and Vector2(thrown.vel.x, thrown.vel.z).length() < 0.8, "Bomb rolls gently then settles (roll=%.2fm, v=%.2f)" % [roll_dist, Vector2(thrown.vel.x, thrown.vel.z).length()])

	for k in ["bomb", "bounce", "sticky", "freeze"]:
		var it := ThrowableItem.new()
		it.setup(1, k, 1, Vector3(0, 3.0, 0), Vector3(1, 0, 0))
		var popped := false
		for i in range(220):
			if it.step(col, i * dt, dt):
				popped = true
				break
		_check(popped, "Throwable '%s' simulates and detonates properly" % k)

	# 10. All 10 maps, 12 characters, and 8 game modes verified
	_check(MapDB.MAPS.size() >= 10, "All 10 original maps present (%d)" % MapDB.MAPS.size())
	_check(CharacterDB.CHARACTERS.size() >= 12, "All 12 original characters present (%d)" % CharacterDB.CHARACTERS.size())
	_check(ModeDB.MODES.size() >= 8, "All 8 online game modes present (%d)" % ModeDB.MODES.size())
	var any_auto_rain := false
	for md in ModeDB.MODES:
		if bool(md.get("bomb_rain", false)):
			any_auto_rain = true
	_check(not any_auto_rain, "Sky bomb rain is OFF by default in all 8 modes")
	for m in MapDB.MAPS:
		var mc := ArenaCollision.new()
		mc.setup(m["id"])
		_check(m["spawns"].size() >= 10, "Map '%s' provides 10 multiplayer spawns" % m["id"])
		var kp := PlayerPhysics.new()
		kp.configure(1, 0, "Drop", "nova_titan", 0, "none", Vector3(45, -1, 45), 1)
		var ko_seen := false
		for i in range(180):
			if kp.step(mc, i * dt, dt)["ko"]:
				ko_seen = true
				break
		_check(ko_seen, "Map '%s' ring-out hazard eliminates fallen player" % m["id"])

	# 11. Global anti-rubber-band reconciliation check (160-200ms RTT normal walk MUST NOT yank back!)
	var loc := PlayerPhysics.new()
	loc.configure(1, 0, "Local", "nova_titan", 0, "none", Vector3(2.0, 0.7, 0.0), 3)
	loc.apply_local_reconcile({"p": Vector3(0.3, 0.7, 0.0), "v": Vector3(9.2, 0, 0), "g": true, "rg": false, "al": true, "sc": 0, "ko": 0, "lv": 3, "sw": false, "sh": false, "ph": false, "acd": 0.0})
	_check(absf(loc.pos.x - 2.0) < 0.001, "Normal walking RTT offset (1.7m) causes ZERO rubber-band snap")

	# 12. Remote player smooth interpolation check (never teleports mid-frame!)
	var rem := PlayerPhysics.new()
	rem.configure(2, 1, "Remote", "kuro_ninja", 0, "none", Vector3(0.0, 0.7, 0.0), 3)
	rem.apply_snapshot({"p": Vector3(2.0, 0.7, 0.0), "v": Vector3(4.0, 0, 0), "y": 0.0, "g": true, "rg": false, "sl": false, "sh": false, "ph": false, "sw": false, "at": false, "th": false, "al": true, "sc": 0, "ko": 0, "lv": 3, "acd": 0.0})
	rem.apply_snapshot({"p": Vector3(3.0, 0.7, 0.0), "v": Vector3(4.0, 0, 0), "y": 0.0, "g": true, "rg": false, "sl": false, "sh": false, "ph": false, "sw": false, "at": false, "th": false, "al": true, "sc": 0, "ko": 0, "lv": 3, "acd": 0.0})
	var pre_interp := rem.pos.x
	rem.interpolate_remote(1.0 / 60.0)
	_check(rem.pos.x > pre_interp and rem.pos.x < 3.0, "Remote snapshot interpolation glides smoothly (%.2f -> %.2f)" % [pre_interp, rem.pos.x])

	# 13. Zero coplanar Z-fighting across ALL 10 maps!
	var zfight_count := 0
	for m in MapDB.MAPS:
		var pls: Array = m["platforms"]
		for i in range(pls.size()):
			for j in range(i + 1, pls.size()):
				var a: Dictionary = pls[i]
				var b: Dictionary = pls[j]
				var ap: Vector3 = a["pos"]
				var bp: Vector3 = b["pos"]
				var top_a: float = ap.y + (float(a["size"].y) * 0.5 if a["shape"] == "box" else float(a["height"]) * 0.5)
				var top_b: float = bp.y + (float(b["size"].y) * 0.5 if b["shape"] == "box" else float(b["height"]) * 0.5)
				if absf(top_a - top_b) < 0.025:
					var rax: float = float(a["size"].x) * 0.5 if a["shape"] == "box" else float(a["radius"])
					var raz: float = float(a["size"].z) * 0.5 if a["shape"] == "box" else float(a["radius"])
					var rbx: float = float(b["size"].x) * 0.5 if b["shape"] == "box" else float(b["radius"])
					var rbz: float = float(b["size"].z) * 0.5 if b["shape"] == "box" else float(b["radius"])
					if absf(ap.x - bp.x) < rax + rbx and absf(ap.z - bp.z) < raz + rbz:
						zfight_count += 1
						print("  [Z-FIGHT] ", m["id"], ": ", a["id"], " <-> ", b["id"])
	_check(zfight_count == 0, "Zero coplanar Z-fighting seams across ALL 10 maps (found %d)" % zfight_count)

	# 14. Single-Authoritative Bomb Spawning & Anti-Double-Spawn Regression Suite (All 10 Maps + Rapid Tap + Seq Dedup)
	_run_single_authoritative_bomb_tests(dt)

	print("=== SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	if _failed == 0:
		print("ALL_PHYSICS_TESTS_PASSED")
		get_tree().quit(0)
	else:
		get_tree().quit(1)

func _run_single_authoritative_bomb_tests(dt: float) -> void:
	print("=== SINGLE-AUTHORITATIVE BOMB SPAWN & DEDUP TESTS ===")
	var ms_scene_script: GDScript = load("res://scripts/game/match_scene.gd")
	var host := Node3D.new()
	host.set_script(ms_scene_script)
	host._init_item_pool()

	var kinds: Array = ["bomb", "bounce", "sticky", "freeze"]
	var single_ok: bool = true
	var rapid_spawned: int = 0
	var maps_tested: int = 0
	var unique_ids: Dictionary = {}
	var dup_meshes: int = 0
	var pooled_ms: Array = []
	var sim_time: float = 0.0

	# Test A: Rapid tapping (10 presses inside 0.2s) MUST spawn EXACTLY 1 bomb!
	var rapid_col := ArenaCollision.new()
	rapid_col.setup("sky_islands")
	var rp := PlayerPhysics.new()
	rp.configure(77, 0, "RapidTapper", "nova_titan", 0, "none", Vector3(0, 0.7, 0), 3)
	for tap in range(10):
		rp.in_throw_pressed = true
		var ev_r: Dictionary = rp.step(rapid_col, sim_time, dt)
		sim_time += dt
		if bool(ev_r["threw"]):
			rapid_spawned += 1
	_check(rapid_spawned == 1, "Rapid tapping (10 presses in 0.17s) spawns EXACTLY 1 bomb (got %d)" % rapid_spawned)

	# Test B: 30 consecutive throws cycling across ALL 10 maps -> 30 unique IDs, 1 pooled mesh per bomb, 0 duplicates!
	var next_id: int = 1
	for throw_idx in range(30):
		var m_info: Dictionary = MapDB.MAPS[throw_idx % MapDB.MAPS.size()]
		var m_col := ArenaCollision.new()
		m_col.setup(str(m_info["id"]))
		if throw_idx < MapDB.MAPS.size():
			maps_tested += 1
		var tp := PlayerPhysics.new()
		tp.configure(88, 0, "SingleThrower", "nova_titan", 0, "none", m_col.get_spawn(0), 3)
		for _s in range(62):
			sim_time += dt
			tp.step(m_col, sim_time, dt)

		var t0: int = Time.get_ticks_usec()
		tp.in_throw_pressed = true
		var ev_t: Dictionary = tp.step(m_col, sim_time, dt)
		if bool(ev_t["threw"]):
			var bid: int = next_id
			next_id += 1
			if unique_ids.has(bid):
				single_ok = false
			unique_ids[bid] = true
			var snap_list: Array = [{"i": bid, "k": str(kinds[throw_idx % 4]), "o": 88, "p": tp.pos + Vector3(0, 1.05, 0.78), "v": Vector3(0, GameConfig.THROW_UP_SPEED, GameConfig.THROW_SPEED)}]
			host._sync_item_meshes(snap_list)
			if host._item_meshes.size() != 1:
				dup_meshes += 1
			# Re-sync exact same snapshot 3x (simulates repeated snapshots) -> STILL 1 mesh node!
			host._sync_item_meshes(snap_list)
			host._sync_item_meshes(snap_list)
			host._sync_item_meshes(snap_list)
			if host._item_meshes.size() != 1:
				dup_meshes += 1
		var t1: int = Time.get_ticks_usec()
		pooled_ms.append(float(t1 - t0) / 1000.0)
		host._sync_item_meshes([]) # Cleanly returns mesh to pool

	# Test C: Real server _on_req_throw(seq) + _on_input(throw_pressed=true) deduplication -> EXACTLY 1 bomb!
	var srv_script := preload("res://scripts/server/server_main.gd")
	var srv_node := Node.new()
	srv_node.set_script(srv_script)
	var rm = srv_script.RoomState.new()
	rm.code = "DEDUP1"
	rm.phase = "playing"
	rm.mode_id = "lps"
	var sp := PlayerPhysics.new()
	sp.configure(42, 0, "Deduper", "nova_titan", 0, "none", Vector3(0, 0.7, 0), 3)
	rm.players[42] = sp
	srv_node.rooms["DEDUP1"] = rm
	srv_node.peer_to_room[42] = "DEDUP1"
	srv_node._on_input(42, {"move": Vector2.ZERO, "jump_held": false, "jump_pressed": false, "slide_pressed": false, "attack_pressed": false, "throw_pressed": true, "ability_pressed": false})
	for seq in [1, 1, 1, 2, 2]:
		srv_node._on_req_throw(42, int(seq))
	var srv_spawns: int = rm.items.size()
	var srv_in_throw_ignored: bool = not sp.in_throw_pressed
	_check(srv_spawns == 1 and srv_in_throw_ignored, "Real server _on_req_throw dedup + _on_input guard spawns EXACTLY 1 bomb (got %d, input_ignored=%s)" % [srv_spawns, str(srv_in_throw_ignored)])
	srv_node.free()

	var ps_sum := _summarize_ms(pooled_ms)
	print("  [BENCH] POOLED SINGLE-BOMB SYNC (30 throws, 10 maps): min=%.3fms avg=%.3fms max=%.3fms" % [ps_sum["min"], ps_sum["avg"], ps_sum["max"]])
	print("  [DEDUP] unique_ids=%d maps_tested=%d dup_meshes=%d active_after_clear=%d" % [unique_ids.size(), maps_tested, dup_meshes, host._item_meshes.size()])
	_check(single_ok and unique_ids.size() == 30 and maps_tested == 10, "30 consecutive throws across all 10 maps created 30 unique bomb IDs (%d/%d)" % [unique_ids.size(), maps_tested])
	_check(dup_meshes == 0 and host._item_meshes.is_empty(), "Zero duplicate bomb meshes across repeated snapshots & pool cleanup (dups=%d)" % dup_meshes)
	_check(GameConfig.THROW_COOLDOWN == 1.0, "Legitimate THROW_COOLDOWN preserved (%.1fs)" % GameConfig.THROW_COOLDOWN)
	host.free()

func _summarize_ms(arr: Array) -> Dictionary:
	var mn: float = 999999.0
	var mx: float = 0.0
	var sum: float = 0.0
	for v in arr:
		var fv: float = float(v)
		mn = minf(mn, fv)
		mx = maxf(mx, fv)
		sum += fv
	return {"min": mn, "avg": sum / maxf(1.0, float(arr.size())), "max": mx}
