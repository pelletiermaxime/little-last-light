extends CanvasLayer

enum View { HOME, PLACEMENT, UPGRADES, RECORDS, ACHIEVEMENTS, CODEX, MAP, STATISTICS }
const STYLE = preload("res://ui/ui_style.gd")
const MENU = preload("res://ui/night_menu.gd")
const CREST = preload("res://ui/night_crest.gd")
const DIALOGS := {
	View.UPGRADES: ["Upgrades", CREST.Motif.CRYSTAL],
	View.RECORDS: ["Records", CREST.Motif.BOOK],
	View.ACHIEVEMENTS: ["Achievements", CREST.Motif.MEDAL],
	View.CODEX: ["Codex", CREST.Motif.BOOK],
	View.STATISTICS: ["Lifetime statistics", CREST.Motif.DAWN],
}

var main: Node2D
var build: Node2D
var view: View = View.HOME
var card: PanelContainer
var scroll: MarginContainer
var content: VBoxContainer
var title: Label
var balance: Label
var description: Label
var actions: GridContainer
var footer: GridContainer
var place_button: Button
var upgrades_button: Button
var records_button: Button
var settings_button: Button
var back_button: Button
var hide_button: Button
var show_button: Button
var card_style: StyleBoxFlat
var records_host: VBoxContainer
var controls_hidden := false
var slow_buttons: Dictionary = {}
var upgrade_panel: MarginContainer
var workshop := preload("res://screens/upgrade_workshop.gd").new()
var energy_button: Button
var splash_button := Button.new()
var tide_buttons := {"undertow": Button.new(), "high_tide": Button.new(), "rising_waters": Button.new()}
var pulse_options := VBoxContainer.new()
var pulse_heading := Label.new()
var effects := {}
var proximity_button: Button
var placement_stats: Dictionary = {}
var placement_bonuses := {}
var watchlight_stats := ""
var touch_scroll: ScrollContainer
var achievements_button: Button
var achievements_page: VBoxContainer
@onready var codex_button := $Card/Padding/Content/Footer/CodexButton
var codex_page := preload("res://screens/codex_page.gd").new()
@onready var statistics_button := $Card/Padding/Content/Footer/StatisticsButton
var statistics_page := preload("res://screens/statistics_page.gd").new()
@onready var counters := $Card/Padding/Content/Counters
@onready var refuge := $Card/Padding/Content/Refuge
@onready var divider := $Card/Padding/Content/Divider
@onready var forest := $Forest
@onready var shade := $Shade
@onready var crest := $Card/Padding/Content/Crest
@onready var heading := $Card/Padding/Content/Heading
var dialog_style := MENU.panel(22)
var forecast := preload("res://ui/forecast_picker.gd").new()
var map_button := Button.new()
var forest_map := preload("res://screens/forest_map.gd").new()


func using_touch() -> bool:
	var touch := main.get_node_or_null("TouchLayer/TouchControls")
	return touch != null and touch.enabled


func _enable_touch_layout() -> void:
	if is_instance_valid(touch_scroll):
		return
	# Keep readable button sizes on phones; swipe the card instead of shrinking it.
	touch_scroll = ScrollContainer.new()
	touch_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	touch_scroll.follow_focus = true
	scroll.add_child(touch_scroll)
	content.reparent(touch_scroll)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for control in content.find_children("*", "Control", true, false):
		if control.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			control.mouse_filter = Control.MOUSE_FILTER_PASS


