extends RefCounted
class_name UITheme

# Modern dark-glass GTA-inspired Android UI theme helpers.

static func panel(bg: Color = Color(0.05, 0.08, 0.14, 0.86), border: Color = Color(1.0, 1.0, 1.0, 0.16), radius: int = 16, border_w: int = 1, pad_h: int = 14, pad_v: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.shadow_color = Color(0, 0, 0, 0.42)
	sb.shadow_size = 10
	return sb

static func button(bg: Color = Color(0.11, 0.15, 0.25, 0.90), border: Color = Color(1.0, 1.0, 1.0, 0.22), radius: int = 14, pad_h: int = 14, pad_v: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb

static func style_btn(btn: Button, bg: Color = Color(0.11, 0.15, 0.25, 0.90), hover: Color = Color(0.19, 0.27, 0.42, 0.96), border: Color = Color(1.0, 1.0, 1.0, 0.22), font_col: Color = Color(0.97, 0.98, 1.0), radius: int = 14, font_size: int = 15) -> void:
	btn.add_theme_stylebox_override("normal", button(bg, border, radius))
	btn.add_theme_stylebox_override("hover", button(hover, border.lightened(0.22), radius))
	btn.add_theme_stylebox_override("pressed", button(hover.darkened(0.14), Color(1.0, 0.80, 0.22, 0.90), radius))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", font_col)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.focus_mode = Control.FOCUS_NONE

static func style_progress(bar: ProgressBar, fill_col: Color, bg_col: Color = Color(1, 1, 1, 0.14), radius: int = 8) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = bg_col
	bg.set_corner_radius_all(radius)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.set_corner_radius_all(radius)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)

static func style_input(edit: LineEdit) -> void:
	edit.add_theme_stylebox_override("normal", panel(Color(0.08, 0.11, 0.19, 0.95), Color(0.55, 0.72, 1.0, 0.35), 12, 1, 12, 8))
	edit.add_theme_stylebox_override("focus", panel(Color(0.10, 0.14, 0.24, 0.98), Color(1.0, 0.80, 0.22, 0.85), 12, 2, 12, 8))
	edit.add_theme_color_override("font_color", Color(0.98, 0.98, 1.0))
	edit.add_theme_color_override("font_placeholder_color", Color(0.55, 0.64, 0.78))
