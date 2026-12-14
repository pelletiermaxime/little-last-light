extends VBoxContainer

const MENU := preload("res://ui/night_menu.gd")
const STYLE := preload("res://ui/ui_style.gd")
const PORTRAIT := preload("res://ui/codex_portrait.gd")
const NIGHT := preload("res://game/forest_night.gd")
const FORECAST := preload("res://ui/forecast_picker.gd")
const E := NIGHT.Event
const S := NIGHT.Skies
const ENEMIES := {
	"pursuer": ["Pursuer", Color("#c9a8ff"),
		"It follows the lantern wherever you go. Longer horns mean a tougher shadow.",
		"It turns slowly. Double back and lead it past your turrets."],
	"charger": ["Charger", Color("#ffbc78"),
		"It spreads its wings and tracks your lantern before rushing in a straight line.",
		"When the dotted line turns solid, step sideways."],
}
const BOSSES := {
	"drencher": ["The Drencher", Color("#81ddf9"),
		"It chases your lantern and leaves a trail of dangerous puddles.",
		"Take wide turns so you keep a dry path open."],
	"rainkeeper": ["The Rainkeeper", Color("#99baff"),
		"It marks the ground beneath you for three splashes in a row.",
		"Keep moving until the last splash. The pools linger."],
	"snuffer": ["The Snuffer", Color("#dfb2ff"),
		"It alternates between aimed volleys and expanding rings of droplets.",
		"Move across the volleys, then slip through a gap in the ring."],
}

const EVENTS := {
	E.SWARM: ["Firefly Swarm", NIGHT.GOLD, "A golden swarm drifts across the clearing.",
		"Stay inside its circle to earn 4 extra energy per second."],
	E.STAR: ["Shooting Star", Color("#ffbe88"), "A star falls into the forest and quickly fades.",
		"Reach it after it lands to double turret speed for 10 seconds."],
	E.SPIRIT: ["Wandering Spirit", NIGHT.MINT, "Some Pursuers turn to chase a passing spirit.",
		"Protect it until it crosses the clearing to earn 60 energy."],
	E.ECLIPSE: ["Lunar Eclipse", Color("#bcacff"), "Passive energy doubles as the clearing darkens.",
		"Pursuers appear 40% more often. Stay close to your turrets."],
	E.BLOOD: ["Blood Moon", Color("#ff887e"), "The forest turns red and twice as many Pursuers appear.",
		"Lower your lantern’s brightness to thin the crowd."],
}
const FORECASTS := {
	S.MOON: ["Earn 25% more passive energy throughout the night.",
		"Pursuers and Chargers have 15% more health."],
	S.STORM: ["Lightning strikes groups of shadows every 10 to 16 seconds.",
		"Each bolt deals 18 damage. Bosses are immune."],
	S.FIREFLIES: ["Powerups appear 25% more often. Firefly swarms are more common.",
		"Follow the moving circle to gather extra energy."],
	S.METEORS: ["Shooting stars fall earlier and more often.",
		"Watch where they land and move there before they fade."],
}

var tabs := GridContainer.new()
var pages := MarginContainer.new()
var powerups := preload("res://screens/powerups_page.gd").new()
var selected: Button
var rows := {}
var sections := []
var active_style := MENU.box(Color("#342b23"), MENU.GOLD)
var idle_style := MENU.box(Color("#11263b"), Color("#254158"))


func _ready() -> void:
	name = "CodexPage"
	add_theme_constant_override("separation", 12)
	tabs.columns = 5
	tabs.add_theme_constant_override("h_separation", 8)
	tabs.add_theme_constant_override("v_separation", 6)
	add_child(tabs)
	add_child(pages)
	_add_section("Powerups", powerups)
	_add_section("Enemies", _entries(ENEMIES))
	_add_section("Bosses", _entries(BOSSES))
	var events := {}
	for kind in EVENTS:
		events[NIGHT.event_key(kind)] = EVENTS[kind]
	_add_section("Forest events", _entries(events, "witnessed", 80))
	var forecasts := {}
	for sky in FORECASTS:
		forecasts[NIGHT.forecast_key(sky)] = [NIGHT.NAMES[sky], FORECAST.SKY[sky]] + FORECASTS[sky]
	_add_section("Forecasts", _entries(forecasts, "played", 105))
	select(0)


func _add_section(title: String, page: Control) -> void:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 42
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	MENU.option(button, 4)
	button.pressed.connect(select.bind(tabs.get_child_count()))
	tabs.add_child(button)
	pages.add_child(page)


func select(index: int) -> void:
	selected = tabs.get_child(index)
	for button: Button in tabs.get_children():
		var active := button == selected
		button.add_theme_stylebox_override("normal", active_style if active else idle_style)
		button.add_theme_color_override("font_color", MENU.GOLD if active else MENU.SILVER)
		pages.get_child(button.get_index()).visible = active


func _entries(entries: Dictionary, verb := "encountered", height := 130) -> VBoxContainer:
	var page := VBoxContainer.new()
	var progress := STYLE.label("", 16, MENU.GOLD)
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(progress)
	sections.append({"keys": entries.keys(), "progress": progress, "verb": verb, "height": height})
	for key in entries:
		var entry: Array = entries[key]
		var row := HBoxContainer.new()
		row.size_flags_vertical = SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 16)
		page.add_child(row)
		var portrait := PORTRAIT.new(key, entry[1])
		row.add_child(portrait)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = SIZE_EXPAND_FILL
		info.size_flags_vertical = SIZE_SHRINK_CENTER
		info.add_theme_constant_override("separation", 2 if height < 100 else 5)
		row.add_child(info)
		var title := STYLE.label(entry[0], 22 if height < 100 else 25, entry[1])
		title.add_theme_font_override("font", MENU.serif())
		var line := HBoxContainer.new()
		info.add_child(line)
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(title)
		if key.begins_with("event."):
			var duration := STYLE.label("%ds" % NIGHT.EVENT_SECONDS[NIGHT.Event[key.get_slice(".", 1)]], 15, MENU.NOTE)
			duration.autowrap_mode = TextServer.AUTOWRAP_OFF
			duration.size_flags_vertical = SIZE_SHRINK_CENTER
			line.add_child(duration)
		info.add_child(STYLE.label(entry[2], 16, MENU.SILVER))
		info.add_child(STYLE.label(entry[3], 15, MENU.GOLD))
		var unknown := STYLE.label("Unplayed" if key.begins_with("forecast.") else "Unseen", 19, MENU.NOTE)
		unknown.size_flags_horizontal = SIZE_EXPAND_FILL
		unknown.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(unknown)
		rows[key] = {"portrait": portrait, "info": info, "unknown": unknown}
	return page


func refresh(game: Node, touch: bool) -> void:
	# Reserve the full spread on desktop so the tabs and Back never move.
	var width := get_viewport_rect().size.x
	tabs.columns = (2 if width < 470 else 3) if touch and width < 650 else 5
	pages.custom_minimum_size.y = 0 if touch else 494
	powerups.refresh(game.pickups.discovered, touch)
	for section in sections:
		var count := 0
		for key in section.keys:
			var row: Dictionary = rows[key]
			var known: bool = game.encounters.seen.has(key)
			row.info.visible = known
			row.unknown.visible = not known
			row.portrait.revealed = known
			row.portrait.custom_minimum_size = Vector2(84, 108) if touch else Vector2(178, section.height)
			if known:
				count += 1
		section.progress.text = "%d / %d %s" % [count, section.keys.size(), section.verb]