func _ready() -> void:
	layer = 6
	main = get_parent()
	build = main.get_node("BuildController")
	card = $Card
	scroll = $Card/Padding
	content = $Card/Padding/Content
	title = $Card/Padding/Content/Title
	balance = $Card/Padding/Content/Balance
	description = $Card/Padding/Content/Description
	actions = $Card/Padding/Content/Actions
	footer = $Card/Padding/Content/Footer
	records_host = $Card/Padding/Content/RecordsHost
	place_button = $Card/Padding/Content/Actions/PlaceButton
	upgrades_button = $Card/Padding/Content/Actions/UpgradesButton
	back_button = $Card/Padding/Content/Footer/BackButton
	hide_button = $Card/Padding/Content/Footer/HideButton
	records_button = $Card/Padding/Content/Footer/RecordsButton
	settings_button = $Card/Padding/Content/Footer/SettingsButton
	map_button.name = "ForestMapButton"
	map_button.custom_minimum_size.y = 44
	footer.add_child(map_button)
	footer.move_child(map_button, codex_button.get_index())
	map_button.pressed.connect(func(): open_view(View.MAP))
	add_child(forest_map)
	forest_map.setup(self)
	achievements_button = Button.new()
	achievements_button.name = "AchievementsButton"
	achievements_button.text = "Achievements"
	achievements_button.custom_minimum_size.y = 44
	footer.add_child(achievements_button)
	footer.move_child(achievements_button, settings_button.get_index())
	achievements_button.pressed.connect(func(): open_view(View.ACHIEVEMENTS))
	codex_button.pressed.connect(func(): open_view(View.CODEX))
	content.add_child(codex_page)
	content.move_child(codex_page, footer.get_index())
	statistics_button.pressed.connect(func(): open_view(View.STATISTICS))
	content.add_child(statistics_page)
	content.move_child(statistics_page, footer.get_index())
	show_button = $ShowButton
	place_button.pressed.connect(func(): open_view(View.PLACEMENT))
	upgrades_button.pressed.connect(func(): open_view(View.UPGRADES))
	back_button.pressed.connect(go_back)
	slow_buttons = {
		"slow_rate": actions.get_node("SlowRateButton"),
		"slow_strength": actions.get_node("SlowStrengthButton"),
		"slow_duration": actions.get_node("SlowDurationButton"),
	}
	for kind in slow_buttons:
		slow_buttons[kind].pressed.connect(main.buy_upgrade.bind(kind))
	energy_button = Button.new()
	energy_button.name = "EnergyGainButton"
	actions.add_child(energy_button)
	energy_button.pressed.connect(main.buy_upgrade.bind("energy"))
	proximity_button = Button.new()
	proximity_button.name = "ProximityPowerButton"
	actions.add_child(proximity_button)
	proximity_button.pressed.connect(main.buy_upgrade.bind("proximity"))
	hide_button.pressed.connect(_toggle_controls)
	show_button.pressed.connect(_toggle_controls)
	records_button.pressed.connect(func(): open_view(View.RECORDS))
	settings_button.pressed.connect(func(): main.get_node("SettingsScreen").open(settings_button))
	# Preparation changes background opacity; never mutate the shared Theme.
	card_style = card.get_theme_stylebox("panel").duplicate()
	card.add_theme_stylebox_override("panel", card_style)
	for parent in [actions, footer]:
		for button in parent.get_children():
			for state in ["normal", "hover", "pressed", "disabled"]:
				button.add_theme_stylebox_override(state, button.get_theme_stylebox(state).duplicate())
	_create_placement_stats()
	_create_upgrade_groups()
	shade.color = MENU.VEIL
	MENU.heading(heading, 32, MENU.PALE)
	MENU.action(back_button, MENU.GOLD)
	balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	balance.add_theme_color_override("font_color", MENU.GOLD)
	forest.configure(true)
	content.add_child(forecast)
	content.move_child(forecast, actions.get_index())
	preload("res://ui/refuge_commands.gd").setup(self)
	card.minimum_size_changed.connect(_fit_layout.call_deferred)
	get_viewport().size_changed.connect(refresh)
	refresh()
	main.get_node("Controls").call_deferred("focus_default")


func setup_achievements() -> void:
	achievements_page = preload("res://screens/achievements_page.gd").new()
	achievements_page.name = "AchievementsPage"
	content.add_child(achievements_page)
	content.move_child(achievements_page, footer.get_index())
	achievements_page.setup(main)
	refresh()


