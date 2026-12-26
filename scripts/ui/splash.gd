extends Control

var _t: float = 0.0
var _logo: TextureRect

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.14, 0.30)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.offset_left = -260; v.offset_right = 260
	v.offset_top = -180; v.offset_bottom = 180
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	add_child(v)

	_logo = TextureRect.new()
	if ResourceLoader.exists("res://assets/icons/splash_logo.png"):
		_logo.texture = load("res://assets/icons/splash_logo.png")
	_logo.custom_minimum_size = Vector2(180, 180)
	_logo.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(_logo)

	var title := UITheme.make_label("PHYSICS ARENA", 46, UITheme.COL_GOLD, 8)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)

	var sub := UITheme.make_label("3D ONLINE PARTY BATTLE", 18, UITheme.COL_CYAN, 4)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)

func _process(dt: float) -> void:
	_t += dt
	if _logo:
		var s := 1.0 + sin(_t * 6.0) * 0.04
		_logo.scale = Vector2(s, s)
		_logo.pivot_offset = _logo.size * 0.5
	if _t >= 1.35:
		get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
