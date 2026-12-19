extends VBoxContainer

const MENU := preload("res://ui/night_menu.gd")
const STYLE := preload("res://ui/ui_style.gd")
const PORTRAIT := preload("res://ui/codex_portrait.gd")
const SPARKS := preload("res://art/wandering_sparks.gd")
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
	"cinder": ["Cinder", Color("#ff9859"),
		"It breaks into two faster sparks when it dies.",
		"Lead the pack into splash damage to catch both sparks."],
	"burrower": ["Burrower", Color("#61ffd1"),
		"It tunnels under your lantern, then dives again if you get away.",
		"Wait for the claws to lock on, then change direction."],
	"giant": ["Charred Giant", Color("#ffbb72"),
		"Its armor blunts small hits. A heavy fist cracks the ground.",
		"Use a Watchlight. Cross the cracks after the molten edge passes."],
}
const BOSSES := {
	"drencher": ["The Drencher", Color("#81ddf9"),
		"It chases your lantern and leaves a trail of dangerous puddles.",
		"Take wide turns so you keep a dry path open."],
	"rainkeeper": ["The Rainkeeper", Color("#99baff"),
		"It marks four spots in a row, then five at half health.",
		"Move when the circle appears. Loop around the pools on your way back."],
	"snuffer": ["The Snuffer", Color("#dfb2ff"),
		"It alternates between aimed volleys and expanding rings of droplets.",
		"Move across the volleys, then slip through a gap in the ring."],
	"smolder": ["The Smoldering One", Color("#ff9757"),
		"It sweeps around your lantern, leaving a trail of spreading fire.",
		"Escape through the gap before the arc closes in. It gets tighter at half health."],
	"furnace": ["The Furnace", Color("#ff984e"),
		"It breathes walls of fire, then locks a Solar Lance on your lantern.",
		"Slip through the gaps. Dodge sideways when the aim locks."],
}

# The Codex can foreshadow rewards before their towers are buildable.
const TOWER_BOSSES := {"tidecaller": "drencher", "stormglass": "rainkeeper", "eclipse": "snuffer", "cindercoil": "smolder", "sunspire": "furnace"}
const TOWERS_PER_PAGE := 9
const TOWERS := {
	"damage": ["Firstlight", Color("#ffcf73"),
		"Fires at the nearest shadow.",
		"Group several near your lantern to boost their damage and fire rate."],
	"pulse": ["Frostbell", Color("#81e6c2"),
		"Slows every enemy in range with each pulse.",
		"Buy one level of each slow upgrade to choose a special effect."],
	"sniper": ["Watchlight", Color("#a8d4ff"),
		"Hits the farthest enemy for triple the base damage of a Firstlight shot.",
		"Far sight prioritizes bosses at 240+ and adds 5% damage per level."],
	"ember": ["Ember Pot", Color("#ffa670"),
		"Lobs a coal at the largest group, favoring closer groups in a tie.",
		"Use a Frostbell to keep the group together until impact."],
	"tidecaller": ["Tidecaller", Color("#84f4e2"),
		"Waves leave damaging pools and push back all but bosses.",
		"Overlapping pools give smaller gains."],
	"stormglass": ["Stormglass", Color("#92baff"),
		"Fires three crystals per reload. Each forms a cloud of chain lightning.",
		"Slow foes to land more strikes."],
	"eclipse": ["Eclipse", Color("#c591ff"),
		"A black hole gathers shadows without hurting them. Bosses are immune.",
		"Pair with Ember Pot or Stormglass."],
	"cindercoil": ["Cindercoil", Color("#ffac64"),
		"Sweeps through a pack. Its trail ignites shadows for another second.",
		"Wildfire can ignite three more foes."],
	"sunspire": ["Sunspire", Color("#ffdb77"),
		"Targets the foe with the most HP. Its beam builds power over time.",
		"Stay close to focus faster."],
}
const EVENTS := {
	E.SWARM: ["Firefly Swarm", NIGHT.GOLD, "A golden swarm drifts across the clearing.",
		"Stay inside its circle to earn 4 extra energy per second."],
	E.STAR: ["Shooting Star", Color("#ffbe88"), "A star falls into the forest and quickly fades.",
		"Reach it after it lands to double turret speed for 8 seconds."],
	E.SPIRIT: ["Wandering Spirit", NIGHT.MINT, "Protect the spirit until it crosses. Earn 60 energy.",
		"It follows you for 60s, healing 3% of max HP every 5s."],
	E.ECLIPSE: ["Lunar Eclipse", Color("#bcacff"), "Passive energy doubles as the clearing darkens.",
		"Pursuers or Cinder packs appear 40% more often."],
	E.BLOOD: ["Blood Moon", Color("#ff887e"), "The forest turns red and twice as many Pursuers appear.",
		"Lower your lantern’s brightness to thin the crowd."],
}
const FORECASTS := {
	S.MOON: ["Earn 25% more passive energy throughout the night.",
		"Pursuers, Chargers, Cinders and fragments gain 15% HP."],
	S.STORM: ["Lightning strikes groups of shadows every 10 to 16 seconds.",
		"Each bolt deals 18 damage. Bosses are immune."],
	S.FIREFLIES: ["Powerups appear 25% more often. Firefly swarms are more common.",
		"Follow the moving circle to gather extra energy."],
	S.METEORS: ["Shooting stars fall earlier and more often.",
		"Watch where they land and move there before they fade."],
	S.SPIRIT_MIST: ["A wandering spirit leads the night and returns regularly.",
		"Keep it safe for 17s to earn energy and a healing companion."],
	S.VEILED_MOON: ["Lunar eclipses start early and return throughout the night.",
		"For 30s, earn double passive energy as more shadows arrive."],
}

