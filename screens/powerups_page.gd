extends VBoxContainer

const MENU := preload("res://ui/night_menu.gd")
const STYLE := preload("res://ui/ui_style.gd")
const PICKUPS := preload("res://game/run_pickups.gd")
const K := PICKUPS.Kind
const EFFECTS := {
	K.KINDLING: "Double your passive energy gain.",
	K.FLARE: "Clear nearby shadows instantly. Bosses take 16 damage.",
	K.SENTINEL: "Summon a fast turret where you stand. Each shot deals at least 4 damage.",
	K.STILLNESS: "Freeze all enemies, even bosses. Keep dodging shots already in flight.",
	K.OVERCHARGE: "All your turrets fire twice as fast.",
	K.TWIN: "A ghost lantern flies to the largest group of unboosted towers and boosts them.",
	K.THUNDER: "Lightning hits groups of shadows for 18 damage every 1.2 seconds.",
	K.FIREFLIES: "Five lights orbit you. Each hit deals 3 damage + 1.5 per Damage level, even to bosses.",
	K.AFTERGLOW: "Boosts linger for 3 seconds after you leave.",
	K.WILDFIRE: "Leave a burning trail for shadows to cross.",
	K.GUARDIAN: "Each of three shields blocks a hit and protects you for half a second.",
	K.BLACK_HOLE: "The core burns enemies. Giants drift slowly and brace to slam. Bosses are immune.",
}
var progress := STYLE.label("", 16, MENU.GOLD)
var grid := GridContainer.new()


func _ready() -> void:
	name = "PowerupsPage"
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(progress)
	add_theme_constant_override("separation", 12)
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 10)
	add_child(grid)
	for kind in K.values():
		var row := HBoxContainer.new()
		row.size_flags_horizontal = SIZE_EXPAND_FILL
		row.custom_minimum_size.y = 68
		row.add_theme_constant_override("separation", 10)
		grid.add_child(row)
		var badge := Control.new()
		badge.custom_minimum_size.x = 58
		badge.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_child(badge)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = SIZE_EXPAND_FILL
		info.size_flags_vertical = SIZE_SHRINK_CENTER
		info.add_theme_constant_override("separation", 1)
		row.add_child(info)
		var line := HBoxContainer.new()
		info.add_child(line)
		var title := STYLE.label(PICKUPS.NAMES[kind], 17, PICKUPS.COLORS[kind])
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(title)
		var duration := STYLE.label(_duration(kind), 14, MENU.NOTE)
		duration.autowrap_mode = TextServer.AUTOWRAP_OFF
		duration.size_flags_vertical = SIZE_SHRINK_CENTER
		line.add_child(duration)
		info.add_child(STYLE.label(EFFECTS[kind], 14, MENU.SILVER))
		info.hide()
		badge.draw.connect(_draw_badge.bind(badge, kind, info))


func _duration(kind: int) -> String:
	match kind:
		K.FLARE: return "Instant"
		K.KINDLING: return "%ds" % PICKUPS.KINDLING_DURATION
		K.SENTINEL: return "%ds" % PICKUPS.SENTINEL_SCRIPT.DURATION
		K.STILLNESS: return "%ds" % PICKUPS.STILLNESS_DURATION
		K.GUARDIAN: return "Up to %ds" % PICKUPS.DURATIONS[kind]
		_: return "%ds" % PICKUPS.DURATIONS[kind]


func refresh(discovered: Array[String], touch: bool) -> void:
	grid.columns = 1 if touch else 2
	progress.text = "%d / %d discovered" % [discovered.size(), K.size()]
	if discovered.is_empty():
		progress.text += "   ·   Collect powerups in the forest to reveal them."
	for kind in K.values():
		var row := grid.get_child(kind)
		var revealed: bool = K.find_key(kind) in discovered
		if row.get_child(1).visible != revealed:
			row.get_child(1).visible = revealed
			row.get_child(0).queue_redraw()


func _draw_badge(badge: Control, kind: int, info: Control) -> void:
	var center := badge.size * 0.5
	var tint: Color = PICKUPS.COLORS[kind] if info.visible else MENU.NOTE
	if not info.visible:
		badge.draw_circle(center, 21, MENU.RULE, false, 1.5, true)
		badge.draw_string(ThemeDB.fallback_font, center + Vector2(-12, 7), "?", HORIZONTAL_ALIGNMENT_CENTER, 24, 19, tint)
		MENU.rule(badge, Vector2(132, center.y), 64, Color(tint, 0.45))
		return
	badge.draw_texture_rect(MENU.GLOW, Rect2(center - Vector2(45, 45), Vector2(90, 90)), false, Color(tint, 0.44))
	badge.draw_circle(center, 24, PICKUPS.INK, true, -1, true)
	badge.draw_circle(center, 24, Color(tint, 0.8), false, 1.6, true)
	var tile := PICKUPS.ICONS.get_height()
	badge.draw_texture_rect_region(PICKUPS.ICONS, Rect2(center - Vector2(19, 19), Vector2(38, 38)), Rect2(kind * tile, 0, tile, tile))
