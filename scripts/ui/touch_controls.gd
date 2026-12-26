class_name TouchControls
extends Control
## Responsive multi-touch landscape mobile controls with real Crouch/Slide,
## adjustable size/opacity, keyboard & gamepad fallback, and safe Android pause reset.

var move_vec: Vector2 = Vector2.ZERO
var jump_held: bool = false
var _jump_queued: bool = false
var _slide_queued: bool = false
var _attack_queued: bool = false
var _throw_queued: bool = false
var last_throw_tap_usec: int = 0
var _ability_queued: bool = false

var _joy_touch_id: int = -1
var _joy_center: Vector2 = Vector2.ZERO
var _joy_knob: Vector2 = Vector2.ZERO
var _joy_radius: float = 78.0
var _joy_base_rect: Rect2

var _btn_rects: Dictionary = {}   # name -> { rect, label, col, touch_id, pressed }
var _ability_cd_ratio: float = 0.0
var _ability_cd_sec: float = 0.0
var _ability_label: String = "SKILL"
var _ui_scale: float = 1.0
var _ui_opacity: float = 0.8

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_apply_settings()
	SaveSystem.settings_changed.connect(_apply_settings)
	_layout_controls()

func _apply_settings() -> void:
	_ui_scale = clampf(float(SaveSystem.data.get("control_scale", 1.0)), 0.72, 1.35)
	_ui_opacity = clampf(float(SaveSystem.data.get("control_opacity", 0.8)), 0.35, 1.0)
	_layout_controls()
	queue_redraw()

func set_ability_info(label_text: String, cd_left: float, cd_max: float) -> void:
	var new_cd := maxf(0.0, cd_left)
	var new_ratio := clampf(new_cd / maxf(0.01, cd_max), 0.0, 1.0)
	# Only redraw 2D touch layer when value actually changed (kills 60fps CanvasItem stutter!)
	if label_text == _ability_label and absf(new_ratio - _ability_cd_ratio) < 0.015 and absf(new_cd - _ability_cd_sec) < 0.12:
		return
	_ability_label = label_text
	_ability_cd_sec = new_cd
	_ability_cd_ratio = new_ratio
	queue_redraw()

func _layout_controls() -> void:
	var sz := get_viewport_rect().size
	if sz.x < 100.0:
		sz = Vector2(1280, 720)
	_joy_radius = 78.0 * _ui_scale
	_joy_center = Vector2(142.0 * _ui_scale, sz.y - 135.0 * _ui_scale)
	_joy_knob = _joy_center
	_joy_base_rect = Rect2(_joy_center - Vector2(_joy_radius * 1.4, _joy_radius * 1.4), Vector2(_joy_radius * 2.8, _joy_radius * 2.8))

	var br := 50.0 * _ui_scale
	var rx := sz.x - 108.0 * _ui_scale
	var by := sz.y - 104.0 * _ui_scale

	_btn_rects = {
		"jump":    {"center": Vector2(rx, by), "r": br * 1.16, "label": "JUMP", "col": Color(0.20, 0.82, 1.0), "tid": -1, "pressed": false},
		"attack":  {"center": Vector2(rx - 122.0 * _ui_scale, by - 26.0 * _ui_scale), "r": br * 0.96, "label": "PUNCH", "col": Color(1.0, 0.38, 0.24), "tid": -1, "pressed": false},
		"throw":   {"center": Vector2(rx - 104.0 * _ui_scale, by - 144.0 * _ui_scale), "r": br * 0.92, "label": "BOMB", "col": Color(1.0, 0.78, 0.16), "tid": -1, "pressed": false},
		"ability": {"center": Vector2(rx + 6.0 * _ui_scale, by - 154.0 * _ui_scale), "r": br * 0.94, "label": _ability_label, "col": Color(0.72, 0.38, 1.0), "tid": -1, "pressed": false},
		"slide":   {"center": Vector2(rx - 224.0 * _ui_scale, by + 10.0 * _ui_scale), "r": br * 0.80, "label": "SLIDE", "col": Color(0.24, 0.88, 0.56), "tid": -1, "pressed": false},
	}

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout_controls()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		reset_inputs()

func reset_inputs() -> void:
	_joy_touch_id = -1
	move_vec = Vector2.ZERO
	jump_held = false
	_jump_queued = false
	_slide_queued = false
	_attack_queued = false
	_throw_queued = false
	_ability_queued = false
	for k in _btn_rects.keys():
		_btn_rects[k]["tid"] = -1
		_btn_rects[k]["pressed"] = false
	queue_redraw()

