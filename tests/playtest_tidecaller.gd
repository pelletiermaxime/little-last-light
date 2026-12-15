extends SceneTree

# Skip to the last hit, then try two Tidecallers in a disposable, offline run.
var game
var captures := OS.get_environment("LLL_TIDE_CAPTURE")


func _initialize() -> void:
	launch.call_deferred()


func launch() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	root.title = "Little Last Light · M25.4.1 · Tidecaller"
	game = load("res://main.tscn").instantiate()
	game.save_path = "user://tidecaller-tour-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
	root.add_child(game)
	current_scene = game
	game.get_node("Diagnostics").hide()
	if captures:
		game.get_node("AchievementToasts").hide()
	game.banked_energy = 6500
	game.health_level = 5
	game.configure_lantern()
	process_frame.connect(_keep_lit)
	await process_frame
	game.start_run()
	game.lantern.elapsed = 300
	game.pickups.next_spawn = 340
	game.encounters._spawn_boss()
	var boss = get_first_node_in_group("bosses")
	boss.position = game.lantern.position + Vector2(225, -68)
	boss.last_puddle = boss.position
	boss.arrival_remaining = 0.0
	boss.health = 12
	await create_timer(2.0, false).timeout
	if not is_instance_valid(boss) or game.phase != game.Phase.RUNNING:
		process_frame.disconnect(_keep_lit)
		return
	boss.take_damage(9999)
	await create_timer(3.1, false).timeout
	await capture("unlock")
	if not captures:
		await create_timer(3.6, false).timeout
	if game.phase != game.Phase.RUNNING:
		process_frame.disconnect(_keep_lit)
		return
	game.end_run(true)
	await capture("results")
	await process_frame
	game.continue_to_preparation()
	var prep = game.get_node("PreparationUI")
	var build = game.get_node("BuildController")
	prep.open_view(prep.View.PLACEMENT)
	var center: Vector2 = game.get_arena_rect().get_center()
	get_first_node_in_group("turrets").position = center + Vector2(0, 80)
	for side in [-1, 1]:
		build.begin_placement("tidecaller")
		build.try_place(center + Vector2(86 * side, -20))
	for kind in ["damage", "fire_rate", "fire_rate", "undertow", "high_tide", "rising_waters"]:
		game.buy_upgrade(kind)
	if captures:
		await capture("placement")
		prep.open_view(prep.View.UPGRADES)
		prep.workshop.tabs.tidecaller.grab_focus()
		await capture("upgrades")
		prep.codex_page.select(5)
		prep.open_view(prep.View.CODEX)
		await capture("codex")
	game.start_run()
	game.lantern.elapsed = 125
	game.pickups.next_spawn = 150
	# Stage two approaching packs so both wave directions are easy to see.
	for side in [-1, 1]:
		for i in 6:
			game.encounters._spawn_enemy()
			get_nodes_in_group("enemies").back().position = center + Vector2(side * (240 + (i % 3) * 50), -35 + floori(i / 3.0) * 40)
	if captures:
		await create_timer(0.16, false).timeout
		await capture("wave")
		quit()
		return
	while game.phase == game.Phase.RUNNING:
		await process_frame
	process_frame.disconnect(_keep_lit)


func _keep_lit() -> void:
	if game.phase == game.Phase.RUNNING:
		game.lantern.health = game.lantern.max_health


func capture(label: String) -> void:
	if captures.is_empty():
		return
	for i in 4:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(captures.path_join(label + ".png"))
	print("Captured ", label)
