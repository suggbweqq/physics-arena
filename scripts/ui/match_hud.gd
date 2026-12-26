class_name MatchHud
extends CanvasLayer
## Vibrant party scoreboard HUD (Ref #4 style: colored player pills, scores, 1st/2nd/3rd badges,
## central timer, ping ms indicator, countdown, toast banners & result podium UI).

signal rematch_pressed
signal lobby_pressed
signal leave_pressed

var _score_row: HBoxContainer
var _timer_lbl: Label
var _mode_lbl: Label
var _ping_lbl: Label
var _toast_lbl: Label
var _countdown_lbl: Label
var _status_overlay: PanelContainer
var _status_lbl: Label
var _results_panel: PanelContainer
var _results_list: VBoxContainer
var _results_title: Label
var _rematch_btn: Button
var _toast_timer: float = 0.0
var _score_cards: Dictionary = {} # peer_id -> Label

func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top bar
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 14
	top.offset_right = -14
	top.offset_top = 10
	top.offset_bottom = 66
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 10)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)

	var exit_btn := Button.new()
	exit_btn.text = "EXIT"
	exit_btn.custom_minimum_size = Vector2(78, 42)
	UITheme.style_button(exit_btn, Color(0.28, 0.34, 0.48, 0.85), 12, 15)
	exit_btn.pressed.connect(func(): leave_pressed.emit())
	top.add_child(exit_btn)

	_score_row = HBoxContainer.new()
	_score_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_score_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_score_row.add_theme_constant_override("separation", 8)
	_score_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_score_row)

	var timer_box := PanelContainer.new()
	timer_box.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.08, 0.12, 0.26, 0.92), 14, UITheme.COL_GOLD, 2))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	_timer_lbl = UITheme.make_label("2:30", 24, Color.WHITE, 4)
	_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mode_lbl = UITheme.make_label("ARENA", 10, UITheme.COL_GOLD, 2)
	_mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(_timer_lbl)
	tv.add_child(_mode_lbl)
	timer_box.add_child(tv)
	top.add_child(timer_box)

	_ping_lbl = UITheme.make_label("OFFLINE", 14, Color(0.75, 0.95, 1.0), 3)
	_ping_lbl.custom_minimum_size = Vector2(82, 0)
	_ping_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(_ping_lbl)

	# Toast banner
	_toast_lbl = UITheme.make_label("", 28, UITheme.COL_GOLD, 5)
	_toast_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_toast_lbl.offset_top = 78
	_toast_lbl.offset_bottom = 124
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_toast_lbl)

	# Giant countdown label
	_countdown_lbl = UITheme.make_label("", 92, UITheme.COL_GOLD, 10)
	_countdown_lbl.set_anchors_preset(Control.PRESET_CENTER)
	_countdown_lbl.offset_left = -200; _countdown_lbl.offset_right = 200
	_countdown_lbl.offset_top = -80; _countdown_lbl.offset_bottom = 80
	_countdown_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_countdown_lbl)

	# Reconnect / status overlay
	_status_overlay = PanelContainer.new()
	_status_overlay.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.06, 0.08, 0.18, 0.92), 18, UITheme.COL_CYAN, 3))
	_status_overlay.set_anchors_preset(Control.PRESET_CENTER)
	_status_overlay.offset_left = -220; _status_overlay.offset_right = 220
	_status_overlay.offset_top = -48; _status_overlay.offset_bottom = 48
	_status_lbl = UITheme.make_label("Reconnecting...", 22, Color.WHITE, 3)
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_overlay.add_child(_status_lbl)
	_status_overlay.visible = false
	root.add_child(_status_overlay)

	# Match Result Podium overlay
	_results_panel = PanelContainer.new()
	_results_panel.add_theme_stylebox_override("panel", UITheme.make_panel(Color(0.07, 0.11, 0.24, 0.94), 24, UITheme.COL_GOLD, 3))
	_results_panel.set_anchors_preset(Control.PRESET_CENTER)
	_results_panel.offset_left = -320; _results_panel.offset_right = 320
	_results_panel.offset_top = -220; _results_panel.offset_bottom = 220
	_results_panel.visible = false
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 12)
	_results_title = UITheme.make_label("VICTORY!", 36, UITheme.COL_GOLD, 6)
	_results_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rv.add_child(_results_title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_results_list = VBoxContainer.new()
	_results_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_results_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_results_list)
	rv.add_child(scroll)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 14)
	_rematch_btn = Button.new()
	_rematch_btn.text = "REMATCH"
	_rematch_btn.custom_minimum_size = Vector2(180, 50)
	UITheme.style_button(_rematch_btn, UITheme.COL_GREEN, 14, 20)
	_rematch_btn.pressed.connect(func(): rematch_pressed.emit())
	btns.add_child(_rematch_btn)
	var lb_btn := Button.new()
	lb_btn.text = "MENU / LOBBY"
	lb_btn.custom_minimum_size = Vector2(180, 50)
	UITheme.style_button(lb_btn, UITheme.COL_CYAN, 14, 20)
	lb_btn.pressed.connect(func(): lobby_pressed.emit())
	btns.add_child(lb_btn)
	rv.add_child(btns)
	_results_panel.add_child(rv)
	root.add_child(_results_panel)

