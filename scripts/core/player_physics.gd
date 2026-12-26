class_name PlayerPhysics
extends RefCounted
## Pure authoritative & client-predicted player physics state.
## Handles accel/decel, friction, momentum, variable jump, coyote time, jump buffer,
## functional crouch/slide, knockback, active ragdoll tumble & recovery, and all 5 class abilities.

var peer_id: int = 0
var slot: int = 0
var player_name: String = "Player"
var character_id: String = "nova_titan"
var color_index: int = 0
var accessory_id: String = "none"
var class_id: String = "titan"

var pos: Vector3 = Vector3.ZERO
var vel: Vector3 = Vector3.ZERO
var yaw: float = 0.0
var grounded: bool = false
var was_grounded: bool = false
var surface_friction: float = 1.0

# Dedicated remote interpolation targets (so snapshots NEVER hard-snap pos mid-frame!)
var has_net_target: bool = false
var net_target_pos: Vector3 = Vector3.ZERO
var net_target_vel: Vector3 = Vector3.ZERO
var net_target_yaw: float = 0.0

# Timers & states
var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var slide_timer: float = 0.0
var slide_cd: float = 0.0
var attack_cd: float = 0.0
var attack_anim_timer: float = 0.0
var throw_cd: float = 0.0
var throw_anim_timer: float = 0.0
var ability_cd: float = 0.0
var shield_timer: float = 0.0
var phantom_timer: float = 0.0
var slow_timer: float = 0.0
var ragdoll_timer: float = 0.0
var recovery_timer: float = 0.0
var land_timer: float = 0.0
var hit_flash_timer: float = 0.0

# Match status
var alive: bool = true
var lives: int = 1
var score: int = 0
var kos: int = 0
var respawn_timer: float = 0.0
var last_attacker_id: int = 0
var last_attacker_timer: float = 0.0

# Input snapshot
var in_move: Vector2 = Vector2.ZERO
var in_jump_held: bool = false
var in_jump_pressed: bool = false
var in_slide_pressed: bool = false
var in_attack_pressed: bool = false
var in_throw_pressed: bool = false
var in_ability_pressed: bool = false

func configure(p_peer: int, p_slot: int, p_name: String, p_char_id: String, p_color_idx: int, p_acc: String, spawn: Vector3, p_lives: int) -> void:
	peer_id = p_peer
	slot = p_slot
	player_name = p_name
	character_id = p_char_id
	color_index = p_color_idx
	accessory_id = p_acc
	var ch := CharacterDB.get_character(p_char_id)
	class_id = ch["class_id"]
	pos = spawn
	vel = Vector3.ZERO
	yaw = 0.0
	grounded = false
	was_grounded = false
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	slide_timer = 0.0
	slide_cd = 0.0
	attack_cd = 0.0
	attack_anim_timer = 0.0
	throw_cd = 0.0
	throw_anim_timer = 0.0
	ability_cd = 0.0
	shield_timer = 0.0
	phantom_timer = 0.0
	slow_timer = 0.0
	ragdoll_timer = 0.0
	recovery_timer = 0.0
	land_timer = 0.0
	hit_flash_timer = 0.0
	alive = true
	lives = p_lives
	respawn_timer = 0.0
	last_attacker_id = 0
	last_attacker_timer = 0.0

func respawn_at(spawn: Vector3) -> void:
	pos = spawn
	vel = Vector3.ZERO
	grounded = false
	ragdoll_timer = 0.0
	recovery_timer = 0.35
	slide_timer = 0.0
	slow_timer = 0.0
	shield_timer = 1.6 # brief spawn protection
	alive = true
	respawn_timer = 0.0
	last_attacker_id = 0
	last_attacker_timer = 0.0

func apply_knockback(impulse: Vector3, attacker_id: int = 0, force_ragdoll: bool = false) -> bool:
	if shield_timer > 0.0:
		# Titan barrier absorbs most knockback!
		vel += impulse * 0.16
		return false
	var mult := 0.72 if phantom_timer > 0.0 else 1.0
	vel += impulse * mult
	if impulse.length() >= GameConfig.RAGDOLL_KNOCK_THRESHOLD or force_ragdoll:
		ragdoll_timer = maxf(ragdoll_timer, clampf(0.55 + impulse.length() * 0.032, 0.65, 1.55))
		slide_timer = 0.0
		grounded = false
	hit_flash_timer = 0.22
	if attacker_id != 0 and attacker_id != peer_id:
		last_attacker_id = attacker_id
		last_attacker_timer = 5.0
	return true

