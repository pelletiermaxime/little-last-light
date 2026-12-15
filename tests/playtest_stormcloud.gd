extends SceneTree

# godot --windowed --resolution 1280x800 --script tests/playtest_stormcloud.gd
const Tower := preload("res://turrets/stormglass.gd")
var mode := Label.new()
var maxed := false
var game
var towers: Array[Tower] = []
var wave_timer := Timer.new()


func _initialize() -> void:
	launch.call_deferred()


func launch() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	root.title = "Little Last Light  ·  Stormglass  ·  Clouds"
	game = load("res://main.tscn").instantiate()
	game.save_path = "user://cloud-demo-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
	root.add_child(game)
	current_scene = game
	await process_frame
	game.get_node("Diagnostics").hide()
	game.get_node("AchievementToasts").hide()
	for old in get_nodes_in_group("turrets"):
		old.free()
	game.unlocked_towers.append("stormglass")
	game.banked_energy = 15000
	for side in [-1, 1]:
		var tower: Tower = game.STORMGLASS_SCENE.instantiate()
		tower.position = game.get_arena_rect().get_center() + Vector2(side * 98, 0)
		game.configure_turret(tower)
		game.add_child(tower)
		towers.append(tower)
	var layer := CanvasLayer.new()
	game.add_child(layer)
	layer.add_child(mode)
	mode.position = Vector2(22, 14)
	mode.modulate = Color("#c3e1ff")
	mode.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.window_input.connect(_input_mode)
	game.start_run()
	game.get_node("GameHUD").hide()
	game.pickups.next_spawn = INF
	process_frame.connect(_keep_lit)
	game.add_child(wave_timer)
	wave_timer.timeout.connect(_wave)
	_wave()


func _input_mode(event: InputEvent) -> void:
	if paused or game.phase != game.Phase.RUNNING or not event is InputEventKey:
		return
	if event.keycode == KEY_B and event.pressed and not event.echo:
		maxed = not maxed
		for key in game.storm_levels:
			game.storm_levels[key] = game.upgrade_cap(key) if maxed else 0
		for tower in towers:
			tower.reset_attack()
			game.configure_turret(tower)
		_wave()


func _keep_lit() -> void:
	if game.phase != game.Phase.RUNNING:
		process_frame.disconnect(_keep_lit)
		root.window_input.disconnect(_input_mode)
		wave_timer.stop()
		mode.hide()
		game.get_node("GameHUD").show()
		return
	mode.visible = not paused
	game.lantern.health = game.lantern.max_health
	game.lantern.elapsed = 5
	game.encounters.spawn_progress = 0


func _wave() -> void:
	wave_timer.start(7.2)
	mode.text = "Stormglass   ·   %s      [B]  Switch upgrades" % ("Max" if maxed else "Base")
	for survivor in get_nodes_in_group("enemies"):
		survivor.queue_free()
	for i in 2:
		for lane in 3:
			var angle := (lane - 1) * 0.79
			var axis := Vector2(-1 if i == 0 else 1, 0).rotated(angle)
			for j in 6:
				var enemy = game.encounters.ENEMY_SCENE.instantiate()
				enemy.target = game.lantern
				enemy.speed = 37
				enemy.max_health = 3
				enemy.contact_damage_per_second = 0
				enemy.position = towers[i].position + axis * (293 + 20 * i + 18 * lane + 16 * j) + axis.orthogonal() * (16 if j % 2 else -16)
				game.add_child(enemy)
