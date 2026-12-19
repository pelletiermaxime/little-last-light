extends ColorRect

const MENU := preload("res://ui/night_menu.gd")
const INK := Color("#050b17")
const CANVAS := Vector2(1152, 648)
const TINT := MENU.FOREST_COLORS
const HINT := {
	"woods":"Survive the rain and outlast the Snuffer.",
	"grove":"Face the Smoldering One at 5:00 and the Furnace at 10:00.",
	"wilds":"Keep the flame alive on the frozen lake.",
}

var prep
var forests
var canvas := Control.new()
var painting := TextureRect.new()
var motes := Control.new()
var art := ShaderMaterial.new()
var buttons := {}
var back := Button.new()
var travel := Button.new()
var overlay := Control.new()
var selected := ""
var clock := 0.0
var serif := MENU.serif()


func setup(owner_ui) -> void:
	prep = owner_ui
	forests = prep.main.forests
	color = INK
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(canvas)
	canvas.size = CANVAS
	canvas.add_child(painting)
	painting.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	painting.texture = preload("res://art/forest_map.png")
	painting.position.y = 29
	painting.size = Vector2(1152, 490)
	painting.mouse_filter = MOUSE_FILTER_IGNORE
	art.shader = preload("res://art/forest_map.gdshader")
	painting.material = art
	canvas.add_child(motes)
	motes.mouse_filter = MOUSE_FILTER_IGNORE
	motes.draw.connect(_sparks)
	canvas.add_child(overlay)
	overlay.mouse_filter = MOUSE_FILTER_IGNORE
	overlay.draw.connect(_paint.bind(overlay))
	for id in forests.REGIONS:
		var button := Button.new()
		button.position = Vector2(384 * buttons.size() + 12, 110)
		button.size = Vector2(360, 385)
		button.accessibility_name = forests.REGIONS[id].title
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for state in ["normal", "focus", "pressed", "hover"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		buttons[id] = button
		canvas.add_child(button)
		button.focus_entered.connect(_inspect.bind(id))
		button.pressed.connect(button.grab_focus)
		button.draw.connect(_region.bind(button, id))
	canvas.add_child(back)
	MENU.action(back, MENU.GOLD)
	back.text = "Back"
	back.size = Vector2(224, 48)
	back.position = Vector2(340, 573)
	back.pressed.connect(prep.go_back)
	canvas.add_child(travel)
	MENU.action(travel, MENU.GOLD, true)
	travel.add_theme_stylebox_override("disabled", MENU.box(Color("#101b29"), MENU.RULE))
	travel.add_theme_color_override("font_disabled_color", MENU.NOTE)
	travel.size = Vector2(224, 54)
	travel.pressed.connect(_visit)
	visibility_changed.connect(_motion)
	resized.connect(refresh)
	get_node("/root/DisplaySettings").changed.connect(_motion)
	hide()


func _motion() -> void:
	set_process(is_visible_in_tree() and not get_node("/root/DisplaySettings").reduce_effects)
	if is_visible_in_tree():
		refresh()


func _process(delta: float) -> void:
	clock += delta
	art.set_shader_parameter("clock", clock)
	motes.queue_redraw()


func _sparks() -> void:
	# Deterministic motes keep the map independent of the next night's RNG.
	for i in 76:
		var x := 576.0 + 536.0 * sin(5.817 * i) + 12.0 * sin(clock * 0.63 + i)
		var snow := x > 780
		var age := fmod(i * 0.274 + clock * (0.05 + 0.01 * (i % 6)), 1.0)
		var y := lerpf(135, 345, age) if snow else lerpf(348, 235 if x < 370 else 95, age)
		var p := Vector2(x, y)
		var tint := MENU.ICE if snow else (MENU.GOLD if x < 370 else TINT.grove)
		tint.a = sin(PI * age) * (0.55 + 0.35 * sin(i + clock * 2.4))
		motes.draw_texture_rect(MENU.GLOW, Rect2(p - Vector2.ONE * 8, Vector2.ONE * 16), false, tint)
		motes.draw_circle(p, 1.15, tint, true, -1, true)


func refresh() -> void:
	if not visible or buttons.is_empty():
		return
	canvas.scale = Vector2.ONE * minf(size.x / CANVAS.x, size.y / CANVAS.y)
	canvas.position = (size - CANVAS * canvas.scale) * 0.5
	if selected.is_empty():
		selected = forests.current
	_inspect(selected)
	for child in canvas.get_children():
		child.queue_redraw()


func _inspect(id: String) -> void:
	selected = id
	back.visible = id != forests.current
	travel.position = Vector2(588 if back.visible else 464, 570)
	travel.disabled = not forests.available(id)
	travel.mouse_default_cursor_shape = CURSOR_ARROW if travel.disabled else CURSOR_POINTING_HAND
	travel.text = "Return to refuge" if id == forests.current else "Travel to forest"
	if travel.disabled:
		travel.text = "Locked" if forests.REGIONS[id].playable else "Coming soon"
	var target := back if travel.disabled else travel
	buttons[id].focus_neighbor_bottom = buttons[id].get_path_to(target)
	back.focus_neighbor_top = back.get_path_to(buttons[id])
	travel.focus_neighbor_top = travel.get_path_to(buttons[id])
	overlay.queue_redraw()
	for key in ["grove", "wilds"]:
		art.set_shader_parameter(key, 0.0 if forests.unlocked(key) else (0.35 if id == key else 1.0))
	for button in buttons.values():
		button.queue_redraw()


func _visit() -> void:
	if prep.main.select_forest(selected):
		prep.go_back()


func _number(value: float) -> String:
	var digits := str(floori(value))
	for i in range(digits.length() - 3, 0, -3):
		digits = digits.insert(i, ",")
	return digits


func _text(c: Control, y: float, line: String, px: int, tint: Color, heading := false) -> void:
	var font := serif if heading else get_theme_default_font()
	var width := c.size.x if c is Button else CANVAS.x
	c.draw_string_outline(font, Vector2(0,y), line, HORIZONTAL_ALIGNMENT_CENTER, width, px, 4, INK)
	c.draw_string(font, Vector2(0,y), line, HORIZONTAL_ALIGNMENT_CENTER, width, px, tint)


func _paint(c: Control) -> void:
	_text(c, 54, "Forest map", 42, MENU.PALE, true)
	for side in [-1,1]:
		MENU.rule(c, Vector2(576 + side * 192, 42), 72, MENU.GOLD)
	_text(c, 85, _number(forests.lifetime) + " lifetime energy", 19, MENU.GOLD)
	if forests.reveal:
		_text(c, 116, forests.reveal, 17, MENU.GOLD)
	var hint: String = HINT[selected]
	if selected != forests.current and forests.available(selected):
		hint = "Start with one free Firstlight. Keep your energy, upgrades and tower unlocks."
		if forests.stored.has(selected):
			hint = "Return to your saved defense and tower credits in this forest."
	_text(c, 539, hint, 18, MENU.SILVER)


func _region(c: Button, id: String) -> void:
	var region: Dictionary = forests.REGIONS[id]
	var active: bool = forests.unlocked(id)
	var accent: Color = TINT[id] if active else MENU.NOTE
	var focus := selected == id
	var p := Vector2(180, 231)
	c.draw_texture_rect(MENU.GLOW, Rect2(p - Vector2.ONE * 66, Vector2.ONE * 132), false, Color(accent, 0.62 if focus else 0.26))
	c.draw_circle(p, 23, INK, true, -1, true)
	c.draw_circle(p, 21, accent, false, 1.5, true)
	if focus or c.is_hovered():
		c.draw_arc(p, 28, 0, TAU, 64, MENU.GOLD if focus else MENU.SILVER, 2, true)
	if active:
		if forests.cleared.has(id):
			MENU.seal(c, p, accent)
		else:
			MENU.diamond(c, p, 13, accent)
			MENU.diamond(c, p, 7, INK)
	else:
		c.draw_arc(p + Vector2.UP * 2, 5, PI, TAU, 14, accent, 2, true)
		c.draw_style_box(MENU.box(accent), Rect2(p - Vector2(8,2), Vector2(16,12)))
		c.draw_circle(p + Vector2.DOWN * 3, 2, INK)
	_text(c, 294, region.title, 32, MENU.PALE if focus or active else MENU.SILVER, true)
	var status := "Current forest" if id == forests.current else ("Open" if region.playable else "Revealed")
	if not active:
		status = _number(region.gate) + " to reveal"
	_text(c, 324, status + "   ·   ×" + str(float(region.rate)).trim_suffix(".0") + " energy", 17, accent)
	if active:
		MENU.rule(c, Vector2(180, 343), 102, accent)
		var best: float = prep.main.best_time if id == forests.current else forests.stored.get(id, {}).get("best_time", 0)
		var note := "No runs yet" if region.playable else "Preview only"
		if best > 0:
			note = "Best survival   " + prep.main.get_node("GameHUD").format_time(best)
		if forests.cleared.has(id):
			note = region.trophy + " seal earned"
		_text(c, 375, note, 17, MENU.SILVER)
	else:
		var length: float = 242.0 * forests.lifetime / float(region.gate)
		c.draw_line(Vector2(59,343), Vector2(301,343), Color("#36475d"), 4)
		c.draw_line(Vector2(59,343), Vector2(59 + length,343), TINT[id], 4)
		MENU.diamond(c, Vector2(59 + length,343), 7, TINT[id])
		_text(c, 375, _number(region.gate - floorf(forests.lifetime)) + " energy to go", 17, MENU.SILVER)
