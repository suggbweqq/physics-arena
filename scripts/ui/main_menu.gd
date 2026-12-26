extends Node3D
## PHYSICS ARENA — Animated Main Menu with Live 3D Sky Islands Showcase

var _camera: PartyCamera
var _map_builder: MapBuilder
var _collision: ArenaCollision
var _demo_models: Array[CharacterModel] = []
var _t: float = 0.0
var _status_lbl: Label
var _join_dialog: PanelContainer
var _code_input: LineEdit
var _create_dialog: PanelContainer
var _selected_map: String = "sky_islands"
var _selected_mode: String = "lps"
var _selected_bomb_rain: bool = false
var _public_chk: CheckButton
var _rain_chk: CheckButton
var _sel_summary_lbl: Label
var _dlg_map_btns: Dictionary = {}
var _dlg_mode_btns: Dictionary = {}

func _ready() -> void:
	_selected_map = str(SaveSystem.data.get("sandbox_map", "sky_islands"))
	_selected_mode = str(SaveSystem.data.get("sandbox_mode", "lps"))
	_selected_bomb_rain = bool(SaveSystem.data.get("sandbox_bomb_rain", false))
	NetworkManager.is_offline_sandbox = false
	_build_3d_backdrop()
	_build_ui()
	NetworkManager.connection_state_changed.connect(_on_conn_changed)
	NetworkManager.room_state_updated.connect(_on_room_joined)
	NetworkManager.room_error.connect(_on_room_error)

func _build_3d_backdrop() -> void:
	var we := WorldEnvironment.new()
	add_child(we)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	_camera = PartyCamera.new()
	_camera.focus_mode = "orbit"
	_camera.current = true
	add_child(_camera)
	_collision = ArenaCollision.new()
	_collision.setup("sky_islands")
	_map_builder = MapBuilder.new()
	add_child(_map_builder)
	_map_builder.build_map("sky_islands", _collision, we, sun)

	# Showcase 4 bouncy hero models cheering on the island
	for i in range(4):
		var c: Dictionary = CharacterDB.CHARACTERS[i % CharacterDB.CHARACTERS.size()]
		var m := CharacterModel.new()
		m.build(c["id"], i % 3, c["default_acc"], GameConfig.PLAYER_RING_COLORS[i], "", false)
		var ang := i * TAU / 4.0 + 0.5
		m.position = Vector3(cos(ang) * 4.2, 0.72 if i == 0 else 0.0, sin(ang) * 4.2)
		m.rotation.y = -ang + PI * 0.5
		add_child(m)
		_demo_models.append(m)