func _create_placement_stats() -> void:
	var buttons := {"damage": build.build_button, "pulse": build.pulse_button, "sniper": build.sniper_button,
		"ember": build.ember_button, "tidecaller": build.tide_button, "stormglass": build.storm_button,
		"eclipse": build.eclipse_button, "cindercoil": build.coil_button, "sunspire": build.sun_button}
	for kind in buttons:
		# Read the scene defaults once, before upgrades or proximity are applied.
		var turret: Node2D = main.turret_scene(kind).instantiate()
		var cadence := "pulse" if kind == "pulse" else "shot"
		var text := "%s dmg · %.0f range · %ss/%s" % [String.num(turret.damage, 1).trim_suffix(".0"), turret.attack_range, String.num(turret.fire_interval).trim_suffix(".0"), cadence]
		if kind == "pulse":
			text += "\n%.0f%% slow · lasts %ss" % [(1.0 - turret.slow_factor) * 100, String.num(turret.slow_duration, 1).trim_suffix(".0")]
		elif kind == "ember":
			text += "\n65 splash · 0.45s flight"
		elif kind == "tidecaller":
			text = text.replace("/shot", "/wave") + "\nPushes shadows · damaging pools"
			buttons[kind].add_theme_color_override("font_color", Color("#83f4e5"))
		elif kind == "stormglass":
			text = "3 clouds · %.0f range · %.1fs reload\n%.1fs storms · %d lightning jumps" % [turret.attack_range, turret.fire_interval, turret.duration, turret.jumps]
			buttons[kind].add_theme_color_override("font_color", Color("#92baff"))
		elif kind == "sunspire":
			text = "%.0f range · Solar Lance\nFocuses on the highest HP target" % turret.attack_range
			buttons[kind].add_theme_color_override("font_color", Color("#ffdb77"))
		elif kind == "cindercoil":
			text = "%.0f range · %.1fs reload\n3s fire trail · 1s burn" % [turret.attack_range, turret.fire_interval]
			buttons[kind].add_theme_color_override("font_color", Color("#ffac64"))
		elif kind == "eclipse":
			text = "%.0f range · %.2fs reload\nBlack hole lasts %.2fs" % [turret.attack_range, turret.fire_interval, turret.duration]
			buttons[kind].add_theme_color_override("font_color", Color("#c591ff"))
		elif kind == "damage":
			text += "\nNearest target"
		elif kind == "sniper":
			watchlight_stats = text
		var label := STYLE.label(text, 12, Color("#bfd0d8"))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		actions.add_child(label)
		actions.move_child(label, buttons[kind].get_index() + 1)
		placement_stats[kind] = label
		if kind in main.BOSS_TOWERS:
			var heat: bool = kind in main.forests.GROVE_TOWERS
			var tint := Color("#ffc476") if heat else Color("#86eaf5")
			var bonus := STYLE.label("", 13, tint)
			bonus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			actions.add_child(bonus)
			actions.move_child(bonus, label.get_index() + 1)
			placement_bonuses[kind] = bonus
			buttons[kind].draw.connect(_element_icon.bind(buttons[kind], bonus, heat, tint))
		turret.free()


func _element_icon(button: Button, bonus: Label, heat: bool, tint: Color) -> void:
	if not bonus.visible:
		return
	var center := Vector2(17, button.size.y * 0.5)
	button.draw_texture_rect(preload("res://art/glow.svg"), Rect2(center - Vector2.ONE * 15, Vector2.ONE * 30), false, Color(tint, 0.65))
	button.draw_set_transform(center)
	if heat:
		button.draw_colored_polygon([Vector2(-6, 2), Vector2(-5, -4), Vector2(-3, -1), Vector2(0, -9),
			Vector2(3, -2), Vector2(5, -4), Vector2(6, 2), Vector2(3, 6), Vector2(-3, 6)], Color("#ff842f"))
	else:
		button.draw_colored_polygon([Vector2(-5, 1), Vector2(0, -8), Vector2(5, 1)], tint)
	button.draw_circle(Vector2(0, 2), 5, tint, true, -1, true)
	button.draw_circle(Vector2(-1, 3), 2.4, Color("#fff5c2") if heat else Color("#ebffff"), true, -1, true)
	button.draw_set_transform(Vector2.ZERO)


