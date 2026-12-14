extends CanvasLayer

enum View { HOME, PLACEMENT, UPGRADES, RECORDS, ACHIEVEMENTS, CODEX, MAP }
const STYLE = preload("res://ui/ui_style.gd")
const MENU = preload("res://ui/night_menu.gd")
const CREST = preload("res://ui/night_crest.gd")
const DIALOGS := {
	View.UPGRADES: ["Upgrades", CREST.Motif.CRYSTAL],
	View.RECORDS: ["Records", CREST.Motif.BOOK],
	View.ACHIEVEMENTS: ["Achievements", CREST.Motif.MEDAL],
	View.CODEX: ["Codex", CREST.Motif.BOOK],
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
var upgrade_progress: Dictionary = {}
var upgrade_summaries: Dictionary = {}
var upgrade_panel: MarginContainer
var upgrade_groups: GridContainer
var energy_button: Button
var splash_button := Button.new()
var pulse_options := VBoxContainer.new()
var pulse_heading := Label.new()
var effects := {}
var proximity_button: Button
var placement_stats: Dictionary = {}
var touch_scroll: ScrollContainer
var achievements_button: Button
var achievements_page: VBoxContainer
@onready var codex_button := $Card/Padding/Content/Footer/CodexButton
var codex_page := preload("res://screens/codex_page.gd").new()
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
	build.start_button.call_deferred("grab_focus")


func setup_achievements() -> void:
	achievements_page = preload("res://screens/achievements_page.gd").new()
	achievements_page.name = "AchievementsPage"
	content.add_child(achievements_page)
	content.move_child(achievements_page, footer.get_index())
	achievements_page.setup(main)
	refresh()


func _create_placement_stats() -> void:
	var buttons := {"damage": build.build_button, "pulse": build.pulse_button, "sniper": build.sniper_button, "ember": build.ember_button}
	for kind in buttons:
		# Read the scene defaults once, before upgrades or proximity are applied.
		var turret: Node2D = main.turret_scene(kind).instantiate()
		var cadence := "pulse" if kind == "pulse" else "shot"
		var text := "%s dmg · %.0f range · %ss/%s" % [String.num(turret.damage, 1).trim_suffix(".0"), turret.attack_range, String.num(turret.fire_interval, 1).trim_suffix(".0"), cadence]
		if kind == "pulse":
			text += "\n%.0f%% slow · lasts %ss" % [(1.0 - turret.slow_factor) * 100, String.num(turret.slow_duration, 1).trim_suffix(".0")]
		elif kind == "ember":
			text += "\n65 splash · 0.45s flight"
		else:
			text += "\n" + ("Furthest target" if kind == "sniper" else "Nearest target")
		var label := STYLE.label(text, 12, Color("#bfd0d8"))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		actions.add_child(label)
		actions.move_child(label, buttons[kind].get_index() + 1)
		placement_stats[kind] = label
		turret.free()


func open_view(next: View) -> void:
	if main.phase != main.Phase.PREPARATION:
		return
	if view != next:
		if view == View.MAP:
			main.forests.reveal = ""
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
	upgrade_groups = upgrade_panel.get_node("Groups")
	actions.add_child(splash_button)
	splash_button.pressed.connect(main.buy_upgrade.bind("splash"))
	var groups := {
		"Damage turrets": {"damage": build.damage_button, "fire_rate": build.rate_button, "splash": splash_button},
		"Slow turrets": slow_buttons,
		"Lantern": {"health": build.health_button, "energy": energy_button, "proximity": proximity_button},
	}
	for group_name in groups:
		var group := VBoxContainer.new()
		group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		group.add_theme_constant_override("separation", 8)
		upgrade_groups.add_child(group)
		var group_title := STYLE.label(group_name, 18)
		MENU.section(group_title)
		group.add_child(group_title)
		var summary := STYLE.label("", 12)
		summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		summary.add_theme_color_override("font_color", MENU.NOTE)
		summary.custom_minimum_size.y = 56
		group.add_child(summary)
		upgrade_summaries[group_name] = summary
		for kind in groups[group_name]:
			var item := VBoxContainer.new()
			item.add_theme_constant_override("separation", 5)
			group.add_child(item)
			var button: Button = groups[group_name][kind]
			button.set_meta("upgrade_kind", kind)
			button.reparent(item)
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.custom_minimum_size.y = 52
			MENU.option(button, 10)
			button.add_theme_font_size_override("font_size", 15)
			var progress := HBoxContainer.new()
			progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
			progress.add_theme_constant_override("separation", 3 if kind == "energy" else 6)
			item.add_child(progress)
			for level in main.upgrade_cap(kind):
				var segment := ColorRect.new()
				segment.custom_minimum_size = Vector2(7 if kind == "energy" else 18, 4)
				segment.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				segment.mouse_filter = Control.MOUSE_FILTER_IGNORE
				progress.add_child(segment)
			var label := STYLE.label("", 12)
			label.autowrap_mode = TextServer.AUTOWRAP_OFF
			progress.add_child(label)
			upgrade_progress[kind] = progress
	# Explicit neighbors keep compact, differently wrapped labels from making
	# native arrow navigation jump diagonally into the next column.
	_create_pulse_options()
	var columns := [[build.damage_button, build.rate_button, splash_button, effects.freeze],
		[slow_buttons.slow_rate, slow_buttons.slow_strength, slow_buttons.slow_duration, effects.brittle],
		[build.health_button, energy_button, proximity_button, effects.frostbite]]
	for column in range(columns.size()):
		for row in range(columns[column].size()):
			var button: Button = columns[column][row]
			button.focus_neighbor_top = button.get_path_to(columns[column][maxi(0, row - 1)])
			button.focus_neighbor_bottom = button.get_path_to(columns[column][row + 1] if row + 1 < columns[column].size() else back_button)
			var left: Array = columns[maxi(0, column - 1)]
			var right: Array = columns[mini(columns.size() - 1, column + 1)]
			button.focus_neighbor_left = button.get_path_to(left[mini(row, left.size() - 1)])
			button.focus_neighbor_right = button.get_path_to(right[mini(row, right.size() - 1)])


func _create_pulse_options() -> void:
	content.add_child(pulse_options)
	content.move_child(pulse_options, footer.get_index())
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


func _refresh_specialists() -> void:
	var radius: int = main.splash_radius()
	var capped: bool = main.splash_level >= main.upgrade_cap("splash")
	splash_button.disabled = build.placing or capped or main.banked_energy < main.upgrade_cost("splash")
	splash_button.text = "Ember radius · %d · MAX" % radius if capped else "Ember radius · %d to %d\n%d energy" % [radius, radius + 7, main.upgrade_cost("splash")]
	var unlocked: bool = main.pulse_unlocked()
	pulse_heading.text = "Pulse effect   ·   %s equipped   ·   Switch freely" % main.PULSE_EFFECTS[main.pulse_effect] if unlocked else "Pulse effects   ·   Buy one level of each slow upgrade to unlock"
	for id in effects:
		effects[id].disabled = not unlocked
		effects[id].set_pressed_no_signal(unlocked and main.pulse_effect == id)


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
	crest.visible = shade.visible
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
	build.build_button.visible = placement
	build.build_button.text = "Damage turret · %d" % int(build.turret_cost())
	build.pulse_button.visible = placement
	build.pulse_button.text = "Slow turret · %d" % int(build.turret_cost("pulse"))
	build.sniper_button.visible = placement
	build.sniper_button.text = "Watchlight · %d" % int(build.turret_cost("sniper"))
	build.ember_button.visible = placement
	build.ember_button.text = "Ember Pot · %d" % int(build.turret_cost("ember"))
	build.cancel_button.visible = placement and build.placing
	build.cancel_button.text = "Cancel placement" if build.using_controller else "Cancel placement · Esc"
	back_button.text = "Done" if build.using_controller else "Done · Esc"
	if shade.visible:
		back_button.text = "Back" if build.using_controller else "Back · Esc"
	hide_button.text = "Hide controls" if build.using_controller else "Hide controls · Tab"
	show_button.text = "Show controls" if build.using_controller else "Show controls · Tab"
	if build.using_controller:
		for button in [build.damage_button, build.rate_button, build.health_button]:
			button.text = button.text.replace(" (Confirm)", "")
		build.sell_button.text = build.sell_button.text.replace(" (R1 / RB)", "")
	build.sell_button.visible = placement and is_instance_valid(build.selected_turret)
	build.reset_button.visible = placement and not build.placing
	build.reset_button.text = "Refund layout · +%d" % int(build.layout_refund())
	upgrade_panel.visible = upgrades
	pulse_options.visible = upgrades
	if upgrades:
		_refresh_specialists()
	build.damage_button.visible = upgrades
	build.rate_button.visible = upgrades
	build.health_button.visible = upgrades
	energy_button.visible = upgrades
	var bonus: int = main.energy_bonus(main.energy_level)
	var max_income: bool = main.energy_level >= main.upgrade_cap("energy")
	energy_button.disabled = build.placing or max_income or main.banked_energy < main.upgrade_cost("energy")
	energy_button.text = "Energy gain · +%d%% · MAX" % bonus if max_income else "Energy gain · +%d%% to +%d%%\n%d energy" % [bonus, main.energy_bonus(main.energy_level + 1), int(main.upgrade_cost("energy"))]
	proximity_button.visible = upgrades
	proximity_button.disabled = build.placing or main.proximity_level >= main.MAX_UPGRADE_LEVEL or main.banked_energy < main.upgrade_cost("proximity")
	proximity_button.text = "Proximity · ×2.0 damage & rate · MAX" if main.proximity_level >= main.MAX_UPGRADE_LEVEL else "Proximity · ×%.1f to ×%.1f damage & rate\n%d energy" % [main.proximity_multiplier(), main.proximity_multiplier() + 0.1, int(main.upgrade_cost("proximity"))]
	_refresh_slow_upgrades()
	var levels: Dictionary = main.upgrade_levels()
	for kind in upgrade_progress:
		var progress: HBoxContainer = upgrade_progress[kind]
		var cap: int = main.upgrade_cap(kind)
		for level in cap:
			progress.get_child(level).color = Color("#ffd17b") if level < levels[kind] else Color("#354955")
		progress.get_child(cap).text = " %d/%d" % [levels[kind], cap]
	upgrade_summaries["Damage turrets"].text = "Basic: %.1f damage · %.2f shots/s\nWatchlight: %.1f damage · %.2f shots/s\nEmber Pot: %.1f damage · %.2f shots/s" % [main.turret_damage(), main.turret_shots_per_second(), main.turret_damage() * 3.0, main.turret_shots_per_second() / 3.0, main.turret_damage(), main.turret_shots_per_second() / 2.0]
	upgrade_summaries["Slow turrets"].text = "%.0f%% slow · lasts %.2fs\nActivates every %.1fs" % [main.slow_strength() * 100, main.slow_duration(), main.slow_interval()]
	upgrade_summaries["Lantern"].text = "%.0f maximum HP\n+%d%% passive & boss energy" % [main.lantern_max_health(), bonus]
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
	balance.text = "%d energy  ·  %d turret%s  ·  %d HP" % [int(main.banked_energy), count, "" if count == 1 else "s", int(main.lantern_max_health())]
	title.add_theme_font_size_override("font_size", 18)
	balance.add_theme_font_size_override("font_size", 14 if upgrades else 16)
	description.add_theme_font_size_override("font_size", 14 if upgrades else 16)
	content.add_theme_constant_override("separation", 8 if upgrades or records or codex_page.visible else 12)
	balance.visible = upgrades
	description.visible = (home and touch) or placement or records or not main.save_message.is_empty()
	description.remove_theme_color_override("font_color")
	if placement:
		title.text = "Arrange your defense · %d energy" % int(main.banked_energy)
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
	if not main.save_message.is_empty():
		description.text = main.save_message
	var size := get_viewport().get_visible_rect().size
	actions.columns = 1
	footer.columns = 1
	var width := minf(280 if placement else 560, size.x - 32)
	var height := minf(440, size.y - 32) if placement else 0.0
	if codex_page.visible:
		width = 920
	if upgrades:
		# Keep every group visible together. Small windows scale the complete card.
		width = maxf(900, minf(1060, size.x - 32))
	if touch:
		width = minf(300 if placement else 660, size.x - 32)
		height = size.y - 32
		upgrade_groups.columns = 1 if size.x < 700 else 2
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
			if child is Button and child not in [build.start_button, place_button, upgrades_button, map_button, codex_button, records_button, achievements_button, settings_button, build.quit_button, back_button]:
				for state in ["normal", "hover", "pressed", "disabled"]:
					var style = child.get_theme_stylebox(state)
					style.bg_color.a = 0.45 if placement else 1.0

	var controls := main.get_node_or_null("Controls")
	if controls != null and controls.is_node_ready():
		controls.refresh_prompts()


func _refresh_slow_upgrades() -> void:
	var labels := {
		"slow_rate": "Activation · every %.2fs to %.2fs" % [main.slow_interval(), main.slow_interval() - 0.15],
		"slow_strength": "Strength · %.0f%% to %.0f%% slower" % [main.slow_strength() * 100, main.slow_strength() * 100 + 5],
		"slow_duration": "Duration · %.2fs to %.2fs" % [main.slow_duration(), main.slow_duration() + 0.15],
	}
	var capped := {
		"slow_rate": "Activation · every %.1fs · MAX" % main.slow_interval(),
		"slow_strength": "Strength · %.0f%% slower · MAX" % (main.slow_strength() * 100),
		"slow_duration": "Duration · %.2fs · MAX" % main.slow_duration(),
	}
	for kind in slow_buttons:
		var button: Button = slow_buttons[kind]
		var at_cap: bool = main.slow_levels[kind] >= main.MAX_UPGRADE_LEVEL
		button.visible = view == View.UPGRADES
		button.disabled = build.placing or at_cap or main.banked_energy < main.upgrade_cost(kind)
		button.text = capped[kind] if at_cap else "%s\n%d energy" % [labels[kind], int(main.upgrade_cost(kind))]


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
