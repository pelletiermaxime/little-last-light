extends Control

signal finished
const FEED = preload("res://tests/balance_feed.gd")
const LANE = preload("res://tests/balance_lane.gd")
const BOT = preload("res://tests/balance_bot.gd")
const MENU = preload("res://ui/night_menu.gd")
const PULSE_PLANS := ["frost","hybrid2","hybrid3","hybrid4","single","sparse","light","capped","rushpulse"]
const PLANS := ["damage","income","numbers"] + PULSE_PLANS + ["rush","offense","opening","mixed","firstlights","pots"]
const EFFECTS := ["freeze","frostbite","brittle","switch3","switch4","switch5"]
const EFFECT_LABELS := ["Deep Freeze","Frostbite","Brittle","Brittle at dmg 3","Brittle at dmg 4","Brittle at dmg 5"]
const SPEEDS := [1,2,4,8,16]
const QUICK_RECAP_MS := 650
const KEYS := ["motion","plan","layout","pulse"]
const OPTIONS := [BOT.MOTIONS, PLANS, BOT.LAYOUTS, EFFECTS]
var setup := PanelContainer.new()
var play := Button.new()
var back := Button.new()
var budget := OptionButton.new()
var choices := []
var dashboard := Control.new()
var lanes := []
var speeds := []
var heading := Label.new()
var pause_button := Button.new()
var next := Button.new()
var auto_button := Button.new()
var report := PanelContainer.new()
var table := preload("res://screens/defense_stats.gd").new()
var report_title := Label.new()
var upgrades := preload("res://tests/balance_upgrades.gd").new()
var upgrades_button := Button.new()
var resume_after_upgrades := false
var config: Dictionary
var clock := ""
var pids := []
var speed := 1
var auto_next := true
var night := 1
var paused := false
var ending := false
var complete := false
var target := 0.0
var automatic_at := 0
var last_update := 0
var last_progress := 0


func _button(parent: Control, button: Button, title: String, callback: Callable) -> void:
	parent.add_child(button)
	MENU.option(button, 9)
	button.text = title
	if callback.is_valid():
		button.pressed.connect(callback)


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#050e19")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(setup)
	setup.add_theme_stylebox_override("panel", MENU.panel(30))
	setup.size = Vector2(1000, 470)
	setup.position = Vector2(76, 89)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	setup.add_child(box)
	var title := Label.new()
	title.text = "Night watch   /   Four bots"
	MENU.heading(title, 30, MENU.PALE)
	box.add_child(title)
	var options := HBoxContainer.new()
	options.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(options)
	for i in KEYS.size():
		_button(options, Button.new(), ["Compare players","Compare spending","Compare layouts","Compare Pulse"][i], _preset.bind(i))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(grid)
	for name in ["Bot", "Player", "Spending", "Layout", "Pulse effect"]:
		var label := Label.new()
		label.text = name
		MENU.section(label)
		grid.add_child(label)
	for i in 4:
		var label := Label.new()
		label.text = str(i + 1)
		MENU.section(label)
		label.add_theme_color_override("font_color", LANE.COLORS[i])
		grid.add_child(label)
		var row := []
		for j in KEYS.size():
			var choice := OptionButton.new()
			MENU.option(choice)
			choice.custom_minimum_size.x = 192
			for item in OPTIONS[j]:
				var label_text: String = BOT.player_name(item) if KEYS[j] == "motion" else item.capitalize()
				choice.add_item(EFFECT_LABELS[EFFECTS.find(item)] if KEYS[j] == "pulse" else label_text)
			grid.add_child(choice)
			row.append(choice)
		row[1].item_selected.connect(func(index): row[3].disabled = PLANS[index] not in PULSE_PLANS)
		choices.append(row)
	var shared := HBoxContainer.new()
	shared.alignment = BoxContainer.ALIGNMENT_CENTER
	var note := Label.new()
	note.text = "Shared seed and forecast     ·     Starting energy each   "
	note.add_theme_color_override("font_color", MENU.NOTE)
	shared.add_child(note)
	MENU.option(budget)
	budget.custom_minimum_size.x = 132
	shared.add_child(budget)
	box.add_child(shared)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	box.add_child(actions)
	_button(actions, back, "Single bot", Callable())
	MENU.action(back, MENU.ICE)
	back.custom_minimum_size.x = 182
	_button(actions, play, "Watch four bots", Callable())
	MENU.action(play, MENU.GOLD, true)
	play.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(dashboard)
	dashboard.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	bar.position = Vector2(12, 10)
	bar.size.x = 1128
	dashboard.add_child(bar)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.add_theme_color_override("font_color", MENU.PALE)
	bar.add_child(heading)
	for factor in SPEEDS:
		var button := Button.new()
		_button(bar, button, str(factor) + "×", _speed.bind(factor))
		speeds.append(button)
	_button(bar, upgrades_button, "Upgrades", _show_upgrades)
	upgrades_button.tooltip_text = "Compare purchases by night (U)"
	_button(bar, pause_button, "Pause", _pause)
	_button(bar, auto_button, "Auto on", _auto)
	_button(bar, next, "End night", _advance)
	_button(bar, Button.new(), "Setup", _close)
	for i in 4:
		var view := LANE.new()
		view.lane = i
		view.position = Vector2(10 + (i % 2) * 570, 55 + floorf(i / 2.0) * 294)
		view.size = Vector2(562, 286)
		dashboard.add_child(view)
		view.stats.pressed.connect(_inspect.bind(i))
		lanes.append(view)
	dashboard.add_child(report)
	report.size = Vector2(640, 500)
	report.position = Vector2(256, 74)
	report.add_theme_stylebox_override("panel", MENU.panel())
	var column := VBoxContainer.new()
	report.add_child(column)
	column.add_child(report_title)
	MENU.section(report_title)
	column.add_child(table)
	_button(column, Button.new(), "Back to comparison", report.hide)
	dashboard.add_child(upgrades)
	upgrades.closed.connect(_return_from_upgrades)
	dashboard.hide()
	set_process(false)


