extends CanvasLayer

# Jump between looks with 1–6, or let a single accelerated night unfold.
const NAMES := ["Dusk", "Mist", "Drencher", "Rainkeeper", "Snuffer", "Dawn"]
const TIMES := [0.0, 150.0, 300.0, 600.0, 900.0, 900.0]
const TINTS := ["97d9ff", "bcc9ff", "71e7d2", "b0cfee", "dfa7ff", "ffda84"]
const SECONDS := 7.0
const SUNRISE := preload("res://art/clearing.gd").SUNRISE_SECONDS
const DAWN_START := 5.0 * SECONDS - SUNRISE
var playhead := 0.0
var playing := true
var controls := VBoxContainer.new()
var tabs: Array[Button] = []
var toggle := Button.new()
var hdr := Button.new()
var selected := -1
var boss_preview := "--bosses" in OS.get_cmdline_user_args()
var arrival := -1.0
@onready var game := get_parent()


func _enter_tree() -> void:
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	ProjectSettings.set_setting("leaderboard/api_url", "")
	var display := get_node("/root/DisplaySettings")
	var sound := get_node("/root/GameAudio")
	display.settings_path = "user://night-colors-display.cfg"
	sound.settings_path = "user://night-colors-audio.cfg"
	display.load_settings()
	sound.load_settings()


func _ready() -> void:
	layer = 18
	get_window().title = "Little Last Light · M20.5 · A Changing Night"
	controls.add_theme_constant_override("separation", 10)
	add_child(controls)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	controls.add_child(row)
	for i in NAMES.size():
		var button := Button.new()
		button.text = "%d  %s" % [i + 1, NAMES[i]]
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_seek.bind(i))
		row.add_child(button)
		tabs.append(button)
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.custom_minimum_size.x = 72
	toggle.pressed.connect(_toggle)
	row.add_child(toggle)
	hdr.focus_mode = Control.FOCUS_NONE
	hdr.custom_minimum_size.x = 94
	hdr.pressed.connect(DisplaySettings.toggle_hdr)
	DisplaySettings.hdr_changed.connect(_refresh_hdr)
	row.add_child(hdr)
	_refresh_hdr()
	var hint := Label.new()
	hint.text = "1–6   Stage     ·     L   Lightning     ·     D   Dawn     ·     T   Play / pause     ·     H   Hide controls\nMove the mouse to guide the lantern"
	if boss_preview:
		hint.text = "3–5   Boss arrivals     ·     F   Snuffer phase     ·     T   Replay     ·     D   Dawn     ·     H   Hide controls\nMove the lantern with the mouse  ·  Invincible"
	hint.text += "     ·     Esc   Pause / resume"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", Color("#d2e1f7"))
	hint.add_theme_constant_override("outline_size", 4)
	hint.add_theme_color_override("font_outline_color", Color("#111727"))
	hint.add_theme_font_size_override("font_size", 14)
	controls.add_child(hint)
	get_viewport().size_changed.connect(_layout)
	game.ready.connect(_begin, CONNECT_ONE_SHOT)


func _refresh_hdr() -> void:
	hdr.text = "HDR: On" if DisplaySettings.hdr_enabled else "HDR: Off"
	hdr.disabled = not DisplaySettings.hdr_available


func _begin() -> void:
	game.start_run()
	# Use the game's pause controls without offering to bank a simulated run.
	var pause = game.get_node("PauseScreen")
	pause.summary.hide()
	pause.end_run_button.hide()
	pause.get_node("Overlay/Card/Content/EndNote").hide()
	pause.settings_button.hide()
	game.set_process(false)
	game.lantern.set_process(false)
	game.pickups.set_process(false)
	game.get_node("GameHUD").hide()
	game.get_node("Diagnostics").hide()
	if boss_preview:
		game.damage_taken_factor = 0.0
		game._set_turrets_active(false)
		var args := OS.get_cmdline_user_args()
		_seek(4 if "--snuffer" in args else (3 if "--rainkeeper" in args else 2))
		arrival = 3.0
		return
	if "--dawn" in OS.get_cmdline_user_args():
		playhead = 4.0 * SECONDS
	elif "--weather" in OS.get_cmdline_user_args():
		_seek(3)
		return
	_apply()


