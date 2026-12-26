extends Control
## PHYSICS ARENA — Real Online Room Lobby (2–10 Players, Ready, Map/Mode Pickers, Countdown)

var _code_lbl: Label
var _status_lbl: Label
var _players_grid: GridContainer
var _map_info_lbl: Label
var _mode_info_lbl: Label
var _ready_btn: Button
var _start_btn: Button
var _map_btns: Dictionary = {}
var _mode_btns: Dictionary = {}
var _rain_toggle_btn: Button
var _countdown_lbl: Label

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.14, 0.28)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 24; root.offset_right = -24
	root.offset_top = 16; root.offset_bottom = -16
	root.add_theme_constant_override("separation", 12)
	add_child(root)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	var leave := Button.new(); leave.text = "← LEAVE"
	leave.custom_minimum_size = Vector2(124, 46)
	UITheme.style_button(leave, UITheme.COL_RED, 14, 17)
	leave.pressed.connect(_on_leave)
	header.add_child(leave)

	var code_box := PanelContainer.new()
	code_box.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.COL_NAVY, 14, UITheme.COL_GOLD, 2))
	var ch := HBoxContainer.new(); ch.add_theme_constant_override("separation", 10)
	_code_lbl = UITheme.make_label("ROOM: ------", 24, UITheme.COL_GOLD, 4)
	ch.add_child(_code_lbl)
	var copy_btn := Button.new(); copy_btn.text = "COPY"
	UITheme.style_button(copy_btn, UITheme.COL_CYAN, 10, 14)
	copy_btn.pressed.connect(func():
		DisplayServer.clipboard_set(str(NetworkManager.current_room.get("code", "")))
		_status_lbl.text = "Room code copied!"
	)
	ch.add_child(copy_btn)
	code_box.add_child(ch)
	header.add_child(code_box)

	_status_lbl = UITheme.make_label("Waiting for players...", 16, Color(0.85, 0.96, 1.0), 3)
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_status_lbl)

	_countdown_lbl = UITheme.make_label("", 32, UITheme.COL_GOLD, 6)
	header.add_child(_countdown_lbl)
	root.add_child(header)

	# Middle split: player slots (left) + map/mode selectors (right)
	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 16)
	root.add_child(mid)

	var slots_panel := PanelContainer.new()
	slots_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slots_panel.size_flags_stretch_ratio = 1.4
	slots_panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.COL_CARD, 18, Color(1, 1, 1, 0.16), 2))
	var sv := VBoxContainer.new(); sv.add_theme_constant_override("separation", 8)
	sv.add_child(UITheme.make_label("PLAYERS (2–10)", 18, UITheme.COL_CYAN, 3))
	_players_grid = GridContainer.new()
	_players_grid.columns = 2
	_players_grid.add_theme_constant_override("h_separation", 10)
	_players_grid.add_theme_constant_override("v_separation", 8)
	_players_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(_players_grid)
	slots_panel.add_child(sv)
	mid.add_child(slots_panel)

	var cfg_panel := PanelContainer.new()
	cfg_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cfg_panel.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.COL_CARD, 18, Color(1, 1, 1, 0.16), 2))
	var cfg_scroll := ScrollContainer.new()
	cfg_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var cv := VBoxContainer.new(); cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cv.add_theme_constant_override("separation", 8)
	cv.add_child(UITheme.make_label("MAP SELECTION (AUTO OR 10 MAPS)", 16, UITheme.COL_GOLD, 3))
	var auto_b := Button.new(); auto_b.text = "🎲 AUTO MAP (RANDOM)"
	UITheme.style_button(auto_b, UITheme.COL_GOLD, 10, 12)
	auto_b.pressed.connect(func(): _host_set_settings("auto", str(NetworkManager.current_room.get("mode_id", "lps")), bool(NetworkManager.current_room.get("bomb_rain", false))))
	cv.add_child(auto_b)
	_map_btns["auto"] = auto_b
	var mg := GridContainer.new(); mg.columns = 2
	mg.add_theme_constant_override("h_separation", 6); mg.add_theme_constant_override("v_separation", 6)
	for m in MapDB.MAPS:
		var mb := Button.new(); mb.text = m["name"].to_upper()
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_button(mb, m["accent"], 10, 12)
		var mid_id: String = m["id"]
		mb.pressed.connect(func(): _host_set_settings(mid_id, str(NetworkManager.current_room.get("mode_id", "lps")), bool(NetworkManager.current_room.get("bomb_rain", false))))
		mg.add_child(mb)
		_map_btns[mid_id] = mb
	cv.add_child(mg)
	_map_info_lbl = UITheme.make_label("", 12, Color(0.86, 0.92, 1.0), 2)
	_map_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(_map_info_lbl)

	cv.add_child(UITheme.make_label("GAME MODE (8 MODES)", 16, UITheme.COL_GOLD, 3))
	var mdg := GridContainer.new(); mdg.columns = 2
	mdg.add_theme_constant_override("h_separation", 6); mdg.add_theme_constant_override("v_separation", 6)
	for md in ModeDB.MODES:
		var mdb := Button.new(); mdb.text = md["short_name"]
		mdb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_button(mdb, md["color"], 10, 12)
		var md_id: String = md["id"]
		mdb.pressed.connect(func(): _host_set_settings(str(NetworkManager.current_room.get("map_id", "sky_islands")), md_id, bool(NetworkManager.current_room.get("bomb_rain", false))))
		mdg.add_child(mdb)
		_mode_btns[md_id] = mdb
	cv.add_child(mdg)
	_mode_info_lbl = UITheme.make_label("", 12, Color(0.86, 0.92, 1.0), 2)
	_mode_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(_mode_info_lbl)
	_rain_toggle_btn = Button.new()
	_rain_toggle_btn.text = "SKY BOMB RAIN: OFF"
	UITheme.style_button(_rain_toggle_btn, Color(0.30, 0.36, 0.50), 10, 13)
	_rain_toggle_btn.pressed.connect(func():
		var cur_r := bool(NetworkManager.current_room.get("bomb_rain", false))
		_host_set_settings(str(NetworkManager.current_room.get("map_id", "sky_islands")), str(NetworkManager.current_room.get("mode_id", "lps")), not cur_r)
	)
	cv.add_child(_rain_toggle_btn)
	cfg_scroll.add_child(cv)
	cfg_panel.add_child(cfg_scroll)
	mid.add_child(cfg_panel)

	# Bottom actions
	var bot := HBoxContainer.new()
	bot.alignment = BoxContainer.ALIGNMENT_END
	bot.add_theme_constant_override("separation", 14)
	_ready_btn = Button.new(); _ready_btn.text = "READY"
	_ready_btn.custom_minimum_size = Vector2(190, 56)
	UITheme.style_button(_ready_btn, UITheme.COL_CYAN, 16, 22)
	_ready_btn.pressed.connect(func():
		if NetworkManager.is_online():
			NetworkManager.req_toggle_ready.rpc_id(1)
	)
	bot.add_child(_ready_btn)

	_start_btn = Button.new(); _start_btn.text = "START MATCH"
	_start_btn.custom_minimum_size = Vector2(220, 56)
	UITheme.style_button(_start_btn, UITheme.COL_GREEN, 16, 22)
	_start_btn.pressed.connect(func():
		if NetworkManager.is_online():
			NetworkManager.req_start_match.rpc_id(1)
	)
	bot.add_child(_start_btn)
	root.add_child(bot)

	NetworkManager.room_state_updated.connect(_refresh)
	NetworkManager.room_error.connect(func(msg): _status_lbl.text = "⚠ " + msg)
	NetworkManager.match_started.connect(func(_p): get_tree().change_scene_to_file("res://scenes/game/match_scene.tscn"))
	NetworkManager.match_event_received.connect(_on_event)
	_refresh(NetworkManager.current_room)