## Steps physics deterministically by dt.
## Returns event dictionary: { jumped, landed, slid, attacked, threw, ability, hit_pad, hit_bumper, ko }
func step(collision: ArenaCollision, match_time: float, dt: float) -> Dictionary:
	var ev := {
		"jumped": false,
		"landed": false,
		"slid": false,
		"attacked": false,
		"threw": false,
		"ability": "",
		"hit_pad": false,
		"hit_bumper": false,
		"ko": false,
	}

	if not alive:
		if respawn_timer > 0.0:
			respawn_timer = maxf(0.0, respawn_timer - dt)
		return ev

	# Decay timers
	coyote_timer = maxf(0.0, coyote_timer - dt)
	jump_buffer_timer = maxf(0.0, jump_buffer_timer - dt)
	slide_cd = maxf(0.0, slide_cd - dt)
	attack_cd = maxf(0.0, attack_cd - dt)
	attack_anim_timer = maxf(0.0, attack_anim_timer - dt)
	throw_cd = maxf(0.0, throw_cd - dt)
	throw_anim_timer = maxf(0.0, throw_anim_timer - dt)
	ability_cd = maxf(0.0, ability_cd - dt)
	shield_timer = maxf(0.0, shield_timer - dt)
	phantom_timer = maxf(0.0, phantom_timer - dt)
	slow_timer = maxf(0.0, slow_timer - dt)
	recovery_timer = maxf(0.0, recovery_timer - dt)
	land_timer = maxf(0.0, land_timer - dt)
	hit_flash_timer = maxf(0.0, hit_flash_timer - dt)
	if last_attacker_timer > 0.0:
		last_attacker_timer = maxf(0.0, last_attacker_timer - dt)
		if last_attacker_timer <= 0.0:
			last_attacker_id = 0

	if in_jump_pressed:
		jump_buffer_timer = GameConfig.JUMP_BUFFER_TIME
	in_jump_pressed = false

	# Active ragdoll / tumble phase
	var in_ragdoll := ragdoll_timer > 0.0
	if in_ragdoll:
		ragdoll_timer = maxf(0.0, ragdoll_timer - dt)
		if ragdoll_timer <= 0.0:
			recovery_timer = 0.42
		# Damp tumbling slightly on ground
		if grounded:
			vel.x *= maxf(0.0, 1.0 - 4.2 * dt)
			vel.z *= maxf(0.0, 1.0 - 4.2 * dt)
		else:
			vel.x *= maxf(0.0, 1.0 - 0.6 * dt)
			vel.z *= maxf(0.0, 1.0 - 0.6 * dt)
	else:
		# Responsive movement input
		var move := in_move
		if move.length() > 1.0:
			move = move.normalized()
		var speed_mult := 1.0
		if slow_timer > 0.0:
			speed_mult *= 0.56
		if phantom_timer > 0.0:
			speed_mult *= 1.38

		# Functional Crouch / Slide burst
		if in_slide_pressed and slide_cd <= 0.0 and slide_timer <= 0.0 and grounded:
			slide_timer = GameConfig.SLIDE_DURATION
			slide_cd = GameConfig.SLIDE_COOLDOWN
			var sdir := Vector3(move.x, 0.0, move.y)
			if sdir.length() < 0.15:
				sdir = Vector3(sin(yaw), 0.0, cos(yaw))
			else:
				sdir = sdir.normalized()
			vel.x = sdir.x * GameConfig.SLIDE_SPEED * speed_mult
			vel.z = sdir.z * GameConfig.SLIDE_SPEED * speed_mult
			yaw = atan2(sdir.x, sdir.z)
			ev["slid"] = true
		in_slide_pressed = false

		if slide_timer > 0.0:
			slide_timer = maxf(0.0, slide_timer - dt)
			vel.x *= maxf(0.0, 1.0 - 1.45 * dt)
			vel.z *= maxf(0.0, 1.0 - 1.45 * dt)
		else:
			var target_v := Vector3(move.x, 0.0, move.y) * GameConfig.MOVE_SPEED * speed_mult
			var horiz := Vector3(vel.x, 0.0, vel.z)
			var accel := (GameConfig.GROUND_ACCEL * clampf(surface_friction, 0.28, 1.2)) if grounded else GameConfig.AIR_ACCEL
			var decel := (GameConfig.GROUND_DECEL * clampf(surface_friction, 0.20, 1.2)) if grounded else GameConfig.AIR_DECEL
			if move.length() > 0.08:
				horiz = horiz.move_toward(target_v, accel * dt)
				var target_yaw := atan2(move.x, move.y)
				yaw = lerp_angle(yaw, target_yaw, clampf(14.0 * dt, 0.0, 1.0))
			else:
				horiz = horiz.move_toward(Vector3.ZERO, decel * dt)
			vel.x = horiz.x
			vel.z = horiz.z

		# Jump (coyote time + jump buffer!)
		if jump_buffer_timer > 0.0 and (grounded or coyote_timer > 0.0):
			var j_mult := 1.18 if phantom_timer > 0.0 else 1.0
			vel.y = GameConfig.JUMP_VELOCITY * j_mult
			grounded = false
			coyote_timer = 0.0
			jump_buffer_timer = 0.0
			slide_timer = 0.0
			ev["jumped"] = true

		# Variable jump height cut when player releases jump early
		if not in_jump_held and vel.y > 4.0:
			vel.y *= pow(GameConfig.JUMP_CUT_MULT, dt * 8.5)

		# Attack / Punch
		if in_attack_pressed and attack_cd <= 0.0:
			attack_cd = GameConfig.PUNCH_COOLDOWN
			attack_anim_timer = 0.28
			# Forward lunge feel
			vel.x += sin(yaw) * 3.4
			vel.z += cos(yaw) * 3.4
			ev["attacked"] = true
		in_attack_pressed = false

		# Throw Bomb / Object
		if in_throw_pressed and throw_cd <= 0.0:
			throw_cd = GameConfig.THROW_COOLDOWN
			throw_anim_timer = 0.26
			ev["threw"] = true
		in_throw_pressed = false

		# Class Special Ability
		if in_ability_pressed and ability_cd <= 0.0:
			var cls := CharacterDB.get_class_info(class_id)
			ability_cd = float(cls["cooldown"])
			ev["ability"] = class_id
			match class_id:
				"titan":
					shield_timer = float(cls["duration"])
				"ninja":
					var ddir := Vector3(sin(yaw), 0.0, cos(yaw))
					vel.x = ddir.x * 23.0
					vel.z = ddir.z * 23.0
					vel.y = maxf(vel.y, 4.0)
				"phantom":
					phantom_timer = float(cls["duration"])
		in_ability_pressed = false

	# Gravity
	vel.y -= GameConfig.GRAVITY * collision.gravity_mult * dt
	vel.y = maxf(vel.y, -38.0)

	# Integrate
	pos += vel * dt

	# Resolve shared arena collision
	was_grounded = grounded
	var res := collision.resolve_body(pos, vel, GameConfig.PLAYER_RADIUS, GameConfig.PLAYER_HEIGHT, match_time, dt, true)
	pos = res["pos"]
	vel = res["vel"]
	grounded = res["grounded"]
	if grounded:
		surface_friction = float(res.get("friction", 1.0))

	# Wind force
	var wind: Vector3 = res["wind_force"]
	if wind.length_squared() > 0.01:
		vel += wind * dt

	if grounded:
		coyote_timer = GameConfig.COYOTE_TIME
		if not was_grounded:
			land_timer = 0.16
			ev["landed"] = true
	if res["hit_pad"]:
		ev["hit_pad"] = true
	if res["hit_bumper"]:
		ev["hit_bumper"] = true
		ragdoll_timer = maxf(ragdoll_timer, 0.48)

	# Ring-out / hazard check
	if pos.y < collision.kill_y:
		ev["ko"] = true
		alive = false
		lives = maxi(0, lives - 1)
		vel = Vector3.ZERO
		if lives > 0:
			respawn_timer = 2.0

	return ev