func consume_inputs() -> Dictionary:
	var kb_move := Vector2(
		Input.get_axis("move_left", "move_right"),
		Input.get_axis("move_forward", "move_back")
	)
	var eff_move := move_vec if move_vec.length() > 0.05 else kb_move
	if eff_move.length() > 1.0:
		eff_move = eff_move.normalized()

	var j_held := jump_held or Input.is_action_pressed("action_jump")
	var j_press := _jump_queued or Input.is_action_just_pressed("action_jump")
	var sl_press := _slide_queued or Input.is_action_just_pressed("action_slide")
	var at_press := _attack_queued or Input.is_action_just_pressed("action_attack")
	var th_kb := Input.is_action_just_pressed("action_throw")
	if th_kb and not _throw_queued:
		last_throw_tap_usec = Time.get_ticks_usec()
	var th_press := _throw_queued or th_kb
	var ab_press := _ability_queued or Input.is_action_just_pressed("action_ability")

	_jump_queued = false
	_slide_queued = false
	_attack_queued = false
	_throw_queued = false
	_ability_queued = false

	return {
		"move": eff_move,
		"jump_held": j_held,
		"jump_pressed": j_press,
		"slide_pressed": sl_press,
		"attack_pressed": at_press,
		"throw_pressed": th_press,
		"ability_pressed": ab_press,
	}

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var te := event as InputEventScreenTouch
		if te.pressed:
			# Guard against duplicate ACTION_DOWN for a pointer already tracked
			if te.index == _joy_touch_id:
				return
			for k_chk in _btn_rects.keys():
				if int(_btn_rects[k_chk]["tid"]) == te.index:
					return
			# Check right-side action buttons first (single trigger per press!)
			var hit_btn := false
			for k in _btn_rects.keys():
				var b: Dictionary = _btn_rects[k]
				if te.position.distance_to(b["center"]) <= float(b["r"]) * 1.18:
					if not bool(b["pressed"]):
						b["tid"] = te.index
						b["pressed"] = true
						_trigger_btn(k)
					hit_btn = true
					break
			# Left half captures joystick
			if not hit_btn and _joy_touch_id == -1 and te.position.x < get_viewport_rect().size.x * 0.48:
				_joy_touch_id = te.index
				_update_joy(te.position)
		else:
			if te.index == _joy_touch_id:
				_joy_touch_id = -1
				move_vec = Vector2.ZERO
				_joy_knob = _joy_center
			for k in _btn_rects.keys():
				var b: Dictionary = _btn_rects[k]
				if int(b["tid"]) == te.index:
					b["tid"] = -1
					b["pressed"] = false
					if k == "jump":
						jump_held = false
		queue_redraw()
	elif event is InputEventScreenDrag:
		var de := event as InputEventScreenDrag
		if de.index == _joy_touch_id:
			_update_joy(de.position)
			queue_redraw()

func _trigger_btn(k: String) -> void:
	match k:
		"jump":
			jump_held = true
			_jump_queued = true
		"attack": _attack_queued = true
		"throw":
			last_throw_tap_usec = Time.get_ticks_usec()
			_throw_queued = true
		"ability": _ability_queued = true
		"slide": _slide_queued = true

func _update_joy(pos: Vector2) -> void:
	var delta := pos - _joy_center
	var d := delta.length()
	if d > _joy_radius:
		delta = delta / d * _joy_radius
	_joy_knob = _joy_center + delta
	var raw := delta / _joy_radius
	move_vec = Vector2.ZERO if raw.length() < 0.14 else raw

func _draw() -> void:
	if not visible:
		return
	# Joystick ring & knob
	var base_col := Color(0.08, 0.12, 0.24, 0.42 * _ui_opacity)
	var rim_col := Color(1, 1, 1, 0.55 * _ui_opacity)
	draw_circle(_joy_center, _joy_radius, base_col)
	draw_arc(_joy_center, _joy_radius, 0, TAU, 32, rim_col, 3.5)
	draw_circle(_joy_knob, _joy_radius * 0.40, Color(0.95, 0.98, 1.0, 0.78 * _ui_opacity))
	draw_arc(_joy_knob, _joy_radius * 0.40, 0, TAU, 24, Color(0.24, 0.80, 1.0, 0.9 * _ui_opacity), 3.0)

	# Action buttons with glossy top shine & crisp shadows
	var font := ThemeDB.fallback_font
	for k in _btn_rects.keys():
		var b: Dictionary = _btn_rects[k]
		var c: Vector2 = b["center"]
		var r: float = float(b["r"])
		var col: Color = b["col"]
		var pr: bool = bool(b["pressed"])
		var er := r * (0.91 if pr else 1.0)
		# Soft shadow beneath button
		draw_circle(c + Vector2(0, 5), er, Color(0.02, 0.04, 0.10, 0.34 * _ui_opacity))
		var fill := col.darkened(0.18) if pr else col
		fill.a = (0.94 if pr else 0.78) * _ui_opacity
		draw_circle(c, er, fill)
		# Subtle glossy highlight arc on top half
		draw_arc(c + Vector2(0, -er * 0.12), er * 0.76, PI * 1.15, PI * 1.85, 16, Color(1, 1, 1, 0.42 * _ui_opacity), 4.0)
		draw_arc(c, er, 0, TAU, 28, Color(1, 1, 1, 0.88 * _ui_opacity), 3.4)
		if pr:
			draw_arc(c, er + 6.0, 0, TAU, 28, Color(1, 1, 1, 0.55), 2.5)

		var lbl: String = _ability_label if k == "ability" else str(b["label"])
		if k == "ability" and _ability_cd_ratio > 0.01:
			draw_circle(c, er * 0.96, Color(0.05, 0.06, 0.12, 0.65))
			draw_arc(c, er * 0.88, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - _ability_cd_ratio), 24, Color(1.0, 0.88, 0.28, 0.95), 5.2)
			lbl = "%.0f" % ceilf(_ability_cd_sec)

		var fsize := int((12 if lbl.length() >= 7 else 14) * _ui_scale)
		var ts := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		draw_string(font, c + Vector2(-ts.x * 0.5, ts.y * 0.32), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(1, 1, 1, minf(1.0, _ui_opacity + 0.22)))
