extends BoxContainer

const MENU = preload("res://ui/night_menu.gd")
const CODEX = preload("res://screens/codex_page.gd")
const UPGRADES = preload("res://game/upgrade_groups.gd")
const GROUPS := UPGRADES.GROUPS
# Name, effect in the clearing, display format.
const ITEMS := {
	"health": ["Lantern health", "Survive more hits before your light goes out.", "%.0f HP"],
	"energy": ["Energy gain", "Earn more energy over time and from bosses.", "+%.0f%%"],
	"proximity": ["Proximity", "Boost nearby towers’ damage and fire rate.", "×%.1f"],
	"fleetfoot": ["Fleetfoot", "Move faster to dodge attacks and reach your towers.", "%.0f px/s"],
	"damage": ["Damage", "Raise base damage for every attacking tower.", "%.1f"],
	"fire_rate": ["Fire rate", "Increase base shots per second for all attacking towers.", "%.2f/s"],
	"reach": ["Long wick", "Reach shadows farther from the turret.", "%.0f"],
	"quickfire": ["Quick spark", "Increase this turret’s firing speed.", "+%.0f%%"],
	"close_guard": ["Close guard", "Deal extra damage within 110 of the turret.", "+%.0f%%"],
	"slow_rate": ["Pulse interval", "Send slowing pulses more often.", "%.2fs"],
	"slow_strength": ["Slow strength", "Cut the speed of every shadow in the pulse.", "%.0f%%"],
	"slow_duration": ["Slow duration", "Keep shadows slowed longer.", "%.2fs"],
	"long_lens": ["Long lens", "Extend the Watchlight’s range.", "%.0f"],
	"reload": ["Quick shutter", "Increase the Watchlight’s firing speed.", "+%.0f%%"],
	"far_sight": ["Far sight", "At 240+ range, deal extra damage and target bosses first.", "+%.0f%%"],
	"splash": ["Blast radius", "Catch more shadows in each blast.", "%.0f"],
	"lob": ["Swift coals", "Shorten the flight time of each coal.", "%.2fs"],
	"hot_core": ["Hot core", "Deal extra damage in the inner half of the blast.", "+%.0f%%"],
	"undertow": ["Ebb and Flow", "Waves hit again on the way back for 20% damage per rank.", "%.0f%%"],
	"high_tide": ["High Tide", "Sweep a wider path through the crowd.", "%.0f"],
	"rising_waters": ["Rising Waters", "Keep damaging pools on the ground longer.", "%.1fs"],
	"gravity": ["Gravity", "Pull shadows into orbit faster.", "+%.0f%%"],
	"event_horizon": ["Event Horizon", "Catch shadows farther from the black hole.", "%.0f"],
	"convergence": ["Convergence", "Focus the Solar Lance faster on each target.", "+%.0f%%"],
	"radiance": ["Radiance", "Raise the fully focused beam’s damage relative to Firstlight.", "×%.1f"],
	"afterglow": ["Afterglow", "Keep some focus if the beam finds a new target within 1s.", "%.0f%%"],
	"longcoil": ["Longcoil", "Reach farther and sweep a wider arc.", "%.0f px"],
	"inferno": ["Inferno", "Leave a wider trail that burns longer.", "%.1fs"],
	"wildfire": ["Wildfire", "Foes killed while burning spread fire for 1s. Sparks jump only once.", "%.0f px"],
	"singularity": ["Singularity", "Keep the black hole active longer.", "%.2fs"],
	"conduction": ["Conduction", "Let each strike jump to one more shadow.", "%.0f jumps"],
	"downpour": ["Downpour", "Widen each cloud’s reach to catch more shadows.", "%.0f"],
	"thunderhead": ["Thunderhead", "Keep each storm alive for one more strike.", "%.1fs"],
}

var prep
var game
var category := "lantern"
var selected := "health"
var tabs := {}
var buttons := {}
var portraits := {}
var sparks := {}
var sidebar := GridContainer.new()
var details := VBoxContainer.new()
var preview := preload("res://ui/upgrade_preview.gd").new()
var levels := {}
var affordable := {}
var last_state := []
var compact := false
var active_style := MENU.box(Color("#2e2a24"), MENU.GOLD)
var idle_style := MENU.box(Color("#0b1b2d"))
var active_row := MENU.box(Color("#172e42"), Color("#7495a9"))
var face := MENU.serif()


