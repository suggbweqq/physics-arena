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
var bounce: float = 0.55
var stuck: bool = false
var exploded: bool = false
var blast_radius: float = 4.6
var blast_impulse: float = 21.5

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
			fuse = 2.6
			bounce = 0.90
			blast_radius = 4.4
			blast_impulse = 22.0
		"sticky":
			fuse = 2.0
			bounce = 0.05
			blast_radius = 4.8
			blast_impulse = 23.0
		"freeze":
			fuse = 1.65
			bounce = 0.4
			blast_radius = 5.4
			blast_impulse = 11.0
		"bumper":
			fuse = 5.5
			bounce = 0.25
			blast_radius = 2.6
			blast_impulse = 19.0
		_:
			fuse = 2.25
			bounce = 0.52
			blast_radius = 4.6
			blast_impulse = 21.5

## Steps physics; returns true when item explodes/expires this tick
func step(collision: ArenaCollision, match_time: float, dt: float) -> bool:
	if exploded:
		return false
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
			vel.x *= maxf(0.0, 1.0 - 8.0 * dt)
			vel.z *= maxf(0.0, 1.0 - 8.0 * dt)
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
				if vel.y < -2.0:
					vel.y = -vel.y * bounce
				else:
					vel.y = 0.0
				vel.x *= maxf(0.0, 1.0 - 2.6 * dt)
				vel.z *= maxf(0.0, 1.0 - 2.6 * dt)

	if fuse <= 0.0 or pos.y < collision.kill_y:
		exploded = true
		return true
	return false

func to_snapshot() -> Dictionary:
	return {"i": id, "k": kind, "p": pos, "f": fuse, "o": owner_id}
