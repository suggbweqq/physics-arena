class_name ArenaCollision
extends RefCounted
## Pure-math shared arena collision & dynamic element evaluator.
## Guarantees 100% identical geometry between the headless server & Android clients.

var map_data: Dictionary = {}
var platforms: Array = []
var moving_platforms: Array = []
var jump_pads: Array = []
var bumpers: Array = []
var wind_zones: Array = []
var kill_y: float = -6.0
var gravity_mult: float = 1.0

func setup(map_id: String) -> void:
	map_data = MapDB.get_map(map_id)
	platforms = map_data.get("platforms", [])
	moving_platforms = map_data.get("moving_platforms", [])
	jump_pads = map_data.get("jump_pads", [])
	bumpers = map_data.get("bumpers", [])
	wind_zones = map_data.get("wind_zones", [])
	kill_y = float(map_data.get("kill_y", -6.0))
	gravity_mult = float(map_data.get("gravity_mult", 1.0))

func get_moving_platform_pos(mp: Dictionary, t: float) -> Vector3:
	var base: Vector3 = mp["base"]
	var amp: Vector3 = mp["amp"]
	var speed: float = float(mp["speed"])
	var phase: float = float(mp["phase"])
	return base + amp * sin(t * speed + phase)

func get_moving_platform_vel(mp: Dictionary, t: float) -> Vector3:
	var amp: Vector3 = mp["amp"]
	var speed: float = float(mp["speed"])
	var phase: float = float(mp["phase"])
	return amp * (speed * cos(t * speed + phase))

func get_bumper_pos(b: Dictionary, t: float) -> Vector3:
	var orbit_r: float = float(b.get("orbit_r", 0.0))
	if orbit_r <= 0.01:
		return b["pos"]
	var center: Vector3 = b["orbit_center"]
	var ang: float = t * float(b["orbit_speed"]) + float(b["phase"])
	return center + Vector3(cos(ang) * orbit_r, 0.0, sin(ang) * orbit_r)

func get_spawn(slot: int) -> Vector3:
	var spawns: Array = map_data.get("spawns", [Vector3(0, 2, 0)])
	return spawns[posmod(slot, spawns.size())]

## Evaluates support/collision for a sphere-bottom cylinder entity (player or throwable).
## Returns { pos, vel, grounded, platform_vel, friction, jumped_pad, hit_bumper, wind_force }
func resolve_body(pos: Vector3, vel: Vector3, radius: float, height: float, t: float, dt: float, is_player: bool = true) -> Dictionary:
	var p := pos
	var v := vel
	var grounded := false
	var plat_vel := Vector3.ZERO
	var friction := float(map_data.get("default_friction", 1.0))
	var hit_pad := false
	var hit_bumper := false
	var wind_force := Vector3.ZERO

	# 1. Static platforms
	for plat in platforms:
		var res := _collide_static(p, v, radius, height, plat, is_player)
		p = res["pos"]
		v = res["vel"]
		if res["grounded"]:
			grounded = true
			friction = float(plat.get("friction", friction))

	# 2. Moving platforms (carry player horizontally & vertically!)
	for mp in moving_platforms:
		var mp_pos := get_moving_platform_pos(mp, t)
		var mp_vel := get_moving_platform_vel(mp, t)
		var mp_box := {
			"shape": "box",
			"pos": mp_pos,
			"size": mp["size"],
			"friction": 1.0,
		}
		var res := _collide_static(p, v, radius, height, mp_box, is_player)
		p = res["pos"]
		v = res["vel"]
		if res["grounded"]:
			grounded = true
			plat_vel = mp_vel
			p += Vector3(mp_vel.x, 0.0, mp_vel.z) * dt

	# 3. Jump pads
	for pad in jump_pads:
		var pad_pos: Vector3 = pad["pos"]
		var pr: float = float(pad["radius"])
		var dx := p.x - pad_pos.x
		var dz := p.z - pad_pos.z
		if (dx * dx + dz * dz) <= (pr + radius * 0.5) * (pr + radius * 0.5) and absf(p.y - pad_pos.y) < 0.75:
			var boost: float = float(pad["boost_y"])
			if v.y < boost * 0.85:
				v.y = boost
				grounded = false
				hit_pad = true

	# 4. Bumpers (static & orbiting donut bumpers)
	for b in bumpers:
		var bp := get_bumper_pos(b, t)
		var br: float = float(b["radius"])
		var dy := (p.y + height * 0.45) - bp.y
		if absf(dy) < br + height * 0.55:
			var diff := Vector3(p.x - bp.x, 0.0, p.z - bp.z)
			var dist := diff.length()
			var min_d := br + radius
			if dist < min_d:
				var dir := diff.normalized() if dist > 0.001 else Vector3(1, 0, 0)
				p.x = bp.x + dir.x * (min_d + 0.05)
				p.z = bp.z + dir.z * (min_d + 0.05)
				var force: float = float(b["force"])
				v.x = dir.x * force
				v.z = dir.z * force
				v.y = maxf(v.y, 7.5)
				grounded = false
				hit_bumper = true

	# 5. Wind zones
	for wz in wind_zones:
		var wp: Vector3 = wz["pos"]
		var wr: float = float(wz["radius"])
		if p.distance_to(wp) <= wr:
			wind_force += wz["force"]

	return {
		"pos": p,
		"vel": v,
		"grounded": grounded,
		"platform_vel": plat_vel,
		"friction": friction,
		"hit_pad": hit_pad,
		"hit_bumper": hit_bumper,
		"wind_force": wind_force,
	}

