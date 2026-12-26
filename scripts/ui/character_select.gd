extends Node3D
## PHYSICS ARENA — Character Selection & Live 3D Turntable Customizer

var _model: CharacterModel
var _pivot: Node3D
var _name_input: LineEdit
var _char_name_lbl: Label
var _class_lbl: Label
var _ability_lbl: Label
var _cur_char: String
var _cur_col: int
var _cur_acc: String

func _ready() -> void:
	_cur_char = str(SaveSystem.data.get("character_id", "nova_titan"))
	_cur_col = int(SaveSystem.data.get("color_index", 0))
	_cur_acc = str(SaveSystem.data.get("accessory_id", "default"))
	_setup_stage()
	_build_ui()
	_refresh_preview()

func _setup_stage() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.11, 0.16, 0.34)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.85, 1.0)
	env.ambient_light_energy = 0.85
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 38, 0)
	sun.light_energy = 1.4
	add_child(sun)

	var cam := Camera3D.new()
	cam.position = Vector3(-1.3, 1.65, 4.6)
	cam.look_at(Vector3(0.55, 0.9, 0), Vector3.UP)
	cam.current = true
	add_child(cam)

	_pivot = Node3D.new()
	add_child(_pivot)

	var ped := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.25; cm.bottom_radius = 1.45; cm.height = 0.25
	ped.mesh = cm
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.22, 0.36, 0.62)
	pm.emission_enabled = true; pm.emission = Color(0.16, 0.56, 0.92)
	pm.emission_energy_multiplier = 0.28
	ped.material_override = pm
	ped.position = Vector3(0, -0.14, 0)
	_pivot.add_child(ped)

	_model = CharacterModel.new()
	_pivot.add_child(_model)

func _build_ui() -> void:
	var cl := CanvasLayer.new(); add_child(cl)
	var root := Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.add_child(root)

	var back := Button.new(); back.text = "← SAVE & BACK"
	back.position = Vector2(20, 16)
	back.custom_minimum_size = Vector2(180, 48)
	UITheme.style_button(back, UITheme.COL_GREEN, 14, 17)
	back.pressed.connect(_save_and_exit)
	root.add_child(back)

	# Right customization panel
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.COL_CARD, 20, UITheme.COL_PURPLE, 2))
	panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -520; panel.offset_right = -24
	panel.offset_top = 20; panel.offset_bottom = -20
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	root.add_child(panel)

	_char_name_lbl = UITheme.make_label("BUMPER", 32, UITheme.COL_GOLD, 5)
	v.add_child(_char_name_lbl)
	_class_lbl = UITheme.make_label("CLASS: TITAN", 16, UITheme.COL_CYAN, 3)
	v.add_child(_class_lbl)
	_ability_lbl = UITheme.make_label("", 14, Color(0.9, 0.94, 1.0), 2)
	_ability_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_ability_lbl)

	v.add_child(UITheme.make_label("PLAYER NAME:", 14, Color(0.82, 0.9, 1.0), 2))
	_name_input = UITheme.make_line_edit("Your display name", str(SaveSystem.data.get("player_name", "Brawler")))
	_name_input.max_length = 16
	v.add_child(_name_input)

	v.add_child(UITheme.make_label("CHOOSE CHARACTER (12 HEROES):", 14, Color(0.82, 0.9, 1.0), 2))
	var cg := GridContainer.new(); cg.columns = 4
	cg.add_theme_constant_override("h_separation", 6); cg.add_theme_constant_override("v_separation", 6)
	for c in CharacterDB.CHARACTERS:
		var cb := Button.new(); cb.text = c["name"]
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_button(cb, c["body_color"], 10, 13)
		var cid: String = c["id"]
		cb.pressed.connect(func(): _cur_char = cid; _refresh_preview())
		cg.add_child(cb)
	v.add_child(cg)

	v.add_child(UITheme.make_label("COLOR VARIANT:", 14, Color(0.82, 0.9, 1.0), 2))
	var col_row := HBoxContainer.new(); col_row.add_theme_constant_override("separation", 6)
	for i in range(CharacterDB.COLOR_VARIANTS.size()):
		var cv: Dictionary = CharacterDB.COLOR_VARIANTS[i]
		var vb := Button.new(); vb.text = cv["name"]
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_button(vb, cv["tint"].darkened(0.25), 10, 12)
		var idx := i
		vb.pressed.connect(func(): _cur_col = idx; _refresh_preview())
		col_row.add_child(vb)
	v.add_child(col_row)

	v.add_child(UITheme.make_label("ACCESSORY:", 14, Color(0.82, 0.9, 1.0), 2))
	var ag := GridContainer.new(); ag.columns = 4
	ag.add_theme_constant_override("h_separation", 6); ag.add_theme_constant_override("v_separation", 6)
	for a in CharacterDB.ACCESSORIES:
		var ab := Button.new(); ab.text = a["name"]
		ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_button(ab, Color(0.28, 0.36, 0.56), 10, 12)
		var aid: String = a["id"]
		ab.pressed.connect(func(): _cur_acc = aid; _refresh_preview())
		ag.add_child(ab)
	v.add_child(ag)

func _refresh_preview() -> void:
	var c := CharacterDB.get_character(_cur_char)
	var cls := CharacterDB.get_class_info(c["class_id"])
	_char_name_lbl.text = "%s — %s" % [c["name"], c["tagline"]]
	_class_lbl.text = "CLASS: %s  •  ABILITY: %s (%.1fs CD)" % [cls["name"], cls["ability_name"], float(cls["cooldown"])]
	_ability_lbl.text = cls["ability_desc"]
	_model.build(_cur_char, _cur_col, _cur_acc, cls["color"], "", false)

func _process(dt: float) -> void:
	_pivot.rotation.y += dt * 0.85
	_model.play_victory_dance(dt * 0.55)

func _save_and_exit() -> void:
	SaveSystem.data["character_id"] = _cur_char
	SaveSystem.data["color_index"] = _cur_col
	SaveSystem.data["accessory_id"] = _cur_acc
	var nm := _name_input.text.strip_edges().substr(0, 16)
	if nm != "":
		SaveSystem.data["player_name"] = nm
	SaveSystem.save()
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_save_and_exit()
