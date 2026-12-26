class_name PartyCamera
extends Camera3D
## Silky frame-rate-independent third-person arena camera.
## Separates clean smoothed base transform from transient shake so the map NEVER jitters or drifts.

var target_pos: Vector3 = Vector3.ZERO
var focus_mode: String = "follow" # "follow", "orbit", "podium"
var _orbit_t: float = 0.0
var _shake_amp: float = 0.0
var _land_dip: float = 0.0
var _smooth_pos: Vector3 = Vector3(0, 14, 18)
var _smooth_look: Vector3 = Vector3.ZERO
var _initialized: bool = false

func _ready() -> void:
	# Boost OpenGL ES 3.0 mobile depth-buffer precision ~7x to eliminate global Z-fighting/flicker!
	near = 0.35
	far = 160.0

func add_shake(amount: float) -> void:
	# Gentle capped micro-shake only — never violent screen rattle
	_shake_amp = minf(0.28, _shake_amp + amount * 0.35)

func trigger_land_dip(amount := 0.14) -> void:
	_land_dip = minf(0.22, _land_dip + amount * 0.45)

func update_camera(focus: Vector3, dt: float, alive_center: Vector3 = Vector3.ZERO) -> void:
	var cdt := clampf(dt, 0.001, 0.05)
	_orbit_t += cdt
	_shake_amp = maxf(0.0, _shake_amp - cdt * 1.8)
	_land_dip = maxf(0.0, _land_dip - cdt * 1.6)

	var desired_pos := Vector3(0, 14, 18)
	var desired_look := Vector3.ZERO

	if focus_mode == "orbit":
		var ang := _orbit_t * 0.20
		desired_pos = Vector3(cos(ang) * 23.0, 12.2 + sin(_orbit_t * 0.4) * 0.9, sin(ang) * 23.0)
		desired_look = Vector3(0, 1.0, 0)
	elif focus_mode == "podium":
		desired_pos = focus + Vector3(sin(_orbit_t * 0.45) * 2.0, 2.8, 7.2)
		desired_look = focus + Vector3(0, 1.2, 0)
	else:
		var dist := clampf(float(SaveSystem.data.get("camera_distance", 14.0)), 10.0, 22.0)
		# Keep framing anchored gently near local player & arena center without remote snap jerks
		var blended := focus.lerp(Vector3.ZERO, 0.25)
		desired_look = Vector3(blended.x, maxf(-0.4, blended.y * 0.6 + 0.8), blended.z)
		desired_pos = desired_look + Vector3(0, dist * 0.80 - _land_dip, dist * 0.92)
		desired_pos.y = maxf(desired_pos.y, 4.8)

	if not _initialized:
		_smooth_pos = desired_pos
		_smooth_look = desired_look
		_initialized = true
	else:
		# Exponential frame-rate-independent damping (zero jitter at 30/60/90/120 FPS!)
		var alpha := 1.0 - exp(-7.5 * cdt)
		_smooth_pos = _smooth_pos.lerp(desired_pos, alpha)
		_smooth_look = _smooth_look.lerp(desired_look, alpha)

	# Apply transient shake offset strictly on final render transform (NEVER mutates _smooth_pos!)
	var final_pos := _smooth_pos
	if _shake_amp > 0.008:
		final_pos += Vector3(
			sin(_orbit_t * 53.0) * _shake_amp,
			cos(_orbit_t * 47.0) * _shake_amp * 0.6,
			0.0
		)

	global_position = final_pos
	look_at(_smooth_look, Vector3.UP)
