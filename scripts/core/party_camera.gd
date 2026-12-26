class_name PartyCamera
extends Camera3D
## Polished third-person arena camera with smooth follow, intelligent framing,
## landing response, controlled shake, collision clamp & menu/podium orbit mode.

var target_pos: Vector3 = Vector3.ZERO
var focus_mode: String = "follow" # "follow", "orbit", "podium"
var _orbit_t: float = 0.0
var _shake_amp: float = 0.0
var _land_dip: float = 0.0

func add_shake(amount: float) -> void:
	_shake_amp = minf(1.2, _shake_amp + amount)

func trigger_land_dip(amount := 0.45) -> void:
	_land_dip = minf(0.85, _land_dip + amount)

func update_camera(focus: Vector3, dt: float, alive_center: Vector3 = Vector3.ZERO) -> void:
	_orbit_t += dt
	_shake_amp = maxf(0.0, _shake_amp - dt * 2.8)
	_land_dip = maxf(0.0, _land_dip - dt * 2.2)

	var desired_pos := Vector3(0, 14, 18)
	var look_at_pos := Vector3.ZERO

	if focus_mode == "orbit":
		var ang := _orbit_t * 0.22
		desired_pos = Vector3(cos(ang) * 23.0, 12.5 + sin(_orbit_t * 0.45) * 1.2, sin(ang) * 23.0)
		look_at_pos = Vector3(0, 1.0, 0)
	elif focus_mode == "podium":
		desired_pos = focus + Vector3(sin(_orbit_t * 0.5) * 2.2, 2.8, 7.2)
		look_at_pos = focus + Vector3(0, 1.2, 0)
	else:
		# Intelligent party framing blending local player + arena center
		var dist := clampf(float(SaveSystem.data.get("camera_distance", 14.0)), 10.0, 22.0)
		var blended := focus.lerp(alive_center, 0.22)
		look_at_pos = Vector3(blended.x, maxf(-0.5, blended.y + 1.0), blended.z)
		desired_pos = look_at_pos + Vector3(0, dist * 0.78 - _land_dip, dist * 0.92)
		# Prevent camera dipping below floor/sea
		desired_pos.y = maxf(desired_pos.y, 4.5)

	global_position = global_position.lerp(desired_pos, clampf(5.5 * dt, 0.0, 1.0))

	if _shake_amp > 0.005:
		global_position += Vector3(
			randf_range(-1, 1) * _shake_amp,
			randf_range(-1, 1) * _shake_amp * 0.65,
			randf_range(-1, 1) * _shake_amp * 0.4
		)

	look_at(look_at_pos, Vector3.UP)
