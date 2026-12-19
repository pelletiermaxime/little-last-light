extends RefCounted
const MENU := preload("res://ui/night_menu.gd")


static func setup(prep) -> void:
	var start: Button = prep.build.start_button
	MENU.action(start, MENU.GOLD, true)
	start.draw.connect(_draw_start.bind(start))
	var rows := {
		prep.place_button: "tower", prep.upgrades_button: "upgrade",
		prep.map_button: "map", prep.codex_button: "spark",
		prep.records_button: "records", prep.statistics_button: "statistics", prep.achievements_button: "trophy",
		prep.settings_button: "gear", prep.build.quit_button: "door"
	}
	for button: Button in rows:
		var kind: String = rows[button]
		var active := kind in ["tower", "upgrade"]
		MENU.link(button, MENU.PALE if active else MENU.SILVER, 52)
		button.draw.connect(_draw_command.bind(button, kind, active))
	var title: Label = prep.get_node("Card/Padding/Content/Refuge")
	MENU.heading(title, 38, MENU.PALE)
	title.draw.connect(_draw_heading.bind(title))
	var line: Control = prep.get_node("Card/Padding/Content/Divider")
	line.draw.connect(func(): MENU.rule(line, line.size / 2.0, line.size.x / 2.0, MENU.GOLD))
	var counters = prep.get_node("Card/Padding/Content/Counters")
	for item in [["Energy", "energy", MENU.GOLD], ["Turrets", "tower", MENU.ICE], ["Health", "heart", Color("#f88d7d")]]:
		var label: Label = counters.get_node(item[0])
		label.draw.connect(_draw_counter.bind(label, item[1], item[2]))


static func _draw_heading(label: Label) -> void:
	var font := label.get_theme_font("font")
	var span := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x / 2 + 14
	var mid := label.size / 2
	if span + 18 > mid.x:
		return
	for side in [-1, 1]:
		var dir: Vector2 = Vector2.RIGHT * side
		label.draw_line(mid + dir * (span + 6), mid + dir * mid.x, Color(MENU.GOLD, 0.5), 1, true)
		MENU.diamond(label, mid + dir * span, 4, MENU.GOLD)


static func _draw_start(button: Button) -> void:
	var mid := button.size / 2
	if mid.x < 110:
		return
	for side in [-1, 1]:
		var dir: Vector2 = Vector2.RIGHT * side
		MENU.diamond(button, mid + dir * 80, 6, Color("#885220"))
		button.draw_line(mid + dir * 89, mid + dir * (mid.x - 38), Color("#9756277d"), 1, true)


static func _draw_command(button: Button, kind: String, active: bool) -> void:
	var y := button.size.y / 2.0
	var x := button.size.x - 26
	var color := MENU.GOLD if active or button.has_focus() or button.is_hovered() else Color("#9eb7cb")
	if kind != "door":
		_path(button, [Vector2(x - 4, y - 5), Vector2(x + 1, y), Vector2(x - 4, y + 5)], Color(color, 0.8), 1.5)
	if button.has_focus():
		MENU.diamond(button, Vector2(-10, y), 6, MENU.GOLD)
	_icon(button, kind, 25, y, color)


static func _draw_counter(label: Label, kind: String, tint: Color) -> void:
	if kind != "energy":
		label.draw_line(Vector2(-4, 7), Vector2(-4, label.size.y - 7), MENU.RULE)
	_icon(label, kind, 15, label.size.y / 2, tint)


static func _path(canvas: CanvasItem, points: Array, c: Color, w := 1.65) -> void:
	canvas.draw_polyline(PackedVector2Array(points), c, w, true)


