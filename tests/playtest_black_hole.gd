extends SceneTree

# godot --windowed --script tests/playtest_black_hole.gd
var game
var title := VBoxContainer.new()
var waiting := true
var wave := 0
var next_wave := 0.0


func _initialize() -> void:
	_launch.call_deferred()


func _launch() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	root.title = "Little Last Light   ·   Black Hole   ·   F5 to restart"
	game = load("res://main.tscn").instantiate()
	game.save_path = "user://black-hole-demo-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
	root.add_child(game)
	current_scene = game
	await process_frame
	game.set_process(false)
	game.get_node("Diagnostics").hide()
	game.get_node("AchievementToasts").hide()
	game.get_node("Turret").free()
	game.health_level = 5
	game.configure_lantern()
	var hud = game.get_node("GameHUD")
	hud.schedule_text.hide()
	hud.threat.hide()
	hud.add_child(title)
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 85
	title.add_theme_constant_override("separation", 6)
	for line in [["B L A C K   H O L E", 27, "e0c6ff"], ["Run right through the pickup. Darkened Pursuers are safe to cross.", 16, "f3eafa"],
			["Space or Ⓐ to begin   ·   F5 to restart", 15, "ffce88"]]:
		var text := Label.new()
		text.text = line[0]
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.add_theme_font_size_override("font_size", line[1])
		text.add_theme_color_override("font_color", Color(line[2]))
		text.add_theme_color_override("font_outline_color", Color("#100c21"))
		text.add_theme_constant_override("outline_size", 5)
		title.add_child(text)
	root.window_input.connect(_input)
	process_frame.connect(_advance)
	_begin()


func _begin() -> void:
	game.start_run()
	game.night.next_event = INF
	game.lantern.set_brightness(0)
	game.lantern.position.x -= 150
	game.lantern.set_process(false)
	game.lantern.set_physics_process(false)
	game.lantern.set_process_unhandled_input(false)
	game.pickups.next_spawn = INF
	game.pickups.set_process(false)
	wave = 0
	next_wave = 4
	waiting = true
	_offer(game.get_arena_rect().get_center())
	_pack(0, 56)
	title.show()


func _offer(point: Vector2) -> void:
	var pickups = game.pickups
	pickups.kind = pickups.Kind.BLACK_HOLE
	pickups.pickup_position = point
	pickups.remaining = pickups.LIFETIME
	pickups.active = true
	pickups.explained_kinds[pickups.kind] = true
	pickups.queue_redraw()


func _pack(angle: float, count: int) -> void:
	for i in count:
		var enemy = game.encounters.ENEMY_SCENE.instantiate()
		enemy.target = game.lantern
		enemy.max_health = 5.0 + float(i % 6)
		var away := Vector2.from_angle(angle + ((i % 8) - 3.5) * 0.15 + (i / 8 % 2) * 0.06)
		enemy.position = game.lantern.position - away * (165 + (i / 8) * 36)
		enemy.heading = away
		game.add_child(enemy)
		enemy.set_process(not waiting)


func _input(event: InputEvent) -> void:
	if paused or event.is_echo():
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_F5:
		if game.phase == game.Phase.RUNNING:
			game.end_run(true)
		if game.phase == game.Phase.RESULTS:
			game.continue_to_preparation()
		_begin()
	elif waiting and event.is_action_pressed("cycle_brightness"):
		root.set_input_as_handled()
		waiting = false
		title.hide()
		game.lantern.set_process(true)
		game.lantern.set_physics_process(true)
		game.lantern.set_process_unhandled_input.call_deferred(true)
		game.pickups.set_process(true)
		for enemy in get_nodes_in_group("enemies"):
			enemy.set_process(true)


func _advance() -> void:
	if game.phase == game.Phase.PREPARATION:
		_begin()
	if paused or waiting or game.phase != game.Phase.RUNNING:
		return
	if game.lantern.elapsed >= next_wave:
		wave += 1
		next_wave += 4
		_pack(0.85 * wave, 16)
	if not game.pickups.active and game.pickups.bonuses.is_empty():
		var center: Vector2 = game.get_arena_rect().get_center()
		var side := -1 if game.lantern.position.x >= center.x else 1
		_offer(center + Vector2(side * 185, 0))


func _finalize() -> void:
	if is_instance_valid(game):
		for path in [game.save_path, game.achievements.path]:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