func _build_ui() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.add_child(root)

	# Top bar: player badge + level
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 20; top.offset_right = -20; top.offset_top = 14; top.offset_bottom = 66
	root.add_child(top)

	var prof_pill := PanelContainer.new()
	prof_pill.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.COL_NAVY, 14, UITheme.COL_GOLD, 2))
	var pl_lbl := UITheme.make_label("%s  •  LV %d" % [str(SaveSystem.data.get("player_name", "Brawler")), int(SaveSystem.data.get("level", 1))], 18, Color.WHITE, 3)
	prof_pill.add_child(pl_lbl)
	top.add_child(prof_pill)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	var ver_lbl := UITheme.make_label("v%s  •  REAL ONLINE WEBSOCKET" % GameConfig.GAME_VERSION, 13, Color(0.88, 0.96, 1.0), 3)
	top.add_child(ver_lbl)

	# Left sleek frosted hero card + primary online CTAs
	var hero_card := PanelContainer.new()
	hero_card.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.06, 0.10, 0.22, 0.72), 26, Color(1, 1, 1, 0.24), 2))
	hero_card.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	hero_card.offset_left = 28; hero_card.offset_right = 466
	hero_card.offset_top = -196; hero_card.offset_bottom = 204
	root.add_child(hero_card)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 12)
	hero_card.add_child(left)

	left.add_child(UITheme.make_label("PHYSICS ARENA", 52, UITheme.COL_GOLD, 9))
	left.add_child(UITheme.make_label("Online 3D Party Brawler (2–10 Players)", 18, Color.WHITE, 4))

	var btn_quick := Button.new()
	btn_quick.text = "⚡ QUICK MATCH ONLINE"
	btn_quick.custom_minimum_size = Vector2(360, 58)
	UITheme.style_button(btn_quick, UITheme.COL_ORANGE, 18, 22)
	btn_quick.pressed.connect(_on_quick_match)
	left.add_child(btn_quick)

	var row_room := HBoxContainer.new()
	row_room.add_theme_constant_override("separation", 10)
	var btn_create := Button.new()
	btn_create.text = "CREATE ROOM"
	btn_create.custom_minimum_size = Vector2(175, 50)
	UITheme.style_button(btn_create, UITheme.COL_GREEN, 16, 18)
	btn_create.pressed.connect(func(): _create_dialog.visible = true)
	row_room.add_child(btn_create)

	var btn_join := Button.new()
	btn_join.text = "JOIN CODE"
	btn_join.custom_minimum_size = Vector2(175, 50)
	UITheme.style_button(btn_join, UITheme.COL_CYAN, 16, 18)
	btn_join.pressed.connect(func(): _join_dialog.visible = true)
	row_room.add_child(btn_join)
	left.add_child(row_room)

	_status_lbl = UITheme.make_label("Server: Ready", 14, Color(0.86, 0.98, 1.0), 3)
	left.add_child(_status_lbl)

	# Bottom navigation dock
	var dock := HBoxContainer.new()
	dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	dock.offset_left = 28; dock.offset_right = -28
	dock.offset_top = -76; dock.offset_bottom = -18
	dock.alignment = BoxContainer.ALIGNMENT_END
	dock.add_theme_constant_override("separation", 12)
	root.add_child(dock)

	var btn_practice := Button.new()
	btn_practice.text = "PRACTICE SETUP"
	btn_practice.custom_minimum_size = Vector2(168, 48)
	UITheme.style_button(btn_practice, Color(0.32, 0.42, 0.62), 14, 16)
	btn_practice.pressed.connect(func(): _refresh_create_dialog(); _create_dialog.visible = true)
	dock.add_child(btn_practice)

	var btn_maps := Button.new()
	btn_maps.text = "MAPS (10)"
	btn_maps.custom_minimum_size = Vector2(132, 48)
	UITheme.style_button(btn_maps, UITheme.COL_GREEN, 14, 16)
	btn_maps.pressed.connect(func(): _refresh_create_dialog(); _create_dialog.visible = true)
	dock.add_child(btn_maps)

	var btn_chars := Button.new()
	btn_chars.text = "CHARACTERS"
	btn_chars.custom_minimum_size = Vector2(158, 48)
	UITheme.style_button(btn_chars, UITheme.COL_PURPLE, 14, 17)
	btn_chars.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main/character_select.tscn"))
	dock.add_child(btn_chars)

	var btn_prof := Button.new()
	btn_prof.text = "PROFILE"
	btn_prof.custom_minimum_size = Vector2(130, 48)
	UITheme.style_button(btn_prof, UITheme.COL_PINK, 14, 17)
	btn_prof.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main/profile_menu.tscn"))
	dock.add_child(btn_prof)

	var btn_set := Button.new()
	btn_set.text = "SETTINGS"
	btn_set.custom_minimum_size = Vector2(136, 48)
	UITheme.style_button(btn_set, Color(0.24, 0.30, 0.46), 14, 17)
	btn_set.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main/settings_menu.tscn"))
	dock.add_child(btn_set)

	_build_join_dialog(root)
	_build_create_dialog(root)