var tabs := GridContainer.new()
var pages := MarginContainer.new()
var powerups := preload("res://screens/powerups_page.gd").new()
var selected: Button
var rows := {}
var sections := []
var tower_page := 0
var tower_rows: Array[Control] = []
var page_counter: Label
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
	_add_section("Enemies", _entries(ENEMIES, "encountered", 88))
	_add_section("Bosses", _entries(BOSSES, "encountered", 88))
	var events := {}
	for kind in EVENTS:
		events[NIGHT.event_key(kind)] = EVENTS[kind]
	_add_section("Forest events", _entries(events, "witnessed", 80))
	var forecasts := {}
	for sky in FORECASTS:
		forecasts[NIGHT.forecast_key(sky)] = [NIGHT.NAMES[sky], FORECAST.SKY[sky]] + FORECASTS[sky]
	_add_section("Forecasts", _entries(forecasts, "played", 70))
	_add_section("Towers", _entries(TOWERS, "unlocked", 47))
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
		var tower := TOWERS.has(key)
		if tower:
			if tower_rows.size() % TOWERS_PER_PAGE != 0:
				row.draw.connect(_divider.bind(row))
			tower_rows.append(row)
		else:
			row.size_flags_vertical = SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 16)
		page.add_child(row)
		var portrait := PORTRAIT.new(key, entry[1])
		portrait.tinted_lock = key in TOWER_BOSSES
		row.add_child(portrait)
		var info := BoxContainer.new()
		info.vertical = not tower
		info.size_flags_horizontal = SIZE_EXPAND_FILL
		info.size_flags_vertical = SIZE_SHRINK_CENTER
		info.add_theme_constant_override("separation", 2 if height < 100 else 5)
		row.add_child(info)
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
		var copy := info
		var sparks: SPARKS
		if tower:
			line.vertical = true
			line.add_theme_constant_override("separation", 1)
			line.size_flags_vertical = SIZE_SHRINK_CENTER
			var slot := Control.new()
			slot.custom_minimum_size.y = 14
			line.add_child(slot)
			sparks = SPARKS.new(true)
			sparks.position.y = 7
			slot.add_child(sparks)
			copy = VBoxContainer.new()
			copy.size_flags_horizontal = SIZE_EXPAND_FILL
			copy.add_theme_constant_override("separation", 3)
			info.add_child(copy)
		copy.add_child(STYLE.label(entry[2], 16, MENU.SILVER))
		var tip := STYLE.label(entry[3], 15, MENU.GOLD)
		copy.add_child(tip)
		var unknown := STYLE.label("Unplayed" if key.begins_with("forecast.") else "Unseen", 19, MENU.NOTE)
		unknown.size_flags_horizontal = SIZE_EXPAND_FILL
		unknown.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(unknown)
		rows[key] = {"portrait": portrait, "info": info, "unknown": unknown, "tip": tip, "line": line, "sparks": sparks}
	if entries == TOWERS and tower_rows.size() > TOWERS_PER_PAGE:
		_add_tower_navigation(progress)
	return page


