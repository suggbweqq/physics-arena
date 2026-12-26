class_name ThrowableItem
extends RefCounted
## Pure physics simulation item shared between server & client (Zero desync!)
## Types: "bomb", "bounce", "sticky", "freeze", "bumper"

var id: int = 0
var kind: String = "bomb"
var owner_id: int = 0
var pos: Vector3 = Vector3.ZERO
var vel: Vector3 = Vector3.ZERO
var fuse: float = 2.4
var radius: float = 0.42
var bounce: float = 0.28
var ground_drag: float = 11.5
var stuck: bool = false
var exploded: bool = false
var blast_radius: float = 4.6
var blast_impulse: float = 21.0

func setup(p_id: int, p_kind: String, p_owner: int, p_pos: Vector3, p_vel: Vector3) -> void:
	id = p_id
	kind = p_kind
	owner_id = p_owner
	pos = p_pos
	vel = p_vel
	stuck = false
	exploded = false
	match p_kind:
		"bounce":
			fuse = 2.2
			bounce = 0.62
			ground_drag = 3.2
			blast_radius = 4.4
			blast_impulse = 21.5
		"sticky":
			fuse = 1.65
			bounce = 0.0
			ground_drag = 20.0
			blast_radius = 4.8
			blast_impulse = 22.5
		"freeze":
			fuse = 1.55
			bounce = 0.28
			ground_drag = 5.2
			blast_radius = 5.4
			blast_impulse = 11.0
		"bumper":
			fuse = 5.5
			bounce = 0.2
			ground_drag = 12.0
			blast_radius = 2.6
			blast_impulse = 19.0
		"ball":
			# Giant bouncy physics soccer ball (never detonates!)
			radius = 1.25
			fuse = 9999.0
			bounce = 0.72
			ground_drag = 1.55
			blast_radius = 0.0
			blast_impulse = 0.0
		_:
			fuse = 2.0
			bounce = 0.36
			ground_drag = 4.6
			blast_radius = 4.6
			blast_impulse = 21.0

## Steps physics; returns true when item explodes/expires this tick
func step(collision: ArenaCollision, match_time: float, dt: float) -> bool:
	if exploded:
		return false
	if kind != "ball":
		fuse -= dt
	if kind == "bumper":
		# Stationary defensive shock bumper dropped by Engineer
		vel.y -= GameConfig.GRAVITY * collision.gravity_mult * dt
		pos += vel * dt
		var rb := collision.resolve_body(pos, vel, 0.72, 0.9, match_time, dt, false)
		pos = rb["pos"]
		vel = rb["vel"]
		if rb["grounded"]:
			vel.y = 0.0
			vel.x *= maxf(0.0, 1.0 - 10.0 * dt)
			vel.z *= maxf(0.0, 1.0 - 10.0 * dt)
		if fuse <= 0.0 or pos.y < collision.kill_y:
			exploded = true
			return true
		return false

	if not stuck:
		vel.y -= GameConfig.GRAVITY * collision.gravity_mult * dt
		pos += vel * dt
		var res := collision.resolve_body(pos, vel, radius, radius * 2.0, match_time, dt, false)
		pos = res["pos"]
		vel = res["vel"]
		if res["grounded"]:
			if kind == "sticky":
				stuck = true
				vel = Vector3.ZERO
			else:
				if vel.y < -2.2:
					vel.y = -vel.y * bounce
					vel.x *= 0.72 if kind != "ball" else 0.94
					vel.z *= 0.72 if kind != "ball" else 0.94
				else:
					vel.y = 0.0
				# Gentle natural physics roll that smoothly decays instead of dead-stopping
				var damp := maxf(0.0, 1.0 - ground_drag * dt)
				vel.x *= damp
				vel.z *= damp
				if kind != "ball" and Vector2(vel.x, vel.z).length() < 0.26:
					vel.x = 0.0
					vel.z = 0.0

	if kind == "ball":
		if pos.y < collision.kill_y:
			pos = Vector3(0, 3.0, 0)
			vel = Vector3.ZERO
		return false

	if fuse <= 0.0 or pos.y < collision.kill_y:
		exploded = true
		return true
	return false

func to_snapshot() -> Dictionary:
	return {"i": id, "k": kind, "p": pos, "v": vel, "f": fuse, "o": owner_id}
