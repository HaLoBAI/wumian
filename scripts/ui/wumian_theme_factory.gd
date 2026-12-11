class_name WumianThemeFactory
extends RefCounted

## Builds a single dark-lacquer and antique-gold Theme shared by LoadoutHUD and LoadoutMenu.

static func create_theme(serif_font: Font) -> Theme:
	var th := Theme.new()
	if serif_font != null:
		th.default_font = serif_font
	th.default_font_size = 18

	var panel_bg := _box(Color(0.055, 0.041, 0.033, 0.88), Color(0.76, 0.61, 0.36, 0.58), 1, 6, 12, 10)
	var card_bg := _box(Color(0.082, 0.060, 0.048, 0.78), Color(0.66, 0.52, 0.32, 0.45), 1, 5, 10, 8)
	var btn_norm := _box(Color(0.092, 0.066, 0.052, 0.72), Color(0.62, 0.49, 0.31, 0.42), 1, 4, 14, 8)
	var btn_hover := _box(Color(0.165, 0.118, 0.082, 0.88), Color(0.88, 0.73, 0.44, 0.78), 1, 4, 14, 8)
	var btn_focus := _box(Color(0.21, 0.148, 0.096, 0.94), Color(0.99, 0.88, 0.58, 1.0), 2, 4, 14, 8)
	var btn_press := _box(Color(0.26, 0.18, 0.11, 0.96), Color(1.0, 0.92, 0.68, 1.0), 2, 4, 14, 8)
	var btn_dis := _box(Color(0.06, 0.048, 0.042, 0.52), Color(0.36, 0.30, 0.24, 0.32), 1, 4, 14, 8)

	th.set_stylebox("panel", "PanelContainer", panel_bg)
	th.set_stylebox("panel", "CardPanel", card_bg)
	th.set_type_variation("CardPanel", "PanelContainer")
	th.set_stylebox("normal", "Button", btn_norm)
	th.set_stylebox("hover", "Button", btn_hover)
	th.set_stylebox("focus", "Button", btn_focus)
	th.set_stylebox("pressed", "Button", btn_press)
	th.set_stylebox("disabled", "Button", btn_dis)

	th.set_color("font_color", "Label", Color(0.94, 0.89, 0.79, 1.0))
	th.set_color("font_shadow_color", "Label", Color(0.0, 0.0, 0.0, 0.85))
	th.set_constant("shadow_offset_y", "Label", 1)
	th.set_color("font_color", "Button", Color(0.94, 0.88, 0.76, 1.0))
	th.set_color("font_hover_color", "Button", Color(1.0, 0.95, 0.82, 1.0))
	th.set_color("font_focus_color", "Button", Color(1.0, 0.95, 0.82, 1.0))
	th.set_color("font_pressed_color", "Button", Color(1.0, 0.90, 0.62, 1.0))
	th.set_color("font_disabled_color", "Button", Color(0.56, 0.50, 0.44, 0.82))
	th.set_font_size("font_size", "Button", 18)
	th.set_font_size("font_size", "Label", 18)
	return th

static func _box(bg: Color, border: Color, bw: int, radius: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = float(pad_x)
	sb.content_margin_right = float(pad_x)
	sb.content_margin_top = float(pad_y)
	sb.content_margin_bottom = float(pad_y)
	return sb