func setup(owner_ui: CanvasLayer) -> void:
	prep = owner_ui
	game = prep.main
	add_theme_constant_override("separation", 20)
	add_child(sidebar)
	sidebar.add_theme_constant_override("v_separation", 3)
	sidebar.size_flags_vertical = SIZE_SHRINK_BEGIN
	add_child(details)
	details.size_flags_horizontal = SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 9)
	details.add_child(preview)
	preview.size_flags_vertical = SIZE_EXPAND_FILL
	buttons = {"health": prep.build.health_button, "energy": prep.energy_button,
		"proximity": prep.proximity_button, "damage": prep.build.damage_button,
		"fire_rate": prep.build.rate_button, "splash": prep.splash_button}
	buttons.merge(prep.slow_buttons)
	buttons.merge(prep.tide_buttons)
	for key in GROUPS:
		if key in ["lantern", "damage"]:
			var caption := Label.new()
			caption.text = "GENERAL" if key == "lantern" else "TOWERS"
			MENU.section(caption)
			caption.add_theme_font_size_override("font_size", 13)
			sidebar.add_child(caption)
		_add_tab(key)
		for kind in GROUPS[key]:
			_add_item(kind)
	details.add_child(prep.pulse_options)


func _add_tab(key: String) -> void:
	var tab := Button.new()
	tabs[key] = tab
	sidebar.add_child(tab)
	tab.custom_minimum_size.y = 44
	tab.size_flags_horizontal = SIZE_EXPAND_FILL
	MENU.option(tab)
	tab.draw.connect(_paint_tab.bind(key))
	tab.focus_entered.connect(select.bind(key))
	tab.pressed.connect(select.bind(key))
	if key in CODEX.TOWERS:
		var portrait := CODEX.PORTRAIT.new(key, CODEX.TOWERS[key][1])
		portraits[key] = portrait
		portrait.tinted_lock = true
		portrait.position = Vector2(7, 2)
		portrait.size = Vector2(40, 40)
		tab.add_child(portrait)
		var marker := CODEX.SPARKS.new(true)
		sparks[key] = marker
		marker.position = Vector2(55, 33)
		tab.add_child(marker)


func _add_item(kind: String) -> void:
	if not buttons.has(kind):
		buttons[kind] = Button.new()
	var button: Button = buttons[kind]
	if button.get_parent():
		button.reparent(details)
	else:
		details.add_child(button)
		button.pressed.connect(game.buy_upgrade.bind(kind))
	button.text = ""
	button.set_meta("upgrade_kind", kind)
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	MENU.option(button)
	button.focus_entered.connect(inspect.bind(kind))
	button.mouse_entered.connect(inspect.bind(kind))
	button.draw.connect(_paint_item.bind(kind))


func _title(key: String) -> String:
	if key == "lantern": return "Lantern"
	if key == "all": return "All towers"
	return CODEX.TOWERS[key][0]


func _color(key: String) -> Color:
	return CODEX.TOWERS[key][1] if key in CODEX.TOWERS else MENU.GOLD


func select(key: String) -> void:
	if key == category or tabs[key].disabled:
		return
	category = key
	selected = GROUPS[key][0]
	refresh(prep.using_touch())
	if prep.using_touch():
		prep.touch_scroll.call_deferred("ensure_control_visible", preview)


func inspect(kind: String) -> void:
	if kind not in GROUPS[category] or kind == selected:
		return
	buttons[selected].queue_redraw()
	selected = kind
	buttons[selected].queue_redraw()
	_show_preview()


