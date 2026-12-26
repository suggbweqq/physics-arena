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

	print("=== SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	if _failed == 0:
		print("ALL_PHYSICS_TESTS_PASSED")
		get_tree().quit(0)
	else:
		get_tree().quit(1)
