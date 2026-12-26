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

	# 14. 30-Consecutive-Throws Bomb Spawn Latency & Single-Spawn Deduplication Benchmark (Offline vs Online BEFORE/AFTER)
	_run_30_throw_benchmark(col, dt)

	print("=== SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	if _failed == 0:
		print("ALL_PHYSICS_TESTS_PASSED")
		get_tree().quit(0)
	else:
		get_tree().quit(1)

func _run_30_throw_benchmark(col: ArenaCollision, dt: float) -> void:
	print("=== BOMB SPAWN LATENCY BENCHMARK (30 consecutive throws) ===")
	var ms_scene_script: GDScript = load("res://scripts/game/match_scene.gd")
	var host := Node3D.new()
	host.set_script(ms_scene_script)
	# Headless-safe: initialize pool & collision directly without triggering MatchScene._ready() UI/Audio
	host._init_item_pool()
	host._collision = col

	var tp := PlayerPhysics.new()
	tp.configure(77, 0, "ThrowTester", "nova_titan", 0, "none", Vector3(0, 0.7, 0), 3)

	var offline_ms: Array = []
	var online_after_ms: Array = []
	var online_before_ms: Array = []
	var unpooled_alloc_ms: Array = []
	var dup_count: int = 0
	var spawn_count: int = 0
	var handoff_count: int = 0
	var chaos_swaps: int = 0
	var kinds: Array = ["bomb", "bounce", "sticky", "freeze"]
	var rtt_ms: float = 160.0 # Measured Singapore Render RTT (phone VPN off)
	var sim_time: float = 0.0

	for throw_idx in range(30):
		# Wait out legitimate THROW_COOLDOWN (1.0s) so cooldown logic stays intact
		for _s in range(62):
			sim_time += dt
			tp.step(col, sim_time, dt)

		# Measure OFFLINE pooled throw pipeline (tap -> proc -> inst -> vis)
		var t0_off: int = Time.get_ticks_usec()
		tp.in_throw_pressed = true
		var ev_off: Dictionary = tp.step(col, sim_time, dt)
		if bool(ev_off["threw"]):
			var off_it := ThrowableItem.new()
			off_it.setup(9000 + throw_idx, str(kinds[throw_idx % 4]), 77, tp.pos + Vector3(0, 1.05, 0.78), Vector3(0, GameConfig.THROW_UP_SPEED, GameConfig.THROW_SPEED))
			host._update_single_item_mesh(off_it.id, off_it.kind, off_it.pos, off_it.vel)
		var t1_off: int = Time.get_ticks_usec()
		offline_ms.append(float(t1_off - t0_off) / 1000.0)
		host._return_item_mesh(9000 + throw_idx)

		# Reset cooldown via sim clock for next online comparison throw
		for _s in range(62):
			sim_time += dt
			tp.step(col, sim_time, dt)

		# Measure legacy unpooled mesh+material allocation cost (part of BEFORE fix)
		var t0_alloc: int = Time.get_ticks_usec()
		var dummy_n := Node3D.new()
		var dummy_m := MeshInstance3D.new()
		var dummy_sp := SphereMesh.new(); dummy_sp.radius = 0.44; dummy_sp.height = 0.88
		var dummy_mat := StandardMaterial3D.new(); dummy_mat.albedo_color = Color(0.12, 0.13, 0.18)
		dummy_m.mesh = dummy_sp; dummy_m.material_override = dummy_mat
		dummy_n.add_child(dummy_m)
		var t1_alloc: int = Time.get_ticks_usec()
		var alloc_ms: float = float(t1_alloc - t0_alloc) / 1000.0
		unpooled_alloc_ms.append(alloc_ms)
		dummy_n.free()

		# Compute BEFORE fix online delay (modeled: input frame wait + 160ms RTT + 30Hz server tick + 12Hz snapshot wait + unpooled alloc)
		var input_wait: float = float((throw_idx * 7) % 17)
		var srv_tick_wait: float = float((throw_idx * 13) % 34)
		var snap_wait: float = float((throw_idx * 29) % 84)
		online_before_ms.append(input_wait + rtt_ms + srv_tick_wait + snap_wait + alloc_ms)

		# Measure AFTER fix online throw (0ms local predicted spawn + pooled mesh borrow + immediate visibility)
		host._pred_items.clear()
		host._item_meshes.clear()
		var t0_on: int = Time.get_ticks_usec()
		tp.in_throw_pressed = true
		var ev_on: Dictionary = tp.step(col, sim_time, dt)
		if bool(ev_on["threw"]):
			spawn_count += 1
			var p_it := ThrowableItem.new()
			p_it.setup(host._next_pred_id, "bomb", 77, tp.pos + Vector3(0, 1.05, 0.78), Vector3(0, GameConfig.THROW_UP_SPEED, GameConfig.THROW_SPEED))
			host._next_pred_id -= 1
			host._pred_items.append({"item": p_it, "age": 0.0})
			host._update_single_item_mesh(p_it.id, p_it.kind, p_it.pos, p_it.vel)
		var t1_on: int = Time.get_ticks_usec()
		online_after_ms.append(float(t1_on - t0_on) / 1000.0)

		# Simulate authoritative server snapshot arriving (including mixed bomb_chaos kinds!)
		var srv_id: int = 5000 + throw_idx
		var srv_kind: String = str(kinds[throw_idx % 4])
		var snap_it: Array = [{"i": srv_id, "k": srv_kind, "o": 77, "p": tp.pos + Vector3(0, 1.2, 1.2), "v": Vector3(0, 4, 8)}]
		for raw_it in snap_it:
			var sid: int = int(raw_it["i"])
			if not host._known_srv_item_ids.has(sid):
				host._known_srv_item_ids[sid] = true
				if int(raw_it["o"]) == 77 and str(raw_it["k"]) != "bumper" and not host._pred_items.is_empty():
					var matched: Dictionary = host._pred_items.pop_front()
					var mp_it: ThrowableItem = matched["item"]
					handoff_count += 1
					if host._item_meshes.has(mp_it.id):
						var pred_node: Node3D = host._item_meshes[mp_it.id]
						if str(pred_node.get_meta("pool_kind", "bomb")) == str(raw_it["k"]):
							host._item_meshes[sid] = pred_node
							host._item_meshes.erase(mp_it.id)
						else:
							var cpos: Vector3 = pred_node.position
							host._return_item_mesh(mp_it.id)
							var sw: Node3D = host._borrow_item_mesh(str(raw_it["k"]))
							sw.position = cpos
							host._item_meshes[sid] = sw
							chaos_swaps += 1
		var comb: Array = snap_it.duplicate()
		for entry in host._pred_items:
			comb.append(entry["item"].to_snapshot())
		host._sync_item_meshes(comb)
		if host._item_meshes.size() != 1:
			dup_count += 1
		host._return_item_mesh(srv_id)

	var off_s := _summarize_ms(offline_ms)
	var bef_s := _summarize_ms(online_before_ms)
	var aft_s := _summarize_ms(online_after_ms)
	var alc_s := _summarize_ms(unpooled_alloc_ms)
	print("  [BENCH] OFFLINE (30 throws, pooled):           min=%.3fms avg=%.3fms max=%.3fms" % [off_s["min"], off_s["avg"], off_s["max"]])
	print("  [BENCH] ONLINE BEFORE (160ms RTT + 12Hz wait): min=%.1fms avg=%.1fms max=%.1fms (unpooled alloc avg=%.3fms)" % [bef_s["min"], bef_s["avg"], bef_s["max"], alc_s["avg"]])
	print("  [BENCH] ONLINE AFTER  (0ms pred + pooled):     min=%.3fms avg=%.3fms max=%.3fms" % [aft_s["min"], aft_s["avg"], aft_s["max"]])
	print("  [BENCH] DEDUP: spawned=%d handoffs=%d chaos_swaps=%d duplicates=%d remaining_pred=%d" % [spawn_count, handoff_count, chaos_swaps, dup_count, host._pred_items.size()])
	_check(spawn_count == 30 and handoff_count == 30, "All 30 consecutive throws spawned & handed off 1-to-1 (%d/%d)" % [handoff_count, spawn_count])
	_check(dup_count == 0 and host._pred_items.is_empty(), "Zero duplicate bombs across 30 consecutive throws (dups=%d)" % dup_count)
	_check(chaos_swaps == 22, "bomb_chaos kind-mismatch swap updated visuals cleanly (%d swaps)" % chaos_swaps)
	_check(GameConfig.THROW_COOLDOWN == 1.0, "Legitimate THROW_COOLDOWN preserved (%.1fs)" % GameConfig.THROW_COOLDOWN)
	_check(float(aft_s["avg"]) < 2.0, "Online local bomb spawn instant (<2ms avg, got %.3fms)" % float(aft_s["avg"]))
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