func open_view(next: View) -> void:
	if main.phase != main.Phase.PREPARATION:
		return
	if view != next:
		if view == View.MAP:
			main.forests.reveal = ""
		if view == View.UPGRADES:
			back_button.focus_neighbor_top = NodePath()
		get_node("/root/GameAudio").play(&"back" if next == View.HOME else &"confirm")
		build.cancel_placement(false)
		controls_hidden = false
	view = next
	refresh()
	if view == View.HOME:
		build.start_button.grab_focus()
	elif view != View.PLACEMENT:
		var controls := main.get_node_or_null("Controls")
		if controls != null and controls.is_node_ready():
			controls.focus_default()
	elif view == View.PLACEMENT:
		var focused := get_viewport().gui_get_focus_owner()
		if focused != null:
			focused.release_focus()


func go_back() -> void:
	var previous := view
	open_view(View.HOME)
	match previous:
		View.UPGRADES:
			upgrades_button.grab_focus()
		View.RECORDS:
			records_button.grab_focus()
		View.STATISTICS:
			statistics_button.grab_focus()
		View.ACHIEVEMENTS:
			achievements_button.grab_focus()
		View.CODEX:
			codex_button.grab_focus()
		View.MAP:
			map_button.grab_focus()
		View.PLACEMENT:
			place_button.grab_focus()


func _create_upgrade_groups() -> void:
	upgrade_panel = $Card/Padding/Content/UpgradePanel
	upgrade_panel.add_child(workshop)
	_create_pulse_options()
	workshop.setup(self)


func _create_pulse_options() -> void:
	pulse_options.add_child(pulse_heading)
	MENU.section(pulse_heading)
	pulse_heading.add_theme_font_size_override("font_size", 15)
	var row := GridContainer.new()
	row.columns = 3
	row.add_theme_constant_override("h_separation", 14)
	pulse_options.add_child(row)
	var hints := {"freeze":"Every fifth pulse freezes non-bosses for 1s",
		"brittle":"+35% turret damage vs. slowed targets",
		"frostbite":"Slowed targets take 0.5 damage every 0.5s"}
	for id in main.PULSE_EFFECTS:
		var button := Button.new()
		effects[id] = button
		row.add_child(button)
		button.set_meta("upgrade_kind", id)
		button.custom_minimum_size.y = 62
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.toggle_mode = true
		MENU.option(button, 9)
		button.add_theme_font_size_override("font_size", 14)
		button.add_theme_stylebox_override("pressed", MENU.box(Color("#173d4d"), MENU.ICE))
		button.add_theme_stylebox_override("hover_pressed", button.get_theme_stylebox("pressed"))
		button.add_theme_color_override("font_pressed_color", MENU.ICE)
		button.text = main.PULSE_EFFECTS[id] + "\n" + hints[id]
		button.pressed.connect(main.select_pulse.bind(id))


func _toggle_controls() -> void:
	if view != View.PLACEMENT:
		return
	controls_hidden = not controls_hidden
	get_node("/root/GameAudio").play(&"confirm")
	refresh()


