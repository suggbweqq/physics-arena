extends Node
## PHYSICS ARENA — Vibrant Stylized Glossy Party-Game UI Theme Builder

const COL_NAVY := Color(0.08, 0.11, 0.22, 0.90)
const COL_CARD := Color(0.11, 0.16, 0.30, 0.88)
const COL_GOLD := Color(1.0, 0.80, 0.16, 1.0)
const COL_CYAN := Color(0.16, 0.78, 1.0, 1.0)
const COL_ORANGE := Color(1.0, 0.44, 0.18, 1.0)
const COL_GREEN := Color(0.22, 0.86, 0.46, 1.0)
const COL_PINK := Color(1.0, 0.34, 0.62, 1.0)
const COL_PURPLE := Color(0.62, 0.34, 1.0, 1.0)
const COL_RED := Color(1.0, 0.28, 0.32, 1.0)

func make_panel(bg: Color = COL_CARD, radius := 18, border_col := Color(1, 1, 1, 0.18), border_w := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	sb.border_color = border_col
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w + 2
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	sb.shadow_color = Color(0, 0, 0, 0.28)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2(0, 4)
	return sb

func style_button(btn: Button, base_col: Color = COL_CYAN, radius := 16, font_size := 20) -> void:
	var n := make_panel(base_col, radius, base_col.lightened(0.35), 2)
	n.border_color = Color(1, 1, 1, 0.45)
	n.border_width_bottom = 5
	var h := make_panel(base_col.lightened(0.12), radius, Color(1, 1, 1, 0.65), 2)
	h.border_width_bottom = 5
	var p := make_panel(base_col.darkened(0.18), radius, Color(1, 1, 1, 0.3), 2)
	p.border_width_bottom = 2
	var d := make_panel(Color(0.32, 0.36, 0.44, 0.72), radius, Color(1, 1, 1, 0.14), 2)
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", p)
	btn.add_theme_stylebox_override("disabled", d)
	btn.add_theme_stylebox_override("focus", h)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color(0.95, 0.95, 1.0))
	btn.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.16, 0.75))
	btn.add_theme_constant_override("outline_size", 4)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if not btn.pressed.is_connected(_play_click):
		btn.pressed.connect(_play_click)

func _play_click() -> void:
	AudioManager.play_sfx("ui", 0.08, 0.7)

func make_label(text: String, size := 20, col := Color.WHITE, outline := 4) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.14, 0.85))
	l.add_theme_constant_override("outline_size", outline)
	return l

func make_line_edit(placeholder: String, initial := "") -> LineEdit:
	var le := LineEdit.new()
	le.placeholder_text = placeholder
	le.text = initial
	le.add_theme_stylebox_override("normal", make_panel(Color(0.06, 0.09, 0.18, 0.92), 12, Color(0.4, 0.75, 1.0, 0.45), 2))
	le.add_theme_stylebox_override("focus", make_panel(Color(0.08, 0.12, 0.24, 0.95), 12, COL_GOLD, 2))
	le.add_theme_font_size_override("font_size", 18)
	le.add_theme_color_override("font_color", Color.WHITE)
	return le
