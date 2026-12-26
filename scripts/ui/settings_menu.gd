extends Control
## PHYSICS ARENA — Graphics Presets, FPS, Audio, Controls, Camera & Online Server Settings

var _server_input: LineEdit
var _test_lbl: Label
var _http: HTTPRequest
var _preset_btns: Dictionary = {}
var _fps_btns: Dictionary = {}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new(); bg.color = Color(0.08, 0.13, 0.26)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(bg)

	var outer := VBoxContainer.new()
	outer.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer.offset_left = 26; outer.offset_right = -26
	outer.offset_top = 18; outer.offset_bottom = -18
	outer.add_theme_constant_override("separation", 12)
	add_child(outer)

	var top := HBoxContainer.new()
	var back := Button.new(); back.text = "← SAVE & BACK"
	back.custom_minimum_size = Vector2(180, 46)
	UITheme.style_button(back, UITheme.COL_GREEN, 14, 17)
	back.pressed.connect(_save_and_exit)
	top.add_child(back)
	var t := UITheme.make_label("  SETTINGS & SERVER", 30, UITheme.COL_GOLD, 5)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	outer.add_child(top)

	var scroll := ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 14)
	scroll.add_child(v)
	outer.add_child(scroll)

	# Graphics presets
	var gcard := _card(v, "GRAPHICS PRESET (UNIVERSAL ANDROID)", UITheme.COL_CYAN)
	var grow := HBoxContainer.new(); grow.add_theme_constant_override("separation", 10)
	for pr in ["low", "medium", "high", "ultra"]:
		var b := Button.new(); b.text = pr.to_upper()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pname: String = pr
		UITheme.style_button(b, UITheme.COL_GOLD if SaveSystem.data.get("graphics_preset", "medium") == pname else Color(0.24, 0.34, 0.54), 12, 16)
		b.pressed.connect(func():
			SaveSystem.apply_preset(pname)
			_refresh_preset_highlights()
			_test_lbl.text = "Applied %s preset!" % pname.to_upper()
		)
		grow.add_child(b)
		_preset_btns[pname] = b
	gcard.add_child(grow)
	_add_slider(gcard, "Resolution Scale", "resolution_scale", 0.55, 1.0, 0.05)
	_add_slider(gcard, "Camera Distance", "camera_distance", 10.0, 22.0, 1.0)
	var fps_row := HBoxContainer.new(); fps_row.add_theme_constant_override("separation", 8)
	fps_row.add_child(UITheme.make_label("FPS Limit:", 16, Color.WHITE, 2))
	for f in [30, 60, 90, 120]:
		var fb := Button.new(); fb.text = "%d FPS" % f
		var fval: int = f
		UITheme.style_button(fb, UITheme.COL_GOLD if int(SaveSystem.data.get("fps_limit", 60)) == fval else Color(0.24, 0.42, 0.68), 10, 14)
		fb.pressed.connect(func():
			SaveSystem.data["fps_limit"] = fval
			SaveSystem.apply_graphics()
			SaveSystem.save()
			_refresh_preset_highlights()
			_test_lbl.text = "FPS limit set to %d" % fval
		)
		fps_row.add_child(fb)
		_fps_btns[fval] = fb
	gcard.add_child(fps_row)
	v.add_child(gcard)

	# Audio
	var acard := _card(v, "AUDIO", UITheme.COL_ORANGE)
	_add_slider(acard, "Master Volume", "audio_master", 0.0, 1.0, 0.05)
	_add_slider(acard, "Music Volume", "audio_music", 0.0, 1.0, 0.05)
	_add_slider(acard, "SFX Volume", "audio_sfx", 0.0, 1.0, 0.05)
	var mute := CheckButton.new(); mute.text = "Mute All Audio"
	mute.button_pressed = bool(SaveSystem.data.get("audio_muted", false))
	mute.toggled.connect(func(on): SaveSystem.data["audio_muted"] = on; AudioManager.apply_volumes(); SaveSystem.save())
	acard.add_child(mute)
	v.add_child(acard)

	# Mobile Controls
	var ccard := _card(v, "TOUCH CONTROLS", UITheme.COL_PURPLE)
	_add_slider(ccard, "Button & Joystick Size", "control_scale", 0.72, 1.35, 0.05)
	_add_slider(ccard, "Control Opacity", "control_opacity", 0.35, 1.0, 0.05)
	v.add_child(ccard)

	# Server status (automatic connection for normal players; manual URL hidden under Developer/LAN!)
	var scard := _card(v, "ONLINE MULTIPLAYER STATUS", UITheme.COL_GREEN)
	var auto_lbl := UITheme.make_label("Connects automatically to the official Physics Arena cloud server.", 14, Color(0.88, 0.96, 1.0), 2)
	scard.add_child(auto_lbl)
	var s_top_row := HBoxContainer.new(); s_top_row.add_theme_constant_override("separation", 8)
	var ping_btn := Button.new(); ping_btn.text = "CHECK / WAKE SERVER"
	UITheme.style_button(ping_btn, UITheme.COL_GOLD, 10, 14)
	ping_btn.pressed.connect(_check_server_health)
	s_top_row.add_child(ping_btn)
	var dev_toggle := CheckButton.new(); dev_toggle.text = "Developer / LAN Settings"
	s_top_row.add_child(dev_toggle)
	scard.add_child(s_top_row)

	var dev_box := VBoxContainer.new()
	dev_box.add_theme_constant_override("separation", 6)
	dev_box.visible = false
	dev_box.add_child(UITheme.make_label("Custom WebSocket URL (LAN / Testing Only):", 13, Color(0.82, 0.90, 1.0), 2))
	_server_input = UITheme.make_line_edit("wss://your-server.onrender.com/ws", str(SaveSystem.data.get("server_url", GameConfig.DEFAULT_SERVER_URL)))
	dev_box.add_child(_server_input)
	var srow := HBoxContainer.new(); srow.add_theme_constant_override("separation", 8)
	for pr in GameConfig.SERVER_PRESETS:
		var pb := Button.new(); pb.text = pr["label"]
		UITheme.style_button(pb, Color(0.22, 0.38, 0.56), 10, 12)
		var url: String = pr["url"]
		pb.pressed.connect(func(): _server_input.text = url)
		srow.add_child(pb)
	dev_box.add_child(srow)
	scard.add_child(dev_box)
	dev_toggle.toggled.connect(func(on): dev_box.visible = on)

	_test_lbl = UITheme.make_label("Note: Render Free Tier sleeps after ~15 min idle; first wake-up takes ~30–60s.", 13, Color(0.80, 0.90, 1.0), 2)
	scard.add_child(_test_lbl)
	v.add_child(scard)