func refresh() -> void:
	if not is_instance_valid(card):
		return
	var preparing: bool = main.phase == main.Phase.PREPARATION
	if main.lantern:
		main.lantern.visible = not (preparing and view == View.PLACEMENT)
	forest_map.visible = preparing and view == View.MAP
	card.visible = preparing and view != View.MAP and not (view == View.PLACEMENT and controls_hidden)
	forest.visible = preparing and view == View.HOME
	shade.visible = preparing and DIALOGS.has(view)
	show_button.visible = preparing and view == View.PLACEMENT and controls_hidden
	if not preparing or forest_map.visible:
		return
	var touch := using_touch()
	if touch:
		_enable_touch_layout()
	var home := view == View.HOME
	map_button.visible = home
	map_button.text = "Forest map   ·   " + main.forests.REGIONS[main.forests.current].title
	forest.seals = main.forests.cleared.keys()
	refuge.visible = home
	forecast.visible = home
	counters.visible = home
	divider.visible = home
	crest.visible = shade.visible and view != View.UPGRADES
	heading.visible = shade.visible
	if shade.visible:
		heading.text = DIALOGS[view][0]
		crest.motif = DIALOGS[view][1]
		crest.queue_redraw()
	card.add_theme_stylebox_override("panel", dialog_style if shade.visible else card_style)
	title.visible = view == View.PLACEMENT
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if shade.visible else HORIZONTAL_ALIGNMENT_LEFT
	actions.visible = not shade.visible
	footer.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if shade.visible else Control.SIZE_FILL
	back_button.custom_minimum_size.x = 208 if shade.visible else 0
	footer.add_theme_constant_override("v_separation", 4 if home else 12)
	var placement := view == View.PLACEMENT
	for label in placement_stats.values():
		label.visible = placement
	var upgrades := view == View.UPGRADES
	var records := view == View.RECORDS
	var achievements := view == View.ACHIEVEMENTS
	statistics_button.visible = home
	statistics_page.visible = view == View.STATISTICS
	if statistics_page.visible:
		statistics_page.refresh(main, touch)
	codex_button.visible = home
	codex_page.visible = view == View.CODEX
	if codex_page.visible:
		codex_page.refresh(main, touch)
	achievements_button.visible = home
	if is_instance_valid(achievements_page):
		achievements_page.visible = achievements
		if achievements:
			achievements_page.refresh()
	place_button.visible = home
	upgrades_button.visible = home
	build.start_button.visible = home
	build.start_button.text = "Start run"
	var price: int = int(build.turret_cost())
	var cost := str(price) if price > 0 else "Credits"
	build.build_button.visible = placement
	build.build_button.text = "Firstlight · " + cost
	build.pulse_button.visible = placement
	build.pulse_button.text = "Frostbell · " + cost
	build.sniper_button.visible = placement
	build.sniper_button.text = "Watchlight · " + cost
	var priority := "Bosses first at %.0f+" % main.WATCHLIGHT.FAR_RANGE if main.specialist_levels.far_sight > 0 else "Furthest target"
	placement_stats.sniper.text = watchlight_stats + "\n" + priority
	build.ember_button.visible = placement
	build.ember_button.text = "Ember Pot · " + cost
	build.tide_button.visible = placement and "tidecaller" in main.unlocked_towers
	build.tide_button.text = "Tidecaller · " + cost
	placement_stats.tidecaller.visible = build.tide_button.visible
	build.storm_button.visible = placement and "stormglass" in main.unlocked_towers
	build.storm_button.text = "Stormglass · " + cost
	placement_stats.stormglass.visible = build.storm_button.visible
	build.eclipse_button.visible = placement and "eclipse" in main.unlocked_towers
	build.eclipse_button.text = "Eclipse · " + cost
	placement_stats.eclipse.visible = build.eclipse_button.visible
	build.coil_button.visible = placement and "cindercoil" in main.unlocked_towers
	build.coil_button.text = "Cindercoil · " + cost
	placement_stats.cindercoil.visible = build.coil_button.visible
	build.sun_button.visible = placement and "sunspire" in main.unlocked_towers
	build.sun_button.text = "Sunspire · " + cost
	placement_stats.sunspire.visible = build.sun_button.visible
	for kind in placement_bonuses:
		var bonus: Label = placement_bonuses[kind]
		bonus.visible = placement_stats[kind].visible and main.forests.has_advantage(kind)
		if bonus.visible:
			bonus.text = "%s  ·  %s" % [main.forests.REGIONS[main.forests.current].title, main.forests.advantage_text(kind)]
	build.cancel_button.visible = placement and build.placing
	build.cancel_button.text = "Cancel placement" if build.using_controller else "Cancel placement · Esc"
	back_button.text = "Done" if build.using_controller else "Done · Esc"
	if shade.visible:
		back_button.text = "Back" if build.using_controller else "Back · Esc"
	hide_button.text = "Hide controls" if build.using_controller else "Hide controls · Tab"
	show_button.text = "Show controls" if build.using_controller else "Show controls · Tab"
	if build.using_controller:
		build.sell_button.text = build.sell_button.text.replace(" (R1 / RB)", "")
	build.sell_button.visible = placement and is_instance_valid(build.selected_turret)
	build.reset_button.visible = placement and not build.placing
	var refund: int = int(build.layout_refund())
	build.reset_button.text = "Reset layout · +%d credits" % refund if refund > 0 else "Reset layout"
	upgrade_panel.visible = upgrades
	workshop.refresh(touch)
	back_button.visible = not home and not (placement and build.placing)
	hide_button.visible = placement
	records_button.visible = home
	settings_button.visible = home
	build.quit_button.visible = home and not OS.has_feature("web")
	records_host.visible = records
	var hud = main.get_node("GameHUD")
	if hud.leaderboard.get_parent() != records_host and main.phase == main.Phase.PREPARATION:
		hud.leaderboard.reparent(records_host)
	var count := get_tree().get_nodes_in_group("turrets").size()
	counters.get_node("Energy").text = "%d energy" % int(main.banked_energy)
	counters.get_node("Turrets").text = "%d turret%s" % [count, "" if count == 1 else "s"]
	counters.get_node("Health").text = "%d HP" % int(main.lantern_max_health())
	balance.text = "%d energy   ·   %d turret%s   ·   %d HP" % [int(main.banked_energy), count, "" if count == 1 else "s", int(main.lantern_max_health())]
	title.add_theme_font_size_override("font_size", 18)
	balance.add_theme_font_size_override("font_size", 14 if upgrades else 16)
	description.add_theme_font_size_override("font_size", 14 if upgrades else 16)
	content.add_theme_constant_override("separation", 8 if upgrades or records or codex_page.visible or statistics_page.visible else 12)
	actions.add_theme_constant_override("v_separation", 4 if placement and not main.unlocked_towers.is_empty() else 12)
	if placement and not main.unlocked_towers.is_empty():
		content.add_theme_constant_override("separation", 5)
	balance.visible = upgrades
	description.visible = (home and touch) or placement or records or not main.save_message.is_empty()
	description.remove_theme_color_override("font_color")
	if placement:
		title.text = "Arrange your defense · %d energy" % int(main.banked_energy)
		if build.tower_credit() > 0:
			title.text = "%d energy · %d tower credits" % [int(main.banked_energy), int(build.tower_credit())]
		description.text = "Base stats before upgrades or proximity. Click a turret to move or sell."
	elif records:
		var clear_time: float = main.version_clears.get(main.game_version, 0.0)
		description.text = "Fastest clear   " + hud.format_time(clear_time) if clear_time > 0 else ("Best survival   " + hud.format_time(main.best_time) if main.best_time > 0 else "No completed runs yet")
		description.add_theme_color_override("font_color", MENU.GOLD)
	if placement and build.placing:
		description.text = "Place through the card background. Tab hides all controls. Esc cancels."
	if build.using_controller and placement:
		description.text = "Base stats before upgrades or proximity.\nStick: cursor · D-pad: toolbar\nConfirm: place · Back: done"
	if touch:
		build.cancel_button.text = "Cancel placement"
		back_button.text = "Done" if placement else "Back"
		hide_button.text = "Hide controls"
		show_button.text = "Show controls"
		if home:
			description.text = "Play sideways. Hold and slide your left thumb to move; tap brightness with your right."
		elif placement:
			description.text = "Tap the arena to place. Hide controls to reach underneath." if build.placing else "Tap a turret to move or sell. Swipe this panel for more controls."
	if placement and build.tower_credit() > 0 and not build.placing:
		description.text = "Next tower · " + build.price_text() + "\nCredits stay in this forest."
	if not main.save_message.is_empty():
		description.text = main.save_message
	var size := get_viewport().get_visible_rect().size
	actions.columns = 1
	footer.columns = 1
	var width := minf(280 if placement else 560, size.x - 32)
	var height := minf(440, size.y - 32) if placement else 0.0
	if codex_page.visible:
		width = 920
	if statistics_page.visible:
		width = 824
	if upgrades:
		width = 1040
	if touch:
		width = minf(300 if placement else (980 if upgrades else 660), size.x - 32)
		height = size.y - 32
		card.scale = Vector2.ONE
	if home:
		width = minf(forest.COLUMN, size.x - 32)
		height = minf(576, size.y - 32) if touch else 0.0
		refuge.text = "Little Last Light" if forest.is_narrow(size) else "Your refuge"
		refuge.add_theme_font_size_override("font_size", 30 if forest.is_narrow(size) else 38)
		content.add_theme_constant_override("separation", 10)
	card.size = Vector2(width, height)
	card.position = Vector2(16 if placement else (size.x - width) / 2, (size.y - height) / 2)
	card_style.bg_color.a = 0.0 if home else (0.28 if placement else 0.94)
	if main.is_node_ready():
		_fit_layout()
	call_deferred("_fit_layout")
	card_style.border_color.a = 0.0 if home else (0.4 if placement else 1.0)
	card_style.shadow_color.a = 0.0 if home else (0.08 if placement else 0.3)
	# Ignore background UI hits in placement; interactive buttons still receive clicks.
	for control in [card, scroll, content, actions, footer, records_host]:
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE if placement else Control.MOUSE_FILTER_PASS
	for parent in [actions, footer]:
		for child in parent.get_children():
			if child is Button and child not in [build.start_button, place_button, upgrades_button, map_button, codex_button, records_button, statistics_button, achievements_button, settings_button, build.quit_button, back_button]:
				for state in ["normal", "hover", "pressed", "disabled"]:
					var style = child.get_theme_stylebox(state)
					style.bg_color.a = 0.45 if placement else 1.0

	var controls := main.get_node_or_null("Controls")
	if controls != null and controls.is_node_ready():
		controls.refresh_prompts()


