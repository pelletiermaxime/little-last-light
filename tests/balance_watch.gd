extends CanvasLayer
## Local playtest UI. No spectator controls are added to the exported game.
signal started

const MENU = preload("res://ui/night_menu.gd")
const BOT = preload("res://tests/balance_bot.gd")
const COMPARE = preload("res://tests/balance_compare.gd")
var compare
const HINTS := {
	"hold": "Stays at the center and boosts the inner ring.",
	"patrol": "Patrols a loop and detours for nearby pickups.",
	"survivor": "Steers away from crowds, charges and strikes.",
	"booster": "Keeps as many nearby towers boosted as possible.",
	"greedy": "Chases energy and pickups on High until threatened.",
	"experienced": "Dodges, boosts and adjusts the flame to match the danger.",
	"strafe": "Kites the pack in wide arcs at fixed brightness. Best for testing openings.",
	"adaptive": "Strafes on High below 15 shadows, Medium otherwise and Low during bosses.",
	"veteran": "Boosts towers until crowded. Turns up for Kindling and down for bosses.",
}
var config: Dictionary
var scene
var bot
var setup := Control.new()
var toolbar := HBoxContainer.new()
var status := Label.new()
var hint: Label
var pulse_choice: OptionButton
var preview := Control.new()
var speeds: Array[Button] = []
var speed := 1
var pause_button: Button
var auto_button: Button
var restart := false
var auto_next := true
var night := 0
var purchase_note := ""
var automatic_at := 0
var play: Button
var upgrades := preload("res://tests/balance_upgrades.gd").new()
var upgrades_button: Button
var resume_after_upgrades := false


func _button(parent: Node, title: String, callback: Callable) -> Button:
	var button := Button.new()
	MENU.option(button, 10)
	button.text = title
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _label(parent: Control, title: String, color: Color, px := 15) -> Label:
	var label := Label.new()
	label.text = title
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", px)
	parent.add_child(label)
	return label


func _choice(parent: Control, title: String, key: String, items: Array) -> void:
	_label(parent, title, MENU.NOTE)
	var choice := OptionButton.new()
	if key == "pulse":
		pulse_choice = choice
	MENU.option(choice)
	choice.custom_minimum_size.x = 195
	for item in items:
		var name := str(item).capitalize()
		if key == "motion":
			name = BOT.player_name(item)
		elif key == "pulse":
			name = COMPARE.EFFECT_LABELS[items.find(item)]
		choice.add_item(name)
	choice.select(items.find(config[key]))
	choice.item_selected.connect(func(index):
		config[key] = items[index]
		_refresh()
	)
	parent.add_child(choice)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 110
	add_child(setup)
	setup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var forest = preload("res://ui/refuge_backdrop.gd").new()
	setup.add_child(forest)
	forest.configure(true)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", MENU.panel(24))
	setup.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	card.add_child(box)
	MENU.section(_label(box, "M25.1   ·   WEEPING WOODS", MENU.GOLD))
	MENU.heading(_label(box, "Night watch", MENU.PALE), 32, MENU.PALE)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(grid)
	_choice(grid, "Player", "motion", BOT.MOTIONS)
	_choice(grid, "Spending", "plan", COMPARE.PLANS)
	if not config.has("pulse"):
		config.pulse = "freeze"
	_choice(grid, "Pulse effect", "pulse", COMPARE.EFFECTS)
	_choice(grid, "Layout", "layout", BOT.LAYOUTS)
	var budgets := [0, 600, 1200, 5000, 15000, 35000]
	if not budgets.has(config.budget):
		budgets.append(int(config.budget))
	config.budget = int(config.budget)
	_choice(grid, "Starting energy", "budget", budgets)
	preview.custom_minimum_size = Vector2(0, 118)
	preview.draw.connect(_draw_layout)
	box.add_child(preview)
	hint = _label(box, "", MENU.SILVER)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.custom_minimum_size = Vector2(344, 44)
	play = _button(box, "Watch simulation", func(): started.emit())
	MENU.action(play, MENU.GOLD, true)
	compare = COMPARE.new()
	add_child(compare)
	compare.hide()
	var multi := _button(box, "Compare four bots", _compare)
	MENU.action(multi, MENU.ICE)
	compare.back.pressed.connect(show_setup)
	compare.play.pressed.connect(func(): started.emit())
	_label(box, "%d nights   ·   Seed %d   ·   Separate save" % [config.nights, config.seed], MENU.NOTE, 13).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bounds := get_viewport().get_visible_rect().size
	card.size = Vector2(420, 0)
	preload("res://ui/ui_style.gd").fit_card(card, bounds)
	forest.arrange(bounds, card)
	add_child(toolbar)
	toolbar.position = Vector2(bounds.x - 12, 12)
	toolbar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	toolbar.add_theme_constant_override("separation", 5)
	for factor in COMPARE.SPEEDS:
		var button := _button(toolbar, str(factor) + "×", _speed.bind(factor))
		button.toggle_mode = true
		button.tooltip_text = "Simulation speed"
		speeds.append(button)
	pause_button = _button(toolbar, "Pause", _pause)
	_button(toolbar, "End night", _finish)
	_button(toolbar, "Setup", _reset)
	add_child(status)
	status.position = Vector2(16, bounds.y - 74)
	status.add_theme_stylebox_override("normal", MENU.panel(9))
	status.add_theme_color_override("font_color", MENU.PALE)
	status.add_theme_font_size_override("font_size", 14)
	auto_button = _button(status, "Auto on", _toggle_auto)
	auto_button.position = Vector2(266, 11)
	status.custom_minimum_size = Vector2(360, 54)
	auto_button.tooltip_text = "Automatically start the next night after the recap"
	upgrades_button = _button(self, "Upgrades", _show_upgrades)
	upgrades_button.position = bounds - Vector2(130, 54)
	upgrades_button.tooltip_text = "Review purchases by night (U)"
	add_child(upgrades)
	upgrades.closed.connect(_return_from_upgrades)
	show_setup()
	if config.get("compare", false):
		speed = 16
		_compare()