func _divider(row: Control) -> void:
	row.draw_line(Vector2(0, -2), Vector2(row.size.x, -2), Color(MENU.RULE, 0.14))


func _add_tower_navigation(progress: Label) -> void:
	var bar := HBoxContainer.new()
	progress.get_parent().add_child(bar)
	bar.get_parent().move_child(bar, 0)
	progress.reparent(bar)
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	progress.size_flags_horizontal = SIZE_EXPAND_FILL
	progress.size_flags_vertical = SIZE_SHRINK_CENTER
	page_counter = STYLE.label("", 15, MENU.SILVER)
	page_counter.autowrap_mode = TextServer.AUTOWRAP_OFF
	page_counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for direction in [-1, 1]:
		var button := Button.new()
		button.text = "‹" if direction < 0 else "›"
		button.accessibility_name = "Previous towers" if direction < 0 else "Next towers"
		MENU.option(button)
		button.custom_minimum_size = Vector2(44, 36)
		button.pressed.connect(_turn_page.bind(direction))
		bar.add_child(button)
		if direction < 0:
			bar.add_child(page_counter)
	_turn_page(0)


func _turn_page(step: int) -> void:
	var count := ceili(float(tower_rows.size()) / TOWERS_PER_PAGE)
	tower_page = posmod(tower_page + step, count)
	page_counter.text = "  %d / %d  " % [tower_page + 1, count]
	for i in tower_rows.size():
		tower_rows[i].visible = i / TOWERS_PER_PAGE == tower_page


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
				row.info.vertical = touch
				row.info.add_theme_constant_override("separation", 4 if touch else 16)
				row.line.custom_minimum_size.x = 0 if touch else 164
				known = key not in TOWER_BOSSES or key in game.unlocked_towers
				row.sparks.tier = game.UPGRADES.trim_tier(key, levels) if known else 0
				row.sparks.get_parent().visible = row.sparks.tier > 0
				if key in TOWER_BOSSES:
					var regions := PackedStringArray()
					for id in game.forests.REGIONS:
						if game.forests.REGIONS[id].playable and game.forests.has_advantage(key, id):
							regions.append(game.forests.REGIONS[id].title)
					row.tip.text = TOWERS[key][3]
					if not regions.is_empty():
						row.tip.text += "   ·   %s in %s" % [game.forests.advantage_text(key), " and ".join(regions)]
				if not known:
					var boss: String = TOWER_BOSSES[key]
					row.unknown.text = "Defeat " + BOSSES[boss][0].replace("The ", "the ") if game.encounters.seen.has(boss) else "Locked"
			row.info.visible = known
			row.unknown.visible = not known
			row.portrait.revealed = known
			var portrait_width := 70 if key in TOWERS else 178
			row.portrait.custom_minimum_size = Vector2(84, 108) if touch else Vector2(portrait_width, section.height)
			if known:
				count += 1
		section.progress.text = "%d / %d %s" % [count, section.keys.size(), section.verb]