func set_mode_label(mode_name: String) -> void:
	_mode_lbl.text = mode_name

func set_ping_text(txt: String, col: Color = Color(0.55, 0.98, 0.65)) -> void:
	_ping_lbl.text = txt
	_ping_lbl.add_theme_color_override("font_color", col)

func show_toast(msg: String, dur := 1.8) -> void:
	_toast_lbl.text = msg
	_toast_timer = dur

func show_countdown(val: int) -> void:
	_countdown_lbl.text = "GO!" if val <= 0 else str(val)
	if val <= 0:
		await get_tree().create_timer(0.65).timeout
		if is_inside_tree() and _countdown_lbl:
			_countdown_lbl.text = ""

func set_status_overlay(show_it: bool, msg := "") -> void:
	_status_overlay.visible = show_it
	if msg != "":
		_status_lbl.text = msg

func update_scores(players: Array, time_left: float) -> void:
	if time_left < 0.0:
		_timer_lbl.text = "FREE"
	else:
		var mins := int(maxf(0.0, time_left)) / 60
		var secs := int(maxf(0.0, time_left)) % 60
		_timer_lbl.text = "%d:%02d" % [mins, secs]

	# Rebuild compact colored pill badges if player count changed
	if _score_cards.size() != players.size():
		for c in _score_row.get_children():
			c.queue_free()
		_score_cards.clear()
		for p in players:
			var col: Color = GameConfig.PLAYER_RING_COLORS[posmod(p.slot, GameConfig.PLAYER_RING_COLORS.size())]
			var pill := PanelContainer.new()
			pill.add_theme_stylebox_override("panel", UITheme.make_panel(col.darkened(0.42), 12, col, 2))
			var lbl := UITheme.make_label("%s  0" % p.player_name.substr(0, 7), 14, Color.WHITE, 3)
			pill.add_child(lbl)
			_score_row.add_child(pill)
			_score_cards[p.peer_id] = lbl

	var sorted := players.duplicate()
	sorted.sort_custom(func(a, b): return a.score > b.score)
	var ranks := {}
	for i in range(sorted.size()):
		ranks[sorted[i].peer_id] = i + 1

	for p in players:
		if _score_cards.has(p.peer_id):
			var rk: int = int(ranks.get(p.peer_id, 1))
			var badge := "★" if rk == 1 else ""
			var state_tag := "" if p.alive else " ☠"
			_score_cards[p.peer_id].text = "%s%s %d%s" % [badge, p.player_name.substr(0, 6), p.score, state_tag]

func show_results(standings: Array, my_peer_id: int, is_host: bool) -> void:
	_results_panel.visible = true
	for c in _results_list.get_children():
		c.queue_free()
	var winner_name := "No one"
	if not standings.is_empty():
		winner_name = str(standings[0]["name"])
		var my_win: bool = int(standings[0]["peer_id"]) == my_peer_id
		_results_title.text = "YOU WIN! 🏆" if my_win else "%s WINS!" % winner_name.to_upper()
	for i in range(standings.size()):
		var s: Dictionary = standings[i]
		var col: Color = GameConfig.PLAYER_RING_COLORS[posmod(int(s["slot"]), GameConfig.PLAYER_RING_COLORS.size())]
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UITheme.make_panel(col.darkened(0.55), 12, col, 2))
		var h := HBoxContainer.new()
		var rank_lbl := UITheme.make_label("#%d  %s" % [i + 1, str(s["name"])], 19, Color.WHITE, 3)
		rank_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var stat_lbl := UITheme.make_label("%d PTS  |  %d KO" % [int(s["score"]), int(s["kos"])], 17, UITheme.COL_GOLD, 3)
		h.add_child(rank_lbl)
		h.add_child(stat_lbl)
		row.add_child(h)
		_results_list.add_child(row)
	_rematch_btn.disabled = not is_host

func hide_results() -> void:
	_results_panel.visible = false

func _process(dt: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= dt
		if _toast_timer <= 0.0:
			_toast_lbl.text = ""