func value(kind: String, extra := 0) -> float:
	match kind:
		"health": return game.lantern_max_health(extra)
		"energy": return game.energy_bonus(game.energy_level + extra)
		"proximity": return game.proximity_multiplier(extra)
		"fleetfoot": return game.lantern_speed(extra)
		"damage": return game.turret_damage(extra)
		"fire_rate": return game.turret_shots_per_second(extra)
		"slow_rate": return game.slow_interval(extra)
		"slow_strength": return game.slow_strength(extra) * 100
		"slow_duration": return game.slow_duration(extra)
		"splash": return game.splash_radius(extra)
		"undertow", "high_tide", "rising_waters": return game.tide_stat(kind, extra)
		"convergence": return (game.sun_stat(kind, extra) - 1.0) * 100
		"radiance": return game.sun_stat(kind, extra)
		"afterglow": return game.sun_stat(kind, extra) * 100
		"longcoil", "inferno", "wildfire": return game.coil_stat(kind, extra)
		"gravity": return (game.eclipse_stat(kind, extra) - 1.0) * 100
		"event_horizon", "singularity": return game.eclipse_stat(kind, extra)
		"conduction", "downpour", "thunderhead": return game.storm_stat(kind, extra)
		"reach", "long_lens", "lob": return game.specialist_stat(kind, extra)
		_: return game.specialist_stat(kind, extra) * 100


func _stat(kind: String, extra := 0) -> String:
	if kind == "wildfire":
		var count: int = game.CINDERCOIL.spread_count(game.coil_levels.wildfire + extra)
		return "%d × %d px" % [count, value(kind, extra)] if count else "Off"
	return ITEMS[kind][2] % value(kind, extra)


func _show_preview() -> void:
	preview.configure(self, _title(category), _color(category), ITEMS[selected][1])


func refresh(touch: bool) -> void:
	var next_levels: Dictionary = game.upgrade_levels()
	var state := [next_levels, game.banked_energy, game.assists.cheap_upgrades, game.pulse_effect,
		category, prep.build.placing, is_visible_in_tree(), touch, get_viewport_rect().size]
	if last_state == state:
		return
	last_state = state
	levels = next_levels
	compact = touch and get_viewport_rect().size.x < 750
	vertical = compact
	preview.custom_minimum_size.y = 220 if touch else 180
	custom_minimum_size.y = 0 if touch else 524
	sidebar.columns = 2 if compact and get_viewport_rect().size.x >= 490 else 1
	sidebar.custom_minimum_size.x = 0 if compact else 224
	for child in sidebar.get_children():
		if child is Label:
			child.visible = not compact
	for key in tabs:
		var tab: Button = tabs[key]
		var locked: bool = key in CODEX.TOWER_BOSSES and key not in game.unlocked_towers
		tab.disabled = locked
		tab.focus_mode = FOCUS_NONE if locked else FOCUS_ALL
		tab.accessibility_name = "Locked" if locked else _title(key)
		if portraits.has(key):
			portraits[key].revealed = not locked
			sparks[key].tier = 0 if locked else UPGRADES.trim_tier(key, levels)
		tab.add_theme_stylebox_override("normal", active_style if key == category else idle_style)
		affordable[key] = false
		for kind in GROUPS[key]:
			var button: Button = buttons[kind]
			button.visible = key == category and is_visible_in_tree()
			if locked:
				continue
			var full: bool = levels[kind] >= game.upgrade_cap(kind)
			var price := int(game.upgrade_cost(kind))
			button.disabled = prep.build.placing or full or game.banked_energy < price
			button.custom_minimum_size.y = 68 if touch else 62
			var cost := "MAX" if full else "%s → %s · %d energy" % [_stat(kind), _stat(kind, 1), price]
			button.accessibility_name = "%s · %s · %s" % [ITEMS[kind][0], ITEMS[kind][1], cost]
			if not button.disabled:
				affordable[key] = true
			button.queue_redraw()
		tab.queue_redraw()
	var unlocked: bool = game.pulse_unlocked()
	prep.pulse_options.visible = category == "pulse"
	prep.pulse_heading.text = "Pulse effects   ·   Switch freely" if unlocked else "Buy one level of each slow upgrade to unlock pulse effects"
	prep.pulse_heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prep.pulse_options.get_child(1).columns = 1 if compact else 3
	for id in prep.effects:
		prep.effects[id].disabled = not unlocked
		prep.effects[id].set_pressed_no_signal(unlocked and game.pulse_effect == id)
	if is_visible_in_tree():
		_show_preview()
		_neighbors()


