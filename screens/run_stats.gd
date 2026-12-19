extends Control

const MENU := preload("res://ui/night_menu.gd")
const PORTRAIT := preload("res://ui/codex_portrait.gd")
const CODEX := preload("res://screens/codex_page.gd")
const FORESTS := preload("res://game/forest_progress.gd")
const EXTRAS := {
	"shadow_strike": ["Shadow strike", Color("#c39fff")],
	"fissure": ["Fissure", Color("#ff9859")],
	"other": ["Other", MENU.NOTE],
}


var left := 644.0
var right := 1004.0
var drop := 0
var serif := MENU.serif()
var taken: Dictionary
var buttons := {}
var selected := ""
var subtitle := ""
var dealt := 0.0


func arrange(stacked: bool) -> void:
	var offset := 418 if stacked else 0
	if drop == offset:
		return
	left = 8 if stacked else 644
	right = 592 if stacked else 1004
	custom_minimum_size = Vector2(right + 8, 496 + offset)
	for button in buttons.values():
		button.position = Vector2(left, button.position.y + offset - drop)
		button.size.x = right - left
	drop = offset
	queue_redraw()


func present(run: Dictionary) -> void:
	$DefenseStats.present(run)
	dealt = 0
	for row in $DefenseStats.totals.values():
		dealt += row.damage
	taken = run.damage_taken
	subtitle = "%s   ·   %s   ·   %s HP healed   ·   Guardian blocked %s HP" % [
		FORESTS.REGIONS[run.forest].title, _time(run.duration), _hp(taken.healed), _hp(taken.blocked)]
	for button in buttons.values():
		button.free()
	buttons.clear()
	var keys: Array = taken.sources.keys()
	keys.sort_custom(func(a, b): return taken.sources[a].lost > taken.sources[b].lost)
	selected = keys.front() if not keys.is_empty() else ""
	var lines := 1
	for row in taken.sources.values():
		lines = maxi(lines, row.attacks.size())
	var spacing := minf(52, (237.0 - lines * 20) / maxi(1, keys.size()))
	for i in keys.size():
		var key: String = keys[i]
		var info := _info(key)
		var button := Button.new()
		button.accessibility_name = "%s, %s HP lost" % [info[0], _hp(taken.sources[key].lost)]
		MENU.link(button)
		button.position = Vector2(left, 151 + drop + spacing * i)
		button.size = Vector2(right - left, spacing - 1)
		button.focus_entered.connect(_select.bind(key))
		button.pressed.connect(_select.bind(key))
		add_child(button)
		buttons[key] = button
		var portrait := PORTRAIT.new(key, info[1])
		portrait.revealed = true
		portrait.size = Vector2.ONE * minf(45, button.size.y)
		portrait.position = Vector2(25, button.size.y / 2) - portrait.size / 2
		button.add_child(portrait)
	queue_redraw()


func selected_button() -> Button:
	return buttons.get(selected)


func _select(key: String) -> void:
	selected = key
	queue_redraw()


static func _info(key: String) -> Array:
	if CODEX.ENEMIES.has(key):
		return CODEX.ENEMIES[key]
	if CODEX.BOSSES.has(key):
		var data: Array = CODEX.BOSSES[key]
		return [data[0].trim_prefix("The "), data[1]]
	return EXTRAS.get(key, EXTRAS.other)


static func _time(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


static func _hp(amount: float) -> String:
	return "<0.1" if amount > 0 and amount < 0.05 else String.num(amount, 1).trim_suffix(".0")


func _text(x: float, y: float, value: String, tint: Color, px := 16, align := 0.0) -> void:
	var font := serif if px > 22 else get_theme_default_font()
	x -= font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * align
	draw_string(font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)


func _draw() -> void:
	if taken.is_empty():
		return
	var center := size.x / 2
	_text(center, 31, "Run stats", MENU.PALE, 36, 0.5)
	_text(center, 58, subtitle, MENU.NOTE, 15, 0.5)
	var half := (size.x - get_theme_default_font().get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x - 56) / 4
	if half > 20:
		for side in [-1, 1]:
			MENU.rule(self, Vector2(center + side * (center - 10 - half), 52), half, MENU.GOLD)
	if drop == 0:
		draw_line(Vector2(616, 80), Vector2(616, 477), MENU.RULE)
	draw_line(Vector2(8, 495), Vector2(right, 495), MENU.RULE)
	_text(9, 101, "Defense", MENU.PALE, 27)
	_text(584, 101, "%d damage dealt" % roundi(dealt), MENU.ICE, 16, 1)
	draw_set_transform(Vector2(0, drop))
	_text(left, 101, "Damage taken", MENU.PALE, 27)
	_text(right, 101, _hp(taken.lost) + " HP lost", MENU.WARNING, 16, 1)
	if buttons.is_empty():
		MENU.seal(self, Vector2((left + right) / 2, 265), MENU.GOLD)
		_text((left + right) / 2, 314, "No damage taken", MENU.PALE, 24, 0.5)
		return
	_text(left, 142, "Select a source", MENU.NOTE, 14)
	_text(right - 62, 142, "HP", MENU.NOTE, 14, 1)
	_text(right - 8, 142, "Share", MENU.NOTE, 14, 1)
	for key in buttons:
		var rect: Rect2 = buttons[key].get_rect()
		rect.position.y -= drop
		var y := rect.get_center().y + 1
		var info := _info(key)
		var lost: float = taken.sources[key].lost
		var share: float = lost / taken.lost
		if key == selected:
			draw_style_box(MENU.box(Color(info[1], 0.10)), rect)
		_text(left + 52, y, info[0], info[1])
		_text(right - 62, y, _hp(lost), MENU.PALE, 16, 1)
		_text(right - 8, y, "<1%" if share < 0.005 else "%d%%" % roundi(share * 100), MENU.NOTE, 15, 1)
		var bar := Rect2(left + 52, y + 6, right - left - 61, 4)
		draw_style_box(MENU.box(Color("#1b3043")), bar)
		bar.size.x = maxf(2, bar.size.x * share)
		draw_style_box(MENU.box(info[1]), bar)
	_breakdown()


func _breakdown() -> void:
	var row: Dictionary = taken.sources[selected]
	var info := _info(selected)
	var attacks: Array = row.attacks.keys()
	attacks.sort_custom(func(a, b): return row.attacks[a] > row.attacks[b])
	var fatal: Dictionary = taken.fatal
	var bottom := 477 if fatal.is_empty() else 433
	var top := minf(bottom - 35 - attacks.size() * 20, maxf(326, buttons.values().back().get_rect().end.y - drop + 10))
	draw_style_box(MENU.box(Color("#0e2134"), MENU.RULE), Rect2(left, top, right - left, bottom - top))
	_text(left + 14, top + 21, info[0], info[1])
	_text(right - 14, top + 21, _hp(row.lost) + " HP", MENU.PALE, 15, 1)
	for i in attacks.size():
		var y := top + 43 + i * 20
		_text(left + 14, y, attacks[i], MENU.SILVER, 15)
		_text(right - 14, y, _hp(row.attacks[attacks[i]]), MENU.SILVER, 15, 1)
	if not fatal.is_empty():
		draw_style_box(MENU.box(Color("#281e27"), Color("#76463b")), Rect2(left, 441, right - left, 40))
		_text(left + 12, 458, "Final blow", MENU.WARNING, 14)
		_text(left + 12, 474, _time(fatal.time), MENU.NOTE, 13)
		_text(right - 12, 466, "%s · %s" % [_info(fatal.source)[0], fatal.attack], MENU.PALE, 15, 1)