func configure(base: Dictionary) -> void:
	config = base
	budget.clear()
	for amount in [0,600,1200,5000,15000,35000]:
		budget.add_item(str(amount), amount)
	if budget.get_item_index(config.budget) < 0:
		budget.add_item(str(config.budget), config.budget)
	budget.select(budget.get_item_index(config.budget))
	_preset(1 if config.get("compare_spending", false) else 0)


func _preset(axis: int) -> void:
	var players := ["patrol","booster","greedy","experienced"]
	if config.motion == "veteran":
		players = ["experienced","strafe","adaptive","veteran"]
	var presets := [players, PLANS, ["fortress","spread","clusters","beginner"], EFFECTS]
	for i in 4:
		for j in KEYS.size():
			var value = config.get(KEYS[j], "freeze")
			if axis == j:
				value = presets[axis][i]
			elif axis == 3 and j == 1 and value not in PULSE_PLANS:
				value = "hybrid2"
			choices[i][j].select(OPTIONS[j].find(value))
		choices[i][3].disabled = PLANS[choices[i][1].selected] not in PULSE_PLANS


func run(base: Dictionary, initial_speed: int, automatic: bool) -> void:
	config = base
	setup.hide()
	dashboard.show()
	report.hide()
	paused = false
	_speed(initial_speed)
	auto_next = automatic
	auto_button.text = "Auto on" if auto_next else "Auto off"
	pause_button.text = "Pause"
	clock = ProjectSettings.globalize_path("user://watch-%d-%d-" % [OS.get_process_id(), Time.get_ticks_usec()])
	night = 1
	upgrades.history.clear()
	_start_night()
	for i in 4:
		var lane := config.duplicate()
		for j in KEYS.size():
			lane[KEYS[j]] = OPTIONS[j][choices[i][j].selected]
		lane.watch = false
		lane.clock = clock
		lane.lane = i
		lane.budget = budget.get_selected_id()
		lanes[i].caption = "%d    %s  ·  %s  ·  %s" % [i+1, choices[i][0].text, lane.plan.capitalize(), lane.layout.capitalize()]
		if not choices[i][3].disabled:
			lanes[i].caption += "  ·  " + lane.pulse.capitalize()
		var pid := OS.create_process(OS.get_executable_path(), [
			"--headless","--disable-render-loop","--fixed-fps",str(int(config.fps)),
			"--path",ProjectSettings.globalize_path("res://"),"--script","tests/simulate_balance.gd","--",JSON.stringify(lane)])
		pids.append(pid)
		if pid <= 0:
			_error("Couldn't launch bot %d" % (i+1))
			await finished
			return
	set_process(true)
	await finished


func _start_night() -> void:
	complete = false
	ending = false
	automatic_at = 0
	target = 0
	last_update = Time.get_ticks_usec()
	last_progress = Time.get_ticks_msec()
	next.text = "End night"
	upgrades_button.disabled = true
	next.disabled = false
	heading.text = "Night %d / %d    ·    Preparing" % [night, config.nights]
	for view in lanes:
		view.update({})
	_send()