func _neighbors() -> void:
	var available := tabs.values().filter(func(tab): return not tab.disabled)
	var items: Array = GROUPS[category].map(func(kind): return buttons[kind])
	var back: Button = prep.back_button
	for i in available.size():
		var tab: Button = available[i]
		tab.focus_neighbor_top = tab.get_path_to(available[maxi(0, i - 1)])
		tab.focus_neighbor_bottom = tab.get_path_to(available[i + 1] if i + 1 < available.size() else back)
		tab.focus_neighbor_right = tab.get_path_to(items[0])
		tab.focus_neighbor_left = tab.get_path_to(tab)
	for i in items.size():
		var button: Button = items[i]
		button.focus_neighbor_top = button.get_path_to(items[maxi(0, i - 1)])
		button.focus_neighbor_bottom = button.get_path_to(items[i + 1] if i + 1 < items.size() else back)
		button.focus_neighbor_left = button.get_path_to(tabs[category])
		button.focus_neighbor_right = button.get_path_to(button)
	if category == "pulse":
		var options: Array = prep.effects.values()
		items.back().focus_neighbor_bottom = items.back().get_path_to(options[0])
		for i in options.size():
			var option: Button = options[i]
			option.focus_neighbor_top = option.get_path_to(items.back())
			option.focus_neighbor_left = option.get_path_to(options[i - 1] if i else tabs[category])
			option.focus_neighbor_right = option.get_path_to(options[mini(i + 1, options.size() - 1)])
			option.focus_neighbor_bottom = option.get_path_to(back)
	back.focus_neighbor_top = back.get_path_to(tabs[category])


func _paint_tab(key: String) -> void:
	var tab: Button = tabs[key]
	var ink := MENU.NOTE if tab.disabled else (_color(key) if key == category else MENU.SILVER)
	var font := ThemeDB.fallback_font
	if key == "lantern":
		tab.draw_texture_rect(preload("res://art/lantern.svg"), Rect2(12, 7, 30, 30), false)
	if key == "all":
		MENU.seal(tab, Vector2(27, 22), MENU.GOLD)
	var tier: int = sparks[key].tier if key in sparks else 0
	tab.draw_string(font, Vector2(55, 22 if tier else 28), tab.accessibility_name, HORIZONTAL_ALIGNMENT_LEFT, tab.size.x - 74, 16, ink)
	if affordable.get(key, false):
		var point := Vector2(tab.size.x - 16, 22)
		tab.draw_texture_rect(MENU.GLOW, Rect2(point - Vector2.ONE * 12, Vector2.ONE * 24), false, Color(MENU.GOLD, 0.52))
		tab.draw_circle(point, 3.2, MENU.GOLD, true, -1, true)


func _paint_item(kind: String) -> void:
	var button: Button = buttons[kind]
	var w := button.size.x
	var narrow := w < 500
	var cap: int = game.upgrade_cap(kind)
	var level: int = levels.get(kind, 0)
	var font := ThemeDB.fallback_font
	if kind == selected:
		button.draw_style_box(active_row, Rect2(Vector2.ZERO, button.size))
	var ink := MENU.GOLD if level == cap else MENU.SILVER
	button.draw_string(face, Vector2(16, 26), ITEMS[kind][0], HORIZONTAL_ALIGNMENT_LEFT, 190, 20, ink)
	var stat := _stat(kind)
	if level < cap:
		stat += "  →  " + _stat(kind, 1)
	var price := "MAX" if level == cap else "%d energy" % game.upgrade_cost(kind)
	var color := MENU.NOTE if button.disabled and level < cap else MENU.GOLD
	button.draw_string(font, Vector2(w - 148, 26 if narrow else 37), price, HORIZONTAL_ALIGNMENT_RIGHT, 130, 16, color)
	button.draw_string(font, Vector2(16 if narrow else w * 0.40, 52 if narrow else 37), stat, HORIZONTAL_ALIGNMENT_LEFT, -1, 15 if narrow else 17, _color(category))
	var start := w - 139 if narrow else 16.0
	var length := 82.0 if narrow else 132.0
	var step := length / cap
	for i in cap:
		button.draw_rect(Rect2(start + step * i, 43 if not narrow else 45, step - 2, 5), MENU.GOLD if i < level else Color("#395066"))
	button.draw_string(font, Vector2(start + length + 6, 50 if not narrow else 52), "%d/%d" % [level, cap], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MENU.NOTE)