func _compare() -> void:
	setup.hide()
	compare.configure(config)
	compare.show()


func _draw_layout() -> void:
	var center := preview.size / 2
	var points := BOT.positions(config.layout, Vector2.ZERO, int(config.seed))
	preview.draw_style_box(MENU.box(Color("#051120"), MENU.RULE), Rect2(center - Vector2(116, 59), Vector2(232, 118)))
	for point in points:
		preview.draw_circle(center + point * 0.19, 3, MENU.ICE, true, -1, true)
	preview.draw_circle(center + Vector2(80, 0) * 0.19, 4, MENU.GOLD, true, -1, true)
	MENU.diamond(preview, center, 2, MENU.PALE)


func _refresh() -> void:
	const PLANS := {
		"mixed":"Two energy levels, one damage, Firstlight, Watchlight and Ember Pot.",
		"firstlights":"Two energy levels, one damage, Firstlight, Watchlight and Firstlight.",
		"pots":"Two energy levels, one damage and three Ember Pots.",
		"single":"Damage build with one central Frostbell and one level of each slow.",
		"sparse":"Swap one Firstlight in eight for Frostbell. Buy one level of each slow.",
		"light":"Hybrid 2 with one level of each slow until damage reaches level 4.",
		"capped":"Hybrid 2 with two Frostbells and one level of each slow.",
		"rush":"Three towers, four income levels, then prioritize damage.",
		"rushpulse":"Three towers, four income levels, then one Frostbell per eight towers and one level of each slow.",
		"offense":"Damage build without health or proximity upgrades.",
		"opening":"Three towers, two income levels, damage 2, then keep buying offense."
	}
	hint.text = PLANS.get(config.plan, HINTS[config.motion])
	pulse_choice.disabled = config.plan not in COMPARE.PULSE_PLANS
	if config.plan.begins_with("hybrid"):
		hint.text = "Three towers, two income levels, damage to level %s, then Frostbell and all three slows." % config.plan.right(1)
	preview.queue_redraw()


func show_setup() -> void:
	upgrades_button.hide()
	compare.hide()
	scene = null
	restart = false
	toolbar.hide()
	status.hide()
	setup.show()
	_refresh()