static func _icon(canvas: CanvasItem, kind: String, x: float, y: float, c: Color) -> void:
	canvas.draw_set_transform(Vector2(x, y))
	match kind:
		"map":
			_path(canvas, [Vector2(-10,-7), Vector2(-3,-10), Vector2(3,-7), Vector2(10,-10), Vector2(10,7), Vector2(3,10), Vector2(-3,7), Vector2(-10,10), Vector2(-10,-7)], c)
			for s in [-1, 1]:
				canvas.draw_line(Vector2(3*s, -8+s), Vector2(3*s, 8+s), c, 1.5, true)
		"spark":
			MENU.diamond(canvas, Vector2(-2, 1), 10, c)
			MENU.diamond(canvas, Vector2(6, -7), 4, c)
			MENU.diamond(canvas, Vector2(7, 6), 3, c)
		"tower":
			_path(canvas, [Vector2(-9, 9), Vector2(9, 9)], c)
			_path(canvas, [Vector2(-6, 9), Vector2(-5, 0), Vector2(-9, -4), Vector2(-9, -10), Vector2(-5, -10), Vector2(-5, -6), Vector2(-2, -6), Vector2(-2, -10), Vector2(2, -10), Vector2(2, -6), Vector2(5, -6), Vector2(5, -10), Vector2(9, -10), Vector2(9, -4), Vector2(5, 0), Vector2(6, 9)], c)
			_path(canvas, [Vector2(-5, 0), Vector2(5, 0)], c)
			_path(canvas, [Vector2(0, 9), Vector2(0, 5)], c, 2.5)
		"upgrade":
			MENU.diamond(canvas, Vector2(0, -1), 11, c)
			MENU.diamond(canvas, Vector2(0, -1), 7, Color("#0b1828"))
			MENU.diamond(canvas, Vector2(0, -1), 3, c)
			for s in [-1, 1]:
				_path(canvas, [Vector2(7*s, -9), Vector2(11*s, -1), Vector2(6*s, 7)], c, 1.5)
		"records":
			_path(canvas, [Vector2(-7, -10), Vector2(7, -10), Vector2(7, 9), Vector2(0, 5), Vector2(-7, 9), Vector2(-7, -10)], c)
			_path(canvas, [Vector2(-10, -10), Vector2(10, -10)], c)
			MENU.diamond(canvas, Vector2(0, -3), 4, c)
		"statistics":
			for i in 3:
				var height := [9, 19, 14][i] as int
				canvas.draw_rect(Rect2(-9 + 7 * i, 9 - height, 4, height), c)
		"trophy":
			_path(canvas, [Vector2(-6, -9), Vector2(6, -9), Vector2(5, -1), Vector2(3, 2), Vector2(0, 4), Vector2(-3, 2), Vector2(-5, -1), Vector2(-6, -9)], c)
			for s in [-1, 1]:
				_path(canvas, [Vector2(6*s, -7), Vector2(10*s, -7), Vector2(9*s, -3), Vector2(5*s, 0)], c)
			_path(canvas, [Vector2(0, 4), Vector2(0, 9)], c)
			_path(canvas, [Vector2(-5, 9), Vector2(5, 9)], c)
		"gear":
			canvas.draw_circle(Vector2.ZERO, 7, c, false, 1.6, true)
			canvas.draw_circle(Vector2.ZERO, 2.6, c, false, 1.5, true)
			for i in 8:
				var v=Vector2.from_angle(i*TAU/8)
				canvas.draw_line(v*7, v*10, c, 2.6, true)
		"door":
			_path(canvas, [Vector2(1, -5), Vector2(1, -9), Vector2(-8, -9), Vector2(-8, 9), Vector2(1, 9), Vector2(1, 5)], c)
			_path(canvas, [Vector2(-3, 0), Vector2(10, 0)], c)
			_path(canvas, [Vector2(6, -4), Vector2(10, 0), Vector2(6, 4)], c)
		"heart":
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(0, 8), Vector2(-9, -1), Vector2(-9, -5), Vector2(-6, -8), Vector2(-3, -8), Vector2(0, -5), Vector2(3, -8), Vector2(6, -8), Vector2(9, -5), Vector2(9, -1)]), c)
		"energy":
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(2, -11), Vector2(-7, 2), Vector2(-1, 2), Vector2(-3, 11), Vector2(7, -2), Vector2(1, -2)]), c)
	canvas.draw_set_transform(Vector2.ZERO)