func _build_join_dialog(root: Control) -> void:
	_join_dialog = PanelContainer.new()
	_join_dialog.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.COL_NAVY, 22, UITheme.COL_CYAN, 3))
	_join_dialog.set_anchors_preset(Control.PRESET_CENTER)
	_join_dialog.offset_left = -210; _join_dialog.offset_right = 210
	_join_dialog.offset_top = -120; _join_dialog.offset_bottom = 120
	_join_dialog.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.add_child(UITheme.make_label("JOIN ROOM BY CODE", 24, UITheme.COL_GOLD, 4))
	_code_input = UITheme.make_line_edit("6-char room code (e.g. AB12CD)")
	_code_input.max_length = 8
	v.add_child(_code_input)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var ok := Button.new(); ok.text = "JOIN"; ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(ok, UITheme.COL_GREEN, 14, 18)
	ok.pressed.connect(_on_join_submit)
	var cancel := Button.new(); cancel.text = "CANCEL"; cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(cancel, Color(0.36, 0.38, 0.48), 14, 18)
	cancel.pressed.connect(func(): _join_dialog.visible = false)
	row.add_child(ok); row.add_child(cancel)
	v.add_child(row)
	_join_dialog.add_child(v)
	root.add_child(_join_dialog)

func _build_create_dialog(root: Control) -> void:
	_create_dialog = PanelContainer.new()
	_create_dialog.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.COL_NAVY, 22, UITheme.COL_GREEN, 3))
	_create_dialog.set_anchors_preset(Control.PRESET_CENTER)
	_create_dialog.offset_left = -335; _create_dialog.offset_right = 335
	_create_dialog.offset_top = -246; _create_dialog.offset_bottom = 246
	_create_dialog.visible = false
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	v.add_child(UITheme.make_label("MATCH SETUP (ONLINE & PRACTICE)", 22, UITheme.COL_GOLD, 4))
	_sel_summary_lbl = UITheme.make_label("", 13, UITheme.COL_CYAN, 2)
	v.add_child(_sel_summary_lbl)

	v.add_child(UITheme.make_label("Map (AUTO or Choose Manually):", 14, Color(0.85, 0.92, 1.0), 2))
	var auto_mb := Button.new(); auto_mb.text = "🎲 AUTO MAP (RANDOM EVERY MATCH)"
	UITheme.style_button(auto_mb, UITheme.COL_GOLD, 10, 12)
	auto_mb.pressed.connect(func(): _selected_map = "auto"; _refresh_create_dialog())
	v.add_child(auto_mb)
	_dlg_map_btns["auto"] = auto_mb
	var map_row := GridContainer.new(); map_row.columns = 5
	map_row.add_theme_constant_override("h_separation", 5); map_row.add_theme_constant_override("v_separation", 5)
	for m in MapDB.MAPS:
		var mb := Button.new(); mb.text = m["name"].to_upper(); mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var mid: String = m["id"]
		UITheme.style_button(mb, m["accent"], 9, 10)
		mb.pressed.connect(func(): _selected_map = mid; _refresh_create_dialog())
		map_row.add_child(mb)
		_dlg_map_btns[mid] = mb
	v.add_child(map_row)

	v.add_child(UITheme.make_label("Mode (8 Modes):", 14, Color(0.85, 0.92, 1.0), 2))
	var mode_row := GridContainer.new(); mode_row.columns = 4
	mode_row.add_theme_constant_override("h_separation", 5); mode_row.add_theme_constant_override("v_separation", 5)
	for md in ModeDB.MODES:
		var mdb := Button.new(); mdb.text = md["short_name"]; mdb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var mdid: String = md["id"]
		UITheme.style_button(mdb, md["color"], 9, 10)
		mode_row.add_child(mdb)
		mdb.pressed.connect(func(): _selected_mode = mdid; _refresh_create_dialog())
		_dlg_mode_btns[mdid] = mdb
	v.add_child(mode_row)

	var opt_row := HBoxContainer.new(); opt_row.add_theme_constant_override("separation", 18)
	_rain_chk = CheckButton.new()
	_rain_chk.text = "Sky Bomb Rain (OFF by default)"
	_rain_chk.button_pressed = _selected_bomb_rain
	_rain_chk.toggled.connect(func(on): _selected_bomb_rain = on; _refresh_create_dialog())
	opt_row.add_child(_rain_chk)

	_public_chk = CheckButton.new()
	_public_chk.text = "Public Room"
	_public_chk.button_pressed = true
	opt_row.add_child(_public_chk)
	v.add_child(opt_row)

	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 10)
	var ok := Button.new(); ok.text = "CREATE ONLINE"; ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(ok, UITheme.COL_GREEN, 14, 16)
	ok.pressed.connect(_on_create_submit)
	var prac := Button.new(); prac.text = "START PRACTICE"; prac.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(prac, UITheme.COL_ORANGE, 14, 16)
	prac.pressed.connect(func():
		SaveSystem.data["sandbox_map"] = _selected_map
		SaveSystem.data["sandbox_mode"] = _selected_mode
		SaveSystem.data["sandbox_bomb_rain"] = _selected_bomb_rain
		SaveSystem.save()
		_create_dialog.visible = false
		_on_practice()
	)
	var cancel := Button.new(); cancel.text = "CLOSE"; cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.style_button(cancel, Color(0.36, 0.38, 0.48), 14, 16)
	cancel.pressed.connect(func(): _create_dialog.visible = false)
	row.add_child(ok); row.add_child(prac); row.add_child(cancel)
	v.add_child(row)
	_create_dialog.add_child(v)
	root.add_child(_create_dialog)
	_refresh_create_dialog()