func follow(game, driver, stats: Dictionary) -> void:
	scene = game
	bot = driver
	night = stats.night
	if night == 1:
		upgrades.history.clear()
	stats.build.color = MENU.ICE
	upgrades.history.append([stats.build])
	upgrades_button.show()
	setup.hide()
	toolbar.show()
	status.show()
	pause_button.text = "Pause"
	auto_button.text = "Auto on" if auto_next else "Auto off"
	_speed(speed)
	var purchases: Array = stats.purchases
	purchase_note = "Saved energy" if purchases.is_empty() else ", ".join(purchases.slice(0, 2)).replace("_", " ")
	if purchases.size() > 2:
		purchase_note += " +%d more" % (purchases.size() - 2)
	automatic_at = 0


func _show_upgrades() -> void:
	resume_after_upgrades = scene.lantern.running and not get_tree().paused
	if resume_after_upgrades:
		_pause()
	upgrades.present()


func _return_from_upgrades() -> void:
	if resume_after_upgrades:
		_pause()
	automatic_at = 0
	if scene.phase == scene.Phase.RESULTS:
		scene.get_node("ResultsScreen").continue_button.grab_focus()


func _speed(factor: int) -> void:
	speed = factor
	Engine.time_scale = factor
	Engine.physics_ticks_per_second = int(config.fps) * factor
	Engine.max_physics_steps_per_frame = 64
	for i in speeds.size():
		speeds[i].set_pressed_no_signal(factor == 1 << i)
		speeds[i].modulate = MENU.GOLD if speeds[i].button_pressed else Color.WHITE


func _pause() -> void:
	get_tree().paused = not get_tree().paused
	pause_button.text = "Resume" if get_tree().paused else "Pause"


func _finish() -> void:
	if scene.phase == scene.Phase.RUNNING:
		if auto_next and not restart:
			_toggle_auto()
		scene.end_run(true)


func _reset() -> void:
	restart = true
	get_tree().paused = false
	_finish()


func _toggle_auto() -> void:
	auto_next = not auto_next
	auto_button.text = "Auto on" if auto_next else "Auto off"
	automatic_at = 0


func results() -> void:
	Engine.time_scale = 1
	Engine.physics_ticks_per_second = int(config.fps)
	toolbar.hide()
	status.hide()
	var page = scene.get_node("ResultsScreen")
	page.page_button.hide()
	page.continue_button.text = "Next night" if night < config.nights else "Back to setup"
	automatic_at = 0


func _process(_delta: float) -> void:
	if not is_instance_valid(scene) or restart or upgrades.visible:
		return
	if scene.phase == scene.Phase.RUNNING:
		var note: String = purchase_note if scene.lantern.elapsed < 4 else bot.action
		status.text = "Night %d / %d   ·   %s\n%s" % [night, config.nights, BOT.player_name(config.motion), note]
	elif scene.phase == scene.Phase.RESULTS:
		var page = scene.get_node("ResultsScreen")
		page.page_button.hide()
		if page.defense.visible:
			auto_next = false
			page.continue_button.text = "Next night" if night < config.nights else "Back to setup"
		if not auto_next or night >= config.nights or page.overlay.modulate.a < 1.0:
			automatic_at = 0
			return
		if automatic_at == 0:
			automatic_at = Time.get_ticks_msec() + COMPARE.QUICK_RECAP_MS
		var left := automatic_at - Time.get_ticks_msec()
		page.continue_button.text = "Next night…"
		if left <= 0:
			scene.continue_to_preparation()


func _input(event: InputEvent) -> void:
	if not is_instance_valid(scene) or upgrades.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_U:
			_show_upgrades()
			get_viewport().set_input_as_handled()
			return
		if scene.phase != scene.Phase.RUNNING:
			return
		match event.keycode:
			KEY_SPACE, KEY_ESCAPE, KEY_P: _pause()
			KEY_1, KEY_2, KEY_4, KEY_8: _speed(event.keycode - KEY_0)
			KEY_6: _speed(16)
			_: return
		get_viewport().set_input_as_handled()