func _refresh_preset_highlights() -> void:
	var cur_p := str(SaveSystem.data.get("graphics_preset", "medium"))
	for k in _preset_btns.keys():
		UITheme.style_button(_preset_btns[k], UITheme.COL_GOLD if k == cur_p else Color(0.24, 0.34, 0.54), 12, 16)
	var cur_f := int(SaveSystem.data.get("fps_limit", 60))
	for k in _fps_btns.keys():
		UITheme.style_button(_fps_btns[k], UITheme.COL_GOLD if int(k) == cur_f else Color(0.24, 0.42, 0.68), 10, 14)

func _card(parent: Control, title: String, border_col: Color) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.COL_CARD, 16, border_col, 2))
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8)
	v.add_child(UITheme.make_label(title, 18, border_col.lightened(0.2), 3))
	pc.add_child(v)
	parent.add_child(pc)
	return v

func _add_slider(parent: VBoxContainer, label_txt: String, key: String, mn: float, mx: float, step: float) -> void:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 12)
	var l := UITheme.make_label(label_txt, 16, Color.WHITE, 2)
	l.custom_minimum_size = Vector2(220, 0)
	h.add_child(l)
	var sl := HSlider.new()
	sl.min_value = mn; sl.max_value = mx; sl.step = step
	sl.value = float(SaveSystem.data.get(key, mn))
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var val_l := UITheme.make_label("%.2f" % sl.value, 15, UITheme.COL_GOLD, 2)
	val_l.custom_minimum_size = Vector2(58, 0)
	sl.value_changed.connect(func(nv):
		SaveSystem.data[key] = nv
		val_l.text = "%.2f" % nv
		SaveSystem.apply_graphics()
		AudioManager.apply_volumes()
		SaveSystem.settings_changed.emit()
	)
	h.add_child(sl); h.add_child(val_l)
	parent.add_child(h)

func _check_server_health() -> void:
	var url := GameConfig.http_health_url_from_ws(_server_input.text)
	_test_lbl.text = "Checking %s ..." % url
	if _http: _http.queue_free()
	_http = HTTPRequest.new()
	_http.timeout = 25.0
	add_child(_http)
	_http.request_completed.connect(func(res, code, _h, body):
		if res == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300:
			_test_lbl.text = "✓ Server ONLINE (HTTP %d): %s" % [code, body.get_string_from_utf8().substr(0, 90)]
		else:
			_test_lbl.text = "⚠ Server unreachable (code=%d). Verify deployment & URL." % code
	)
	_http.request(url)

func _save_and_exit() -> void:
	SaveSystem.data["server_url"] = _server_input.text.strip_edges()
	SaveSystem.save()
	SaveSystem.apply_graphics()
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_save_and_exit()