func _host_set_settings(map_id: String, mode_id: String, bomb_rain: bool = false) -> void:
	if NetworkManager.is_online():
		NetworkManager.req_update_room_settings.rpc_id(1, map_id, mode_id, bomb_rain)

func _refresh(st: Dictionary) -> void:
	if st.is_empty():
		return
	var code := str(st.get("code", "------"))
	var map_id := str(st.get("map_id", "sky_islands"))
	var auto_map := bool(st.get("auto_map", false))
	var mode_id := str(st.get("mode_id", "lps"))
	var rain_on := bool(st.get("bomb_rain", false))
	var host_id := int(st.get("host_peer", 0))
	var my_id := NetworkManager.get_my_peer_id()
	var is_host := host_id == my_id
	var members: Array = st.get("members", [])

	_code_lbl.text = "ROOM: %s" % code
	_map_info_lbl.text = "AUTO: picks a fresh random map every match/rematch!" if auto_map else MapDB.get_map(map_id)["desc"]
	_mode_info_lbl.text = ModeDB.get_mode(mode_id)["desc"]
	if _rain_toggle_btn:
		_rain_toggle_btn.text = "SKY BOMB RAIN: %s" % ("ON" if rain_on else "OFF")
		_rain_toggle_btn.disabled = not is_host
		UITheme.style_button(_rain_toggle_btn, UITheme.COL_ORANGE if rain_on else Color(0.30, 0.36, 0.50), 10, 13)

	for k in _map_btns.keys():
		_map_btns[k].disabled = not is_host
		var active: bool = (k == "auto" and auto_map) or (not auto_map and k == map_id)
		_map_btns[k].modulate = Color(1, 1, 1) if active else Color(0.62, 0.66, 0.74)
	for k in _mode_btns.keys():
		_mode_btns[k].disabled = not is_host
		_mode_btns[k].modulate = Color(1, 1, 1) if k == mode_id else Color(0.68, 0.72, 0.78)

	_start_btn.visible = is_host
	_start_btn.disabled = members.size() < GameConfig.MIN_ROOM_PLAYERS
	_status_lbl.text = "%d/10 players • %s" % [members.size(), "Ready to launch!" if members.size() >= 2 else "Share room code — need 2+ players"]

	for c in _players_grid.get_children():
		c.queue_free()
	for s in range(GameConfig.MAX_ROOM_PLAYERS):
		var found: Dictionary = {}
		for m in members:
			if int(m["slot"]) == s:
				found = m
				break
		var slot_card := PanelContainer.new()
		slot_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if found.is_empty():
			slot_card.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.06, 0.08, 0.16, 0.55), 12, Color(1, 1, 1, 0.08), 1))
			slot_card.add_child(UITheme.make_label("Slot %d — Open" % (s + 1), 15, Color(0.6, 0.68, 0.8), 2))
		else:
			var col: Color = GameConfig.PLAYER_RING_COLORS[posmod(s, GameConfig.PLAYER_RING_COLORS.size())]
			slot_card.add_theme_stylebox_override("panel", UITheme.make_panel(col.darkened(0.45), 12, col, 2))
			var ch_name: String = CharacterDB.get_character(str(found["character_id"]))["name"]
			var badge := "👑 " if int(found["peer_id"]) == host_id else ""
			var rdy := "✓ READY" if bool(found["ready"]) else "…"
			slot_card.add_child(UITheme.make_label("%s%s (%s)  %s" % [badge, str(found["name"]), ch_name, rdy], 15, Color.WHITE, 3))
		_players_grid.add_child(slot_card)

func _on_event(ev: Dictionary) -> void:
	if str(ev.get("t", "")) == "countdown":
		_countdown_lbl.text = "STARTS IN %d..." % int(ev["v"])
		AudioManager.play_sfx("countdown")

func _on_leave() -> void:
	NetworkManager.leave_room()
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_leave()
