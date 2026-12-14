extends ColorRect
## A snapshot after shopping, before the lantern starts earning again.
signal closed

const MENU = preload("res://ui/night_menu.gd")
const UPGRADES := {
	"damage":"Damage", "fire_rate":"Fire rate", "health":"Lantern health",
	"energy":"Energy gain", "proximity":"Proximity boost", "splash":"Ember splash",
	"slow_rate":"Slow activation", "slow_strength":"Slow strength", "slow_duration":"Slow duration",
}
const TOWERS := {"damage":"Damage turret", "pulse":"Slow turret", "ember":"Ember Pot", "sniper":"Watchlight"}
const NEW := Color("#8ce6c7")
var history: Array = []
var index := 0
var previous := Button.new()
var next := Button.new()
var close := Button.new()
var card := Control.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	color = Color("#020815de")
	add_child(card)
	card.draw.connect(_paint)
	for button in [previous, next, close]:
		card.add_child(button)
		MENU.option(button)
		button.size = Vector2(130, 36)
	previous.text = "‹  Previous"
	next.text = "Next  ›"
	close.text = "Close"
	previous.pressed.connect(_select.bind(-1))
	next.pressed.connect(_select.bind(1))
	close.pressed.connect(dismiss)
	hide()


func present() -> void:
	if history.is_empty():
		return
	index = history.size() - 1
	card.size = Vector2(230 + history[index].size() * 183, 598)
	card.position = (get_viewport_rect().size - card.size) / 2
	previous.position = Vector2(20, 16)
	next.position = Vector2(card.size.x - 150, 16)
	close.position = Vector2(card.size.x - 150, 546)
	show()
	_select(0)
	close.grab_focus()


func _select(step: int) -> void:
	index = clampi(index + step, 0, history.size() - 1)
	previous.disabled = index == 0
	next.disabled = index == history.size() - 1
	card.queue_redraw()


func dismiss() -> void:
	hide()
	closed.emit()


func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_ESCAPE, KEY_U, KEY_SPACE, KEY_P: dismiss()
		KEY_LEFT: _select(-1)
		KEY_RIGHT: _select(1)
		_: return
	get_viewport().set_input_as_handled()


func _text(x: float, y: float, value: String, tint := MENU.SILVER, px := 16, centered := false) -> void:
	var font := get_theme_default_font()
	if centered:
		x -= font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2
	card.draw_string(font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)


func _paint() -> void:
	var builds: Array = history[index]
	var width := card.size.x
	card.draw_style_box(MENU.panel(), Rect2(Vector2.ZERO, card.size))
	_text(width / 2, 40, "Night %d" % (index + 1), MENU.PALE, 19, true)
	_text(24, 89, "Upgrades", MENU.GOLD, 19)
	_text(24, 112, "Level at dusk", MENU.NOTE, 14)
	for i in builds.size():
		var build: Dictionary = builds[i]
		var x := 214 + 183 * i
		_text(x + 90, 89, build.name, build.color, 17, true)
		_text(x + 90, 111, build.pulse if build.pulse else build.plan, MENU.NOTE, 14, true)
	_text(24, 337, "Towers placed", MENU.GOLD, 17)
	for group in ["levels", "towers"]:
		var labels: Dictionary = UPGRADES if group == "levels" else TOWERS
		var y := 140 if group == "levels" else 364
		for key in labels:
			_text(24, y, labels[key])
			for i in builds.size():
				var amount: int = builds[i][group].get(key, 0)
				# Each bot receives one free damage turret on its first night.
				var old := 1 if group == "towers" and key == "damage" else 0
				if index > 0:
					old = history[index - 1][i][group].get(key, 0)
				var x := 214 + 183 * i
				var value := str(amount) if amount else "—"
				if amount > old:
					card.draw_style_box(MENU.box(Color(NEW, 0.09)), Rect2(x + 20, y - 15, 140, 19))
					value += "   (+%d)" % (amount - old)
				_text(x + 90, y, value, NEW if amount > old else (MENU.PALE if amount else MENU.NOTE), 16, true)
			y += 20 if group == "levels" else 24
	for y in [119, 311, 450, 532]:
		card.draw_line(Vector2(20, y), Vector2(width - 20, y), MENU.RULE)
	_text(24, 481, "Energy spent", MENU.GOLD)
	_text(24, 511, "Left at dusk")
	for i in builds.size():
		var x := 304 + 183 * i
		_text(x, 481, str(roundi(builds[i].spent)), MENU.GOLD, 17, true)
		_text(x, 511, str(floori(builds[i].balance)), MENU.SILVER, 16, true)
	_text(24, 569, "(+) Bought this night", NEW, 15)
