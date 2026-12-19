extends VBoxContainer

const NIGHT := preload("res://game/forest_night.gd")
const MENU := preload("res://ui/night_menu.gd")
const WOODS := preload("res://art/refuge.png")
const SKY := [Color("#b6ecff"), Color("#bba9ff"), Color("#c7ef83"), Color("#ffbe88"), NIGHT.MINT, Color("#e1afff")]
const EFFECTS := [
	"+25% passive energy · Shadows gain 15% HP",
	"Lightning strikes groups of shadows",
	"Powerups appear 25% more often",
	"Catch falling stars for a burst of power",
	"Escort wandering spirits for healing and energy",
	"Eclipses · 2× energy and more shadows",
]

var row := HBoxContainer.new()
var hint := Label.new()
var offers: Array = []
var selected := 0
var clock := 0.0
var frame := MENU.box(Color("#081421"), MENU.GOLD)
@onready var display := get_node("/root/DisplaySettings")


func _ready() -> void:
	name = "ForecastPicker"
	var title := Label.new()
	title.text = "Choose tonight’s forecast"
	MENU.heading(title, 19, MENU.PALE)
	add_child(title)
	add_child(row)
	row.add_theme_constant_override("separation", 8)
	for i in 3:
		var button := Button.new()
		button.custom_minimum_size.y = 85
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.flat = true
		for state in ["normal", "hover", "pressed", "focus"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		row.add_child(button)
		button.draw.connect(_paint.bind(button, i))
		button.pressed.connect(choose.bind(i))
		button.mouse_entered.connect(_refresh)
		button.mouse_exited.connect(_refresh)
		button.focus_entered.connect(_refresh)
		button.focus_exited.connect(_refresh)
	add_child(hint)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 14)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.resized.connect(_fit_hint)
	visibility_changed.connect(_sync)
	display.changed.connect(_sync)
	roll()
	_sync()


func _fit_hint() -> void:
	# Reserve the tallest forecast at this width before hover or focus changes.
	if hint.size.x <= 0:
		return
	var font := hint.get_theme_font("font")
	var font_size := hint.get_theme_font_size("font_size")
	var height := 0.0
	for effect in EFFECTS:
		var bounds := font.get_multiline_string_size(effect, HORIZONTAL_ALIGNMENT_CENTER, hint.size.x, font_size)
		height = maxf(height, bounds.y)
	# Font metrics exclude the theme spacing between lines.
	var lines := roundi(height / font.get_height(font_size))
	hint.custom_minimum_size.y = height + (lines - 1) * hint.get_theme_constant("line_spacing")


func roll() -> void:
	var pool := NIGHT.Skies.values()
	pool.shuffle()
	# At least one new landscape on each return, even with a small pool.
	if pool.slice(0, 3).all(func(id): return id in offers):
		pool.push_front(pool.pop_back())
	offers = pool.slice(0, 3)
	for i in 3:
		row.get_child(i).accessibility_name = NIGHT.NAMES[offers[i]] + ". " + EFFECTS[offers[i]]
	choose(0)


func choose(index: int) -> void:
	selected = offers[index]
	_refresh()


func _refresh() -> void:
	var preview := selected
	for i in 3:
		var button := row.get_child(i) as Button
		if button.is_hovered() or button.has_focus():
			preview = offers[i]
		button.queue_redraw()
	hint.text = EFFECTS[preview]
	hint.add_theme_color_override("font_color", SKY[preview])


func _sync() -> void:
	set_process(is_visible_in_tree() and not display.reduce_effects)
	_refresh()


func _process(delta: float) -> void:
	clock += delta
	for button in row.get_children():
		button.queue_redraw()


func _paint(button: Button, i: int) -> void:
	var sky: int = offers[i]
	var chosen := sky == selected
	var focus := button.has_focus() or button.is_hovered()
	var size := button.size
	var t := 0.0 if display.reduce_effects else clock
	var bounds := Rect2(Vector2.ZERO, size)
	var edge := MENU.GOLD if chosen else (MENU.PALE if focus else Color("#42556c"))
	frame.border_color = edge
	button.draw_style_box(frame, bounds)
	var scene := Rect2(3, 3, size.x - 6, size.y - 28)
	draw_sky(button, scene, sky, t)
	if not chosen and not focus:
		button.draw_rect(scene, Color("#04143255"))
	if chosen:
		button.draw_line(Vector2(7, 2), Vector2(size.x - 7, 2), MENU.GOLD, 3)
		button.draw_circle(Vector2(13,13), 8, Color("#0c1825"))
		MENU.diamond(button, Vector2(13,13), 5, MENU.GOLD)
	if button.has_focus():
		button.draw_rect(bounds.grow(2), MENU.PALE, false, 1.5)
	button.draw_string(ThemeDB.fallback_font, Vector2(0, size.y - 8), NIGHT.NAMES[sky], HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, MENU.GOLD if chosen else MENU.SILVER)


