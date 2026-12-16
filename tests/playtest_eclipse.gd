extends SceneTree

# A disposable offline refuge with all seven towers and the normal game camera.
# godot --windowed --script tests/playtest_eclipse.gd
# Append -- --snuffer for the enraged boss and a maxed Eclipse. F5 replays it.
# Append -- --codex to start on the unlocked Towers page.
# Append -- --sparks for all four upgrade tiers and a maxed Eclipse.
var game
var captures := OS.get_environment("LLL_ECLIPSE_CAPTURE")
var next_pack := 0.0


func _initialize() -> void:
	_launch.call_deferred()


func _launch() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	root.title = "Little Last Light  ·  Eclipse"
	game = load("res://main.tscn").instantiate()
	game.save_path = "user://eclipse-demo-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
	root.add_child(game)
	current_scene = game
	await process_frame
	game.get_node("Diagnostics").hide()
	game.get_node("AchievementToasts").hide()
	game.unlocked_towers.assign(game.BOSS_TOWERS)
	game.banked_energy = 15000
	var prep = game.get_node("PreparationUI")
	var build = game.get_node("BuildController")
	var center: Vector2 = game.get_arena_rect().get_center()
	if "--snuffer" in OS.get_cmdline_user_args():
		_prepare_snuffer(center)
		return
	var sparks := "--sparks" in OS.get_cmdline_user_args()
	if sparks:
		_max_eclipse()
		game.specialist_levels.reach = 1
		game.splash_level = 5
		game.storm_levels.conduction = 5
		game.storm_levels.downpour = 5
	var starter = get_first_node_in_group("turrets")
	starter.position = center + Vector2(-75, -48 if sparks else 0)
	game.configure_turret(starter)
	var layout := {"eclipse": Vector2(75, -48), "ember": Vector2(75, 48)}
	if sparks:
		layout.stormglass = Vector2(-75, 48)
	for kind in layout:
		build.begin_placement(kind)
		build.try_place(center + layout[kind])
	if captures:
		await _capture("placement")
	if captures or "--codex" in OS.get_cmdline_user_args():
		prep.open_view(prep.View.CODEX)
		prep.codex_page.select(5)
		prep.codex_page.selected.grab_focus()
		if not captures:
			return
		await _capture("codex")
	prep.open_view(prep.View.UPGRADES)
	prep.workshop.tabs.eclipse.grab_focus()
	if captures:
		await create_timer(0.64).timeout
		await _capture("workshop")
		game.start_run()
	while game.phase == game.Phase.PREPARATION:
		await process_frame
	# A small first pack lets the real tower pair fire immediately.
	for i in 9:
		game.encounters._spawn_enemy()
		var enemy = get_nodes_in_group("enemies").back()
		enemy.position = center + Vector2(300 + 42 * (i % 3), 54 * (floori(i / 3.0) - 1))
		enemy.health = 3
		enemy.max_health = 3
	if captures:
		await create_timer(1.32).timeout
		await _capture("combat")
		quit()


func _max_eclipse() -> void:
	for key in game.eclipse_levels:
		game.eclipse_levels[key] = game.upgrade_cap(key)


func _prepare_snuffer(center: Vector2) -> void:
	root.title = "Little Last Light  ·  The Snuffer & Eclipse  ·  F5 to replay"
	game.damage_level = 1
	game.fire_rate_level = game.upgrade_cap("fire_rate")
	game.proximity_level = game.upgrade_cap("proximity")
	game.health_level = game.upgrade_cap("health")
	game.configure_lantern()
	_max_eclipse()
	var layout := {"damage": Vector2(72, 55), "sniper": Vector2(72, -55),
		"ember": Vector2(-72, 55), "eclipse": Vector2(-72, -55)}
	var build = game.get_node("BuildController")
	var starter = get_first_node_in_group("turrets")
	starter.position = center + layout.damage
	game.configure_turret(starter)
	for kind in ["sniper", "ember", "eclipse"]:
		build.begin_placement(kind)
		build.try_place(center + layout[kind])
	root.window_input.connect(_replay)
	process_frame.connect(_packs)
	_start_fight()


func _start_fight() -> void:
	game.start_run()
	game.lantern.elapsed = game.night_duration()
	game.pickups.next_spawn = INF
	# Keep the real fight, but replace ordinary spawns with packs opposite the boss.
	var director = game.encounters
	director.boss_spawned = true
	director.rainkeeper_spawned = true
	director.next_charger_time = INF
	director.spawn_progress = -INF
	director.update_final_encounter()
	var boss = get_first_node_in_group("final_bosses")
	boss.position = game.get_arena_rect().get_center() + Vector2(265, -36)
	boss.health = boss.max_health * 0.49
	boss.enraged = true
	boss.volley_next = false
	next_pack = game.lantern.elapsed + 2.1
	game.get_node("GameHUD").refresh()


func _packs() -> void:
	if paused or game.phase != game.Phase.RUNNING or game.lantern.elapsed < next_pack:
		return
	next_pack += 5.0
	var center: Vector2 = game.get_arena_rect().get_center()
	for i in 9:
		var enemy = game.encounters.ENEMY_SCENE.instantiate()
		enemy.target = game.lantern
		enemy.max_health = 9
		enemy.position = center + Vector2(-417 - 36 * (i % 3), -65 + 54 * (floori(i / 3.0) - 1))
		game.add_child(enemy)


func _replay(event: InputEvent) -> void:
	if paused or not event is InputEventKey or not event.pressed or event.echo or event.keycode != KEY_F5:
		return
	if game.phase == game.Phase.RUNNING:
		game.end_run(true)
	if game.phase == game.Phase.RESULTS:
		game.continue_to_preparation()
		_start_fight()


func _capture(label: String) -> void:
	for i in 5:
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	if frame.get_width() > 1500:
		frame.resize(1280, roundi(1280.0 * frame.get_height() / frame.get_width()))
	frame.save_png(captures.path_join(label + ".png"))