func _fit_layout() -> void:
	if not is_inside_tree() or not card.visible:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	if shade.visible and not using_touch():
		card.size.y = card.get_combined_minimum_size().y
	STYLE.fit_card(card, viewport_size, view == View.PLACEMENT)
	if forest.visible:
		forest.arrange(viewport_size, card)
	_position_lantern()


func _position_lantern() -> void:
	if main.phase != main.Phase.PREPARATION:
		return
	# Wait until the scene has initialized its starting turret beside the lantern.
	# The home screen's presentation must not change that initial defense layout.
	if main.is_node_ready():
		main.lantern._center_in_viewport()


func blocks_point(point: Vector2) -> bool:
	if show_button.visible and show_button.get_global_rect().has_point(point):
		return true
	if not card.visible or not card.get_global_rect().has_point(point):
		return false
	if view != View.PLACEMENT:
		return true
	if using_touch():
		return true # Swiping the toolbar must never place a turret behind it.
	for parent in [actions, footer]:
		for child in parent.get_children():
			if child is Button and child.is_visible_in_tree() and child.get_global_rect().has_point(point):
				return true
	return false


func activate_at(point: Vector2) -> void:
	if show_button.visible and show_button.get_global_rect().has_point(point):
		show_button.pressed.emit()
		return
	# The gamepad cursor can use the toolbar as well as select world turrets.
	for parent in [actions, footer]:
		for child in parent.get_children():
			if child is Button and child.is_visible_in_tree() and not child.disabled and child.get_global_rect().has_point(point):
				child.pressed.emit()
				return


func _input(event: InputEvent) -> void:
	if main.phase == main.Phase.PREPARATION and view == View.PLACEMENT and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_TAB:
		_toggle_controls()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if main.phase != main.Phase.PREPARATION or event.is_echo():
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if event is InputEventKey and event.pressed and event.physical_keycode == KEY_U:
		open_view(View.UPGRADES)
		get_viewport().set_input_as_handled()