static func draw_sky(button: CanvasItem, scene: Rect2, sky: int, t := 0.0) -> void:
	var tint: Color = SKY[sky]
	var moon := sky == NIGHT.Skies.MOON
	var region := Rect2(804, 330, 418, 213) if moon else Rect2(26, 338, 414, 213)
	button.draw_texture_rect_region(WOODS, scene, region, Color.WHITE if moon else tint)
	var mid := scene.get_center()
	button.draw_texture_rect(MENU.GLOW, Rect2(mid - Vector2(55, 28), Vector2(110, 56)), false, Color(tint, 0.32))
	match sky:
		NIGHT.Skies.MOON:
			var pt := scene.position + scene.size * Vector2(0.52, 0.49)
			button.draw_circle(pt, 9, Color("#d6f9ff"), true, -1, true)
			button.draw_texture_rect(MENU.GLOW, Rect2(pt - Vector2(31,31), Vector2(62,62)), false, Color(tint, 0.65 + 0.15*sin(t*2)))
		NIGHT.Skies.STORM:
			var bolt := PackedVector2Array([Vector2(9,-27), Vector2(-6,-6), Vector2(1,-4), Vector2(-10,22), Vector2(9,-9), Vector2(2,-10)])
			button.draw_set_transform(mid)
			button.draw_colored_polygon(bolt, MENU.ICE)
			button.draw_set_transform(Vector2.ZERO)
			for j in 22:
				var pt := scene.position + Vector2(6 + fmod(j * 43.7, scene.size.x - 8), fmod(j * 9.4 + t * 76, scene.size.y - 9))
				button.draw_line(pt, pt + Vector2(-3, 8), Color(tint, 0.52), 1, true)
		NIGHT.Skies.FIREFLIES:
			for j in 15:
				var pt := mid + Vector2(sin(17*j + t * 0.3)*0.4, cos(11*j + t * 0.7)*0.31) * scene.size
				button.draw_texture_rect(MENU.GLOW, Rect2(pt - Vector2(9,9), Vector2(18,18)), false, tint)
				button.draw_circle(pt, 1.1, MENU.PALE, true, -1, true)
		NIGHT.Skies.METEORS:
			for j in 3:
				var p := fmod(t * 0.52 + j * 0.32 + 0.2, 1.0)
				var pt := scene.position + scene.size * Vector2(0.51 + j * 0.16 - p * 0.38, 0.33 + p * 0.58)
				button.draw_line(pt, pt + Vector2(20, -15), Color(tint, sin(p * PI)), 2, true)
				MENU.diamond(button, pt, 3.2, MENU.PALE)
		NIGHT.Skies.SPIRIT_MIST:
			for j in 3:
				var pt := mid + Vector2((j - 1) * 24, 5 * sin(t * 1.6 + j * 2))
				var scale := 1.0 if j == 1 else 0.6
				var halo := Vector2(26, 26) * scale
				button.draw_texture_rect(MENU.GLOW, Rect2(pt - halo, halo * 2), false, tint)
				for side in [-1, 1]:
					var wing := Vector2(side * 8, -7 + 2 * sin(t * 5)) * scale
					button.draw_line(pt, pt + wing, tint, 5 * scale, true)
				button.draw_circle(pt, 4 * scale, Color.WHITE, true, -1, true)
		NIGHT.Skies.VEILED_MOON:
			button.draw_texture_rect(MENU.GLOW, Rect2(mid - Vector2(34,34), Vector2(68,68)), false, tint)
			button.draw_circle(mid, 12, tint, true, -1, true)
			button.draw_circle(mid + Vector2(1.6 * cos(t), -1), 11, Color("#100c24"), true, -1, true)
			MENU.diamond(button, mid + Vector2.from_angle(1.6 + 0.6 * sin(t)) * 12, 2.6, Color.WHITE)
