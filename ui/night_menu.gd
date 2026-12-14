extends RefCounted
## Dialogs share the pause screen's palette without modifying the base Theme.
const GOLD := Color("#f5c074")
const PALE := Color("#fff0cd")
const SILVER := Color("#dce6f2")
const ICE := Color("#a8dcfa")
const RULE := Color("#a2bcdc43")
const GLOW := preload("res://art/glow.svg")
const FOREST_COLORS := {"woods":Color("#ffce7b"), "grove":Color("#ff9a64"), "wilds":Color("#7cead5")}
const VEIL := Color(0.015, 0.036, 0.075, 0.66)
const NOTE := Color("#a9c0d4")
const WARNING := Color("#ffbba1")


static func panel(padding := 24) -> StyleBoxFlat:
	var style := box(Color("#081627"), Color("#577086"))
	style.set_content_margin_all(padding)
	style.set_corner_radius_all(16)
	style.shadow_color = Color("#02071180")
	style.shadow_size = 22
	return style


static func option(button: Button, inset := 14) -> void:
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := box(Color("#11263b"), Color("#254158"))
		match state:
			"hover", "pressed":
				style = box(Color("#21384c"), Color("#7593a9"))
			"disabled":
				style = box(Color("#0c1c2d"), Color("#1a3043"))
			"focus":
				style = box(Color(GOLD, 0.06), GOLD)
				style.set_expand_margin_all(2)
		style.content_margin_left = inset
		style.content_margin_right = inset
		style.content_margin_top = 5
		style.content_margin_bottom = 5
		button.add_theme_stylebox_override(state, style)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", SILVER)
	button.add_theme_color_override("font_focus_color", PALE)
	button.add_theme_color_override("font_hover_color", PALE)
	button.add_theme_color_override("font_disabled_color", Color("#899eb0"))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func section(label: Label) -> void:
	label.add_theme_color_override("font_color", GOLD)
	label.add_theme_font_size_override("font_size", 17)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


static func serif() -> Font:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "Liberation Serif", "Times New Roman", "DejaVu Serif"])
	return font


static func heading(label: Label, px: int, tint: Color) -> void:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", serif())
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", tint)


static func box(fill: Color, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(8)
	if edge.a > 0:
		style.set_border_width_all(1)
		style.border_color = edge
	return style


static func action(button: Button, accent: Color, filled := false) -> void:
	var ink := Color("#20191a") if filled else PALE
	var normal := box(Color("#ffce7a"), PALE) if filled else box(Color(accent, 0.09), Color(accent, 0.5))
	var hover := box(Color("#ffe0a1"), PALE) if filled else box(Color(accent, 0.19), accent)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", box(Color("#e4a65a") if filled else Color(accent, 0.32)))
	var focus := box(Color.TRANSPARENT, accent)
	focus.draw_center = false
	focus.set_expand_margin_all(4)
	focus.set_corner_radius_all(11)
	focus.shadow_color = Color(accent, 0.08)
	focus.shadow_size = 6
	button.add_theme_stylebox_override("focus", focus)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, ink)
	button.add_theme_font_size_override("font_size", 21 if filled else 18)
	button.custom_minimum_size.y = 54 if filled else 48
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func link(button: Button, tint := SILVER, inset := 0) -> void:
	var normal := box(Color.TRANSPARENT)
	var active := box(Color(GOLD, 0.09), Color(GOLD, 0.6))
	for style in [normal, active]:
		style.content_margin_left = inset
		style.content_margin_right = 38 if inset else 0
	for state in ["normal", "focus", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, normal if state == "normal" else active)
	button.add_theme_color_override("font_color", tint)
	button.add_theme_color_override("font_hover_color", PALE)
	button.add_theme_color_override("font_focus_color", PALE)
	button.add_theme_font_size_override("font_size", 17)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if inset:
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT


static func diamond(canvas: CanvasItem, p: Vector2, r: float, color: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([p + Vector2.UP * r, p + Vector2.RIGHT * r * 0.63,
		p + Vector2.DOWN * r, p + Vector2.LEFT * r * 0.63]), color)


static func seal(canvas: CanvasItem, p: Vector2, tint: Color) -> void:
	for i in 8:
		var ray := Vector2.from_angle(i * PI / 4)
		canvas.draw_line(p + 9 * ray, p + (15 if i % 2 == 0 else 12) * ray, tint, 2, true)
	canvas.draw_circle(p, 6.5, tint, true, -1, true)
	canvas.draw_circle(p + Vector2(2,-2), 4.5, Color("#342220"), true, -1, true)


static func rule(canvas: CanvasItem, p: Vector2, half: float, color: Color) -> void:
	for side in [-1, 1]:
		var dir: Vector2 = Vector2.RIGHT * side
		canvas.draw_line(p + dir * 11, p + dir * half, Color(color, 0.38), 1, true)
	diamond(canvas, p, 5, color)