func to_snapshot() -> Dictionary:
	return {
		"id": peer_id,
		"p": pos,
		"v": vel,
		"y": yaw,
		"g": grounded,
		"rg": ragdoll_timer > 0.0,
		"sl": slide_timer > 0.0,
		"sh": shield_timer > 0.0,
		"ph": phantom_timer > 0.0,
		"sw": slow_timer > 0.0,
		"at": attack_anim_timer > 0.0,
		"th": throw_anim_timer > 0.0,
		"al": alive,
		"sc": score,
		"ko": kos,
		"lv": lives,
		"acd": ability_cd,
	}

func apply_snapshot(s: Dictionary, _lerp_pos: float = 0.35) -> void:
	# Store remote snapshot target cleanly without mutating live pos mid-frame
	var target_pos: Vector3 = s["p"]
	if not has_net_target or pos.distance_to(target_pos) > 5.5:
		pos = target_pos
		yaw = float(s["y"])
	has_net_target = true
	net_target_pos = target_pos
	net_target_vel = s["v"]
	net_target_yaw = float(s["y"])
	vel = s["v"]
	grounded = bool(s["g"])
	ragdoll_timer = 0.25 if bool(s["rg"]) else 0.0
	slide_timer = 0.2 if bool(s["sl"]) else 0.0
	shield_timer = 0.2 if bool(s["sh"]) else 0.0
	phantom_timer = 0.2 if bool(s["ph"]) else 0.0
	slow_timer = 0.2 if bool(s["sw"]) else 0.0
	if bool(s["at"]):
		attack_anim_timer = 0.15
	if bool(s["th"]):
		throw_anim_timer = 0.15
	alive = bool(s["al"])
	score = int(s["sc"])
	kos = int(s["ko"])
	lives = int(s["lv"])
	ability_cd = float(s["acd"])