func _send() -> void:
	FEED.publish(clock, {"night":night, "tick":int(target), "finish":ending, "paused":paused})


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var elapsed := (now - last_update) * 0.000001
	if elapsed < 0.03:
		return
	last_update = now
	if complete:
		if auto_next and not paused and automatic_at > 0 and Time.get_ticks_msec() >= automatic_at:
			_advance()
		return
	var ready_count := 0
	var done := 0
	var slowest := INF
	for i in 4:
		var view = lanes[i]
		if not view.frame.get("outcome", ""):
			var data = FEED.read(clock + str(i))
			if data and data.night == night and (data.tick != view.frame.get("tick",-1) or data.outcome):
				view.update(data)
				last_progress = Time.get_ticks_msec()
		if not view.frame.is_empty():
			ready_count += 1
			if view.frame.outcome:
				done += 1
			else:
				slowest = minf(slowest, view.frame.tick)
	if ready_count == 4 and upgrades_button.disabled:
		var builds := []
		for i in 4:
			var build: Dictionary = lanes[i].frame.build
			build.name = "%d  ·  %s" % [i + 1, build.name]
			build.color = LANE.COLORS[i]
			builds.append(build)
		upgrades.history.append(builds)
		upgrades_button.disabled = false
	if done == 4:
		complete = true
		next.disabled = false
		next.text = "Next night" if night < config.nights else "Finish"
		heading.text = "Night %d / %d   ·   Complete" % [night, config.nights]
		if night < config.nights:
			automatic_at = Time.get_ticks_msec() + QUICK_RECAP_MS
		return
	if paused:
		last_progress = Time.get_ticks_msec()
		return
	if Time.get_ticks_msec() - last_progress > 20000:
		_error("Bot stopped responding. Return to setup.")
		return
	if ready_count == 4 and not ending:
		# Do not let a fast bot race ahead of the slowest active one.
		var previous := int(target)
		target = minf(target + minf(elapsed, 0.15) * config.fps * speed, slowest + maxf(2, config.fps * speed * 0.10))
		heading.text = "Night %d / %d   ·   %s   ·   %d running" % [night, config.nights, lanes[0].frame.sky, 4 - done]
		if int(target) != previous:
			_send()


func _show_upgrades() -> void:
	if upgrades_button.disabled:
		return
	resume_after_upgrades = not paused
	if resume_after_upgrades:
		_pause()
	upgrades.present()


func _return_from_upgrades() -> void:
	if resume_after_upgrades:
		_pause()
	upgrades_button.grab_focus()


func _inspect(i: int) -> void:
	if not paused:
		_pause()
	report_title.text = lanes[i].caption
	table.present(lanes[i].frame.run)
	report.show()


func _advance() -> void:
	report.hide()
	if complete:
		if night == config.nights:
			_close()
			return
		night += 1
		paused = false
		pause_button.text = "Pause"
		_start_night()
	else:
		ending = true
		if auto_next:
			_auto()
		next.disabled = true
		_send()


func _speed(value: int) -> void:
	speed = value
	for i in SPEEDS.size():
		speeds[i].modulate = MENU.GOLD if SPEEDS[i] == speed else Color.WHITE


func _pause() -> void:
	report.hide()
	paused = not paused
	pause_button.text = "Resume" if paused else "Pause"
	_send()


func _auto() -> void:
	auto_next = not auto_next
	auto_button.text = "Auto on" if auto_next else "Auto off"


func _error(message: String) -> void:
	heading.text = message
	next.disabled = true
	set_process(false)


func _close() -> void:
	set_process(false)
	_stop()
	dashboard.hide()
	setup.show()
	finished.emit()


func _stop() -> void:
	if clock.is_empty():
		return
	FEED.publish(clock, {"night":-1})
	# Let workers exit before the temporary profile is removed.
	var until := Time.get_ticks_msec() + 300
	while pids.any(func(pid): return pid > 0 and OS.is_process_running(pid)) and Time.get_ticks_msec() < until:
		OS.delay_msec(5)
	for suffix in ["","0","1","2","3"]:
		if FileAccess.file_exists(clock + suffix):
			DirAccess.remove_absolute(clock + suffix)
	clock = ""
	pids.clear()


func _exit_tree() -> void:
	_stop()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not dashboard.visible or upgrades.visible or not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_U: _show_upgrades()
		KEY_SPACE, KEY_ESCAPE, KEY_P: _pause()
		KEY_1, KEY_2, KEY_4, KEY_8: _speed(event.keycode - KEY_0)
		KEY_6: _speed(16)
		_: return
	get_viewport().set_input_as_handled()