func _refresh_create_dialog() -> void:
	if not _sel_summary_lbl: return
	var map_name: String = "AUTO (Random)" if _selected_map == "auto" else str(MapDB.get_map(_selected_map)["name"])
	var md := ModeDB.get_mode(_selected_mode)
	_sel_summary_lbl.text = "Selected: %s  •  %s  •  Sky Bomb Rain: %s" % [map_name, md["short_name"], "ON" if _selected_bomb_rain else "OFF"]
	for k in _dlg_map_btns.keys():
		_dlg_map_btns[k].modulate = Color(1, 1, 1) if k == _selected_map else Color(0.62, 0.66, 0.74)
	for k in _dlg_mode_btns.keys():
		_dlg_mode_btns[k].modulate = Color(1, 1, 1) if k == _selected_mode else Color(0.62, 0.66, 0.74)
	if _rain_chk:
		_rain_chk.set_pressed_no_signal(_selected_bomb_rain)

func _on_quick_match() -> void:
	var url := str(SaveSystem.data.get("server_url", GameConfig.DEFAULT_SERVER_URL))
	NetworkManager.connect_to_server(url, func():
		NetworkManager.req_quick_match.rpc_id(1, NetworkManager.build_profile())
	)

func _on_create_submit() -> void:
	_create_dialog.visible = false
	var url := str(SaveSystem.data.get("server_url", GameConfig.DEFAULT_SERVER_URL))
	var pub := _public_chk.button_pressed
	var mp := _selected_map
	var md := _selected_mode
	var br := _selected_bomb_rain
	NetworkManager.connect_to_server(url, func():
		NetworkManager.req_create_room.rpc_id(1, NetworkManager.build_profile(), pub, mp, md, br)
	)

func _on_join_submit() -> void:
	var code := _code_input.text.strip_edges().to_upper()
	if code.length() < 4:
		_status_lbl.text = "Enter a valid room code."
		return
	_join_dialog.visible = false
	var url := str(SaveSystem.data.get("server_url", GameConfig.DEFAULT_SERVER_URL))
	NetworkManager.connect_to_server(url, func():
		NetworkManager.req_join_room.rpc_id(1, code, NetworkManager.build_profile())
	)

func _on_practice() -> void:
	NetworkManager.is_offline_sandbox = true
	get_tree().change_scene_to_file("res://scenes/game/match_scene.tscn")

func _on_conn_changed(_state: String, detail: String) -> void:
	if _status_lbl:
		_status_lbl.text = detail

func _on_room_error(msg: String) -> void:
	if _status_lbl:
		_status_lbl.text = "⚠ " + msg

func _on_room_joined(_state: Dictionary) -> void:
	get_tree().change_scene_to_file("res://scenes/main/online_lobby.tscn")

func _process(dt: float) -> void:
	_t += dt
	_map_builder.update_visuals(_collision, _t, dt)
	_camera.update_camera(Vector3.ZERO, dt)
	for m in _demo_models:
		m.play_victory_dance(dt * 0.8)
