extends Control
## PHYSICS ARENA — Player Profile, Level, XP, Match History & Achievements

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new(); bg.color = Color(0.08, 0.13, 0.26)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(bg)

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 26; v.offset_right = -26
	v.offset_top = 18; v.offset_bottom = -18
	v.add_theme_constant_override("separation", 12)
	add_child(v)

	var top := HBoxContainer.new()
	var back := Button.new(); back.text = "← BACK"
	back.custom_minimum_size = Vector2(128, 46)
	UITheme.style_button(back, UITheme.COL_CYAN, 14, 17)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn"))
	top.add_child(back)
	top.add_child(UITheme.make_label("   PLAYER PROFILE & STATS", 30, UITheme.COL_GOLD, 5))
	v.add_child(top)

	var stat_row := HBoxContainer.new(); stat_row.add_theme_constant_override("separation", 12)
	for pair in [
		["LEVEL", str(int(SaveSystem.data.get("level", 1))), UITheme.COL_GOLD],
		["XP", str(int(SaveSystem.data.get("xp", 0))), UITheme.COL_CYAN],
		["MATCHES", str(int(SaveSystem.data.get("matches_played", 0))), UITheme.COL_PURPLE],
		["WINS", str(int(SaveSystem.data.get("wins", 0))), UITheme.COL_GREEN],
		["TOTAL KOs", str(int(SaveSystem.data.get("kos", 0))), UITheme.COL_ORANGE],
	]:
		var pc := PanelContainer.new(); pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.COL_CARD, 16, pair[2], 2))
		var sv := VBoxContainer.new()
		var n := UITheme.make_label(pair[1], 34, pair[2], 5); n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var l := UITheme.make_label(pair[0], 13, Color.WHITE, 2); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sv.add_child(n); sv.add_child(l)
		pc.add_child(sv)
		stat_row.add_child(pc)
	v.add_child(stat_row)

	var mid := HBoxContainer.new(); mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 14)
	v.add_child(mid)

	# Achievements
	var ap := PanelContainer.new(); ap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ap.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.COL_CARD, 16, UITheme.COL_GOLD, 2))
	var av := VBoxContainer.new(); av.add_theme_constant_override("separation", 8)
	av.add_child(UITheme.make_label("ACHIEVEMENTS", 20, UITheme.COL_GOLD, 3))
	var unlocked: Array = SaveSystem.data.get("achievements", [])
	for ach in SaveSystem.get_achievements_catalog():
		var ok: bool = unlocked.has(ach["id"])
		av.add_child(UITheme.make_label("%s  %s — %s" % ["🏆" if ok else "🔒", ach["title"], ach["desc"]], 15, Color.WHITE if ok else Color(0.65, 0.72, 0.84), 2))
	ap.add_child(av)
	mid.add_child(ap)

	# Match history
	var hp := PanelContainer.new(); hp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp.add_theme_stylebox_override("panel", UITheme.make_panel(UITheme.COL_CARD, 16, UITheme.COL_CYAN, 2))
	var hv := VBoxContainer.new(); hv.add_theme_constant_override("separation", 6)
	hv.add_child(UITheme.make_label("RECENT MATCHES", 20, UITheme.COL_CYAN, 3))
	var hist: Array = SaveSystem.data.get("match_history", [])
	if hist.is_empty():
		hv.add_child(UITheme.make_label("Play an online match to record history!", 15, Color(0.75, 0.82, 0.94), 2))
	else:
		for h in hist:
			hv.add_child(UITheme.make_label("#%d/%d  %s (%s) • %d PTS • %d KO • +%d XP" % [int(h["placement"]), int(h["players"]), str(h["mode"]), str(h["map"]), int(h["score"]), int(h["kos"]), int(h["xp"])], 14, Color.WHITE, 2))
	hp.add_child(hv)
	mid.add_child(hp)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
