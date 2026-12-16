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

# The Codex can foreshadow rewards before their towers are buildable.
const TOWER_BOSSES := {"tidecaller": "drencher", "stormglass": "rainkeeper", "eclipse": "snuffer"}
const TOWERS := {
	"damage": ["Damage turret", Color("#ffcf73"),
		"Fires at the nearest shadow. Stay close to boost its damage and fire rate.",
		"Cluster a few around your lantern so you can boost them together."],
	"pulse": ["Slow turret", Color("#81e6c2"),
		"Sends out a pulse that slows every enemy in range.",
		"Buy one level of each slow upgrade to choose a special pulse effect."],
	"sniper": ["Watchlight", Color("#a8d4ff"),
		"Hits the farthest enemy in range with three times the power of a basic shot.",
		"Pair it with a Damage turret to catch shadows that slip past."],
	"ember": ["Ember Pot", Color("#ffa670"),
		"Lobs a coal at the largest group, favoring closer groups in a tie.",
		"Place a Slow turret nearby to keep the crowd together until the coal lands."],
	"tidecaller": ["Tidecaller", Color("#84f4e2"),
		"The Drencher’s wave leaves damaging pools and pushes back all but bosses.",
		"Line up shadows for the wave. Overlapping pools deal less damage per tower."],
	"stormglass": ["Stormglass", Color("#92baff"),
		"Launches three crystals before reloading. Each forms a rain cloud that chains lightning through shadows below.",
		"Slow shadows under a cloud so they take more strikes."],
	"eclipse": ["Eclipse", Color("#c591ff"), "", ""],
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
	_add_section("Towers", _entries(TOWERS, "unlocked", 62))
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
		portrait.tinted_lock = key in TOWER_BOSSES
		row.add_child(portrait)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = SIZE_EXPAND_FILL
		info.size_flags_vertical = SIZE_SHRINK_CENTER
		info.add_theme_constant_override("separation", 2 if height < 100 else 5)
		row.add_child(info)
		var tower := TOWERS.has(key)
		var title := STYLE.label(entry[0], 22 if height < 100 else 25, entry[1])
		title.add_theme_font_override("font", MENU.serif())
		var line := BoxContainer.new()
		info.add_child(line)
		title.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(title)
		if key.begins_with("event."):
			var duration := STYLE.label("%ds" % NIGHT.EVENT_SECONDS[NIGHT.Event[key.get_slice(".", 1)]], 15, MENU.NOTE)
			duration.autowrap_mode = TextServer.AUTOWRAP_OFF
			duration.size_flags_vertical = SIZE_SHRINK_CENTER
			line.add_child(duration)
		var description := STYLE.label(entry[2], 16, MENU.SILVER)
		if tower:
			line.add_theme_constant_override("separation", 12)
			title.autowrap_mode = TextServer.AUTOWRAP_OFF
			title.size_flags_horizontal = SIZE_SHRINK_BEGIN
			description.size_flags_horizontal = SIZE_EXPAND_FILL
			description.size_flags_vertical = SIZE_SHRINK_CENTER
			line.add_child(description)
		else:
			info.add_child(description)
		info.add_child(STYLE.label(entry[3], 15, MENU.GOLD))
		var unknown := STYLE.label("Unplayed" if key.begins_with("forecast.") else "Unseen", 19, MENU.NOTE)
		unknown.size_flags_horizontal = SIZE_EXPAND_FILL
		unknown.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(unknown)
		rows[key] = {"portrait": portrait, "info": info, "unknown": unknown, "line": line}
	return page


func refresh(game: Node, touch: bool) -> void:
	# Reserve the full spread on desktop so the tabs and Back never move.
	var width := get_viewport_rect().size.x
	tabs.columns = (2 if width < 470 else 3) if touch and width < 820 else tabs.get_child_count()
	pages.custom_minimum_size.y = 0 if touch else 494
	powerups.refresh(game.pickups.discovered, touch)
	var levels: Dictionary = game.upgrade_levels()
	for section in sections:
		var count := 0
		for key in section.keys:
			var row: Dictionary = rows[key]
			var known: bool = game.encounters.seen.has(key)
			if key in TOWERS:
				row.line.vertical = touch
				known = key not in TOWER_BOSSES or key in game.unlocked_towers
				row.portrait.trim_tier = game.UPGRADES.trim_tier(key, levels) if known else 0
				if not known:
					var boss: String = TOWER_BOSSES[key]
					row.unknown.text = "Defeat " + BOSSES[boss][0].replace("The ", "the ") if game.encounters.seen.has(boss) else "Locked"
			row.info.visible = known
			row.unknown.visible = not known
			row.portrait.revealed = known
			var portrait_width := 104 if key in TOWERS else 178
			row.portrait.custom_minimum_size = Vector2(84, 108) if touch else Vector2(portrait_width, section.height)
			if known:
				count += 1
		section.progress.text = "%d / %d %s" % [count, section.keys.size(), section.verb]
