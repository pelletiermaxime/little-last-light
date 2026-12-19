extends Control

const MENU = preload("res://ui/night_menu.gd")
const STATS = preload("res://game/defense_stats.gd")
const TYPES := {
	"damage": ["Firstlight", Color("#8fd6ff")],
	"sniper": ["Watchlight", Color("#d6bcff")],
	"ember": ["Ember Pot", Color("#ffa670")],
	"pulse": ["Frostbell", Color("#81e6c2")],
	"tidecaller": ["Tidecaller", Color("#52e0ea")],
	"stormglass": ["Stormglass", Color("#92baff")],
	"eclipse": ["Eclipse", Color("#c591ff")],
	"cindercoil": ["Cindercoil", Color("#ffac64")],
	"sunspire": ["Sunspire", Color("#ffdb77")],
	"sentinel": ["Sentinel", Color("#ffda82")],
}
var entries: Array
var totals: Dictionary
var selected := 0
var duration := 0.0
var map: Rect2
var previous := Button.new()
var next := Button.new()


func _ready() -> void:
	custom_minimum_size = Vector2(552, 352)
	for button in [previous, next]:
		add_child(button)
		MENU.option(button)
		button.size = Vector2(104, 36)
	previous.text = "Previous"
	next.text = "Next"
	previous.pressed.connect(select.bind(-1))
	next.pressed.connect(select.bind(1))


func present(run: Dictionary) -> void:
	entries = run.defense
	totals = STATS.totals(entries)
	duration = run.duration
	selected = 0
	for i in entries.size():
		if entries[i].damage > entries[selected].damage:
			selected = i
	previous.disabled = entries.size() < 2
	next.disabled = previous.disabled
	previous.visible = not entries.is_empty()
	next.visible = previous.visible
	queue_redraw()


func select(step: int) -> void:
	if not entries.is_empty():
		selected = posmod(selected + step, entries.size())
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var closest := 17.0
		for i in entries.size():
			var distance: float = event.position.distance_to(_marker(i))
			if distance < closest:
				closest = distance
				selected = i
				queue_redraw()


func _marker(i: int) -> Vector2:
	return map.position + entries[i].point * map.size


func _boost_text(item: Dictionary) -> String:
	if duration <= 0 or not item.has("boost_seconds"):
		return "—"
	var percent: float = 100.0 * item.boost_seconds / (duration * item.get("count", 1))
	if percent > 0 and percent < 0.5:
		return "<1%"
	return "%d%%" % mini(100, roundi(percent))


func _text(x: float, y: float, value: String, tint := MENU.SILVER, px := 16, right := false) -> void:
	var font := get_theme_default_font()
	if right:
		x -= font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)


func _draw() -> void:
	if entries.is_empty():
		_text(10, 60, "No towers were placed this night.")
		return
	var col := [size.x * 0.30, size.x * 0.48, size.x * 0.61, size.x - 72, size.x - 6]
	_text(8, 18, "Tower", MENU.NOTE, 14)
	for i in col.size():
		_text(col[i], 18, ["Count", "Hits / effects", "Damage", "Dmg/min per tower", "Boosted"][i], MENU.NOTE, 14, true)
	var spacing := minf(28.0, 117.0 / maxf(1, totals.size() - 1))
	var y := 44.0
	for kind in TYPES:
		if not totals.has(kind):
			continue
		var item: Dictionary = totals[kind]
		var color: Color = TYPES[kind][1]
		var control: bool = kind in ["pulse", "eclipse"]
		if entries[selected].kind == kind:
			draw_style_box(MENU.box(Color(color, 0.09)), Rect2(0, y - spacing * 0.5 - 6, size.x, spacing))
		MENU.diamond(self, Vector2(12, y - 6), 5, color)
		_text(25, y, TYPES[kind][0], color)
		_text(col[0], y, str(item.count), MENU.SILVER, 16, true)
		var unit := " slow" if item.hits == 1 else " slows"
		if kind == "eclipse":
			unit = " pull" if item.hits == 1 else " pulls"
		_text(col[1], y, str(item.hits) + (unit if control else ""), color if control else MENU.SILVER, 16, true)
		var damage := String.num(item.damage, 1) if control else str(roundi(item.damage))
		_text(col[2], y, "—" if control and item.damage == 0 else damage, MENU.PALE, 16, true)
		var rate := "—"
		if (not control or item.damage > 0) and kind != "sentinel" and duration > 0:
			rate = "%.1f" % (item.damage * 60.0 / (duration * item.count))
		_text(col[3], y, rate, MENU.SILVER, 16, true)
		_text(col[4], y, _boost_text(item), MENU.GOLD if item.has("boost_seconds") else MENU.NOTE, 16, true)
		y += spacing
	var top := 189.0
	map = Rect2(12, top + 10, 256, 140)
	draw_style_box(MENU.box(Color("#06101c"), MENU.RULE), map.grow(10))
	for r in [31, 60]:
		draw_arc(map.get_center(), r, 0, TAU, 48, MENU.RULE, 1, true)
	MENU.diamond(self, map.get_center(), 3, MENU.NOTE)
	for i in entries.size():
		draw_circle(_marker(i), 4.3, TYPES[entries[i].kind][1], true, -1, true)
	var current: Dictionary = entries[selected]
	var point := _marker(selected)
	draw_circle(point, 9, MENU.PALE, false, 1.6, true)
	draw_texture_rect(MENU.GLOW, Rect2(point - Vector2.ONE * 23, Vector2.ONE * 46), false, Color(MENU.GOLD, 0.4))
	var x := 300.0
	_text(x, top + 21, "TOWER   %d / %d" % [selected + 1, entries.size()], MENU.NOTE, 13)
	if current.has("boost_seconds"):
		_text(size.x - 6, top + 21, "Boosted " + _boost_text(current), MENU.GOLD, 15, true)
	_text(x, top + 50, TYPES[current.kind][0], TYPES[current.kind][1], 20)
	var detail := "%d %s   ·   %d damage" % [current.hits, "hit" if current.hits == 1 else "hits", roundi(current.damage)]
	if current.kind == "eclipse":
		detail = "1 shadow pulled" if current.hits == 1 else "%d shadows pulled" % current.hits
	if current.kind == "pulse":
		detail = "1 slow applied" if current.hits == 1 else "%d slows applied" % current.hits
		if current.damage > 0:
			detail += "   ·   %s damage" % String.num(current.damage, 1)
	_text(x, top + 76, detail)
	_text(x, top + 101, "Temporary summon" if current.kind == "sentinel" else "Select a dot to inspect a tower", MENU.NOTE, 14)
	previous.position = Vector2(x, top + 119)
	next.position = Vector2(x + 118, top + 119)