## Frame-rate-independent remote player interpolation (zero teleporting, zero stutter!)
func interpolate_remote(dt: float) -> void:
	if not has_net_target or not alive:
		return
	var cdt := clampf(dt, 0.001, 0.05)
	# Gentle velocity lead clamped safely so players glide seamlessly between 12Hz snapshots
	var lead := Vector3(net_target_vel.x, 0.0, net_target_vel.z) * 0.05
	var goal := net_target_pos + lead
	var alpha := 1.0 - exp(-12.0 * cdt)
	pos = pos.lerp(goal, alpha)
	yaw = lerp_angle(yaw, net_target_yaw, 1.0 - exp(-14.0 * cdt))

## Soft reconciliation for the local predicted player.
## Accounts for normal network RTT lag (~1.5-2.2m at 9.2m/s on 160-220ms ping) so walking
## NEVER triggers backward rubber-band snapping or camera shake!
func apply_local_reconcile(s: Dictionary) -> void:
	var srv_pos: Vector3 = s["p"]
	var srv_alive: bool = bool(s["al"])
	var srv_ragdoll: bool = bool(s["rg"])
	var err: float = pos.distance_to(srv_pos)

	# Teleport / respawn / KO mismatch always snaps immediately
	if srv_alive != alive or err > 6.0:
		pos = srv_pos
		vel = s["v"]
		grounded = bool(s["g"])
	elif srv_ragdoll:
		# Authoritative knockback / explosion hit takes control immediately
		pos = pos.lerp(srv_pos, 0.35)
		vel = s["v"]
		ragdoll_timer = maxf(ragdoll_timer, 0.32)
		grounded = bool(s["g"])
	elif err > 3.2:
		# Gentle drift correction ONLY on genuine large desync (never during normal 160ms walking!)
		pos = pos.lerp(srv_pos, 0.08)

	# Authoritative status & progression
	alive = srv_alive
	score = int(s["sc"])
	kos = int(s["ko"])
	lives = int(s["lv"])
	if bool(s["sw"]):
		slow_timer = maxf(slow_timer, 0.22)
	if bool(s["sh"]):
		shield_timer = maxf(shield_timer, 0.22)
	if bool(s["ph"]):
		phantom_timer = maxf(phantom_timer, 0.22)
	# Keep local predicted ability_cd unless server reports a longer authoritative cooldown
	if float(s["acd"]) > ability_cd + 0.6:
		ability_cd = float(s["acd"])