func _collide_static(p: Vector3, v: Vector3, r: float, h: float, plat: Dictionary, is_player: bool) -> Dictionary:
	var grounded := false
	var shape: String = plat["shape"]
	var cp: Vector3 = plat["pos"]

	if shape == "cylinder":
		var cr: float = float(plat["radius"])
		var ch: float = float(plat["height"])
		var top_y := cp.y + ch * 0.5
		var bot_y := cp.y - ch * 0.5
		if p.y + h <= bot_y or p.y > top_y + 0.55:
			return {"pos": p, "vel": v, "grounded": false}
		var dx := p.x - cp.x
		var dz := p.z - cp.z
		var dist := sqrt(dx * dx + dz * dz)
		var eff_r := cr + r * 0.45
		if dist <= eff_r:
			# Step up / landing on top surface
			if v.y <= 0.6 and p.y >= top_y - (GameConfig.MAX_STEP_UP if is_player else 0.45):
				p.y = top_y
				if is_player:
					v.y = 0.0
				grounded = true
			elif dist < cr + r and p.y < top_y - 0.15:
				# Side push-out
				var nx := dx / dist if dist > 0.001 else 1.0
				var nz := dz / dist if dist > 0.001 else 0.0
				p.x = cp.x + nx * (cr + r)
				p.z = cp.z + nz * (cr + r)
				var vn := v.x * nx + v.z * nz
				if vn < 0.0:
					v.x -= vn * nx * 1.15
					v.z -= vn * nz * 1.15
	else:
		var sz: Vector3 = plat["size"]
		var hx := sz.x * 0.5
		var hy := sz.y * 0.5
		var hz := sz.z * 0.5
		var top_y := cp.y + hy
		var bot_y := cp.y - hy
		if p.y + h <= bot_y or p.y > top_y + 0.55:
			return {"pos": p, "vel": v, "grounded": false}
		var dx := p.x - cp.x
		var dz := p.z - cp.z
		var pad := r * 0.45
		if absf(dx) <= hx + pad and absf(dz) <= hz + pad:
			if v.y <= 0.6 and p.y >= top_y - (GameConfig.MAX_STEP_UP if is_player else 0.45):
				p.y = top_y
				if is_player:
					v.y = 0.0
				grounded = true
			elif absf(dx) <= hx + r and absf(dz) <= hz + r and p.y < top_y - 0.15:
				var pen_x := (hx + r) - absf(dx)
				var pen_z := (hz + r) - absf(dz)
				if pen_x < pen_z:
					var sx := 1.0 if dx >= 0.0 else -1.0
					p.x = cp.x + sx * (hx + r)
					if v.x * sx < 0.0:
						v.x = -v.x * 0.2
				else:
					var sz_s := 1.0 if dz >= 0.0 else -1.0
					p.z = cp.z + sz_s * (hz + r)
					if v.z * sz_s < 0.0:
						v.z = -v.z * 0.2

	return {"pos": p, "vel": v, "grounded": grounded}