func _layout() -> void:
	var size := get_viewport().get_visible_rect().size
	controls.reset_size()
	var factor := minf(1.0, (size.x - 32) / controls.size.x)
	controls.scale = Vector2.ONE * factor
	controls.position = Vector2((size.x - controls.size.x * factor) * 0.5, size.y - controls.size.y * factor - 24)


func _seek(index: int) -> void:
	if not boss_preview and playhead >= DAWN_START:
		get_node("/root/GameAudio").stop_combat()
	if boss_preview:
		_clear_preview()
		if index in [2, 3, 4]:
			arrival = 2.6 if index == 4 else 0.8
	playhead = index * SECONDS
	playing = false
	_apply()


func _clear_preview() -> void:
	arrival = -1.0
	game._clear_enemies()
	game.encounters.reset()
	game.clearing.reset()
	game.get_node("MajorEffects").reset()
	get_node("/root/GameAudio").stop_combat()
	game.lantern.get_node("Ambience").forest.reset()


func _toggle() -> void:
	if boss_preview:
		_seek(selected)
		return
	if playhead >= SECONDS * 5:
		playhead = 0.0
	playing = not playing
	_apply()


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		game.lantern.position = event.position.clamp(Vector2.ZERO, get_viewport().get_visible_rect().size)
		return
	if event is not InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode >= KEY_1 and event.keycode <= KEY_6:
		_seek(event.keycode - KEY_1)
	elif event.keycode == KEY_L:
		_seek(3)
		game.clearing.weather.strike()
	elif event.keycode == KEY_D:
		if boss_preview:
			_clear_preview()
		playhead = DAWN_START - 0.6
		playing = true
		_apply()
	elif boss_preview and event.keycode == KEY_F:
		var boss = get_tree().get_first_node_in_group("final_bosses")
		if boss and not boss.desperate:
			boss.take_damage(boss.max_health * (0.20 if boss.enraged else 0.52))
	elif event.keycode == KEY_T:
		_toggle()
	elif event.keycode == KEY_H:
		controls.visible = not controls.visible
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if arrival >= 0.0:
		arrival -= delta
		if arrival <= 0.0:
			arrival = -1.0
			match selected:
				2: game.encounters._spawn_boss()
				3: game.encounters.update_rainkeeper_encounter()
				4: game.encounters.update_final_encounter()
	if playing:
		if playhead < DAWN_START and playhead + delta >= DAWN_START:
			get_node("/root/GameAudio").play_dawn()
		playhead = minf(5.0 * SECONDS, playhead + delta)
		playing = playhead < 5.0 * SECONDS
		_apply()


func _apply() -> void:
	var stage := mini(floori(playhead / SECONDS), 5)
	var blend := clampf((playhead - stage * SECONDS - 3.0) / 4.0, 0.0, 1.0)
	if stage == 4:
		blend = clampf((playhead - DAWN_START) / SUNRISE, 0.0, 1.0)
	game.lantern.elapsed = lerpf(TIMES[stage], TIMES[mini(5, stage + 1)], blend)
	game.clearing.set_stage(stage + blend)
	toggle.text = "Pause" if playing else "Play"
	if boss_preview:
		toggle.text = "Replay"
	if selected == stage:
		return
	selected = stage
	var clock: String = game.get_node("GameHUD").format_time(TIMES[stage]) if stage < 5 else "Victory"
	get_window().title = "Little Last Light · M20.4 · %s · %s" % [clock, NAMES[stage]]
	var forest = game.lantern.get_node("Ambience").forest
	if is_inf(forest.wait) and stage < 4:
		forest.reset()
	for i in tabs.size():
		var color := Color(TINTS[i])
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(9)
		style.set_content_margin_all(11)
		style.bg_color = color if i == stage else Color("#0a1022e6")
		style.border_color = color * Color(1, 1, 1, 0.5)
		style.set_border_width_all(1)
		tabs[i].add_theme_stylebox_override("normal", style)
		tabs[i].add_theme_color_override("font_color", Color("#0d1831") if i == stage else color)
	_layout.call_deferred()
