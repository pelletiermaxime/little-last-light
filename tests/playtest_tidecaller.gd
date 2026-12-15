extends SceneTree

# Skip to the last hit, then try two boss towers in a disposable, offline run.
# Pass -- --stormglass to start at the Rainkeeper instead of the Drencher.
var game
var storm := "--stormglass" in OS.get_cmdline_user_args()
var captures := OS.get_environment("LLL_STORM_CAPTURE" if storm else "LLL_TIDE_CAPTURE")


func _initialize() -> void:
	launch.call_deferred()


func launch() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	var kind := "stormglass" if storm else "tidecaller"
	root.title = "Little Last Light · " + kind.capitalize()
	game = load("res://main.tscn").instantiate()
	game.save_path = "user://%s-tour-%s.json" % [kind, Crypto.new().generate_random_bytes(8).hex_encode()]
	root.add_child(game)
	current_scene = game
	game.get_node("Diagnostics").hide()
	if captures or storm:
		game.get_node("AchievementToasts").hide()
	if storm:
		game.unlocked_towers.append("tidecaller")
	game.banked_energy = 6500
	game.health_level = 5
	game.configure_lantern()
	process_frame.connect(_keep_lit)
	await process_frame
	game.start_run()
	game.lantern.elapsed = 600 if storm else 300
	game.pickups.next_spawn = game.lantern.elapsed + 40
	if storm:
		game.encounters.boss_spawned = true
		game.encounters._spawn_rainkeeper()
	else:
		game.encounters._spawn_boss()
	var boss = get_first_node_in_group("bosses")
	boss.position = game.lantern.position + Vector2(225, -68)
	if storm:
		boss._process(3.01)
	else:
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
		build.begin_placement(kind)
		build.try_place(center + Vector2(86 * side, -20))
	var upgrades := ["conduction", "conduction", "downpour", "thunderhead"] if storm else ["undertow", "high_tide", "rising_waters"]
	for upgrade in ["damage", "fire_rate", "fire_rate"] + upgrades:
		game.buy_upgrade(upgrade)
	if captures:
		await capture("placement")
		prep.open_view(prep.View.UPGRADES)
		prep.workshop.tabs[kind].grab_focus()
		if storm:
			await create_timer(0.55, false).timeout
		await capture("upgrades")
		prep.codex_page.select(5)
		prep.open_view(prep.View.CODEX)
		await capture("codex")
	game.start_run()
	game.lantern.elapsed = 125
	game.pickups.next_spawn = 150
	# Two packs enter the towers’ range from opposite sides.
	for side in [-1, 1]:
		for i in 6:
			game.encounters._spawn_enemy()
			var shadow = get_nodes_in_group("enemies").back()
			if storm:
				var offset := Vector2(196, -6) if i == 0 else Vector2(205 + (i - 1) * 16, 16 if i % 2 == 1 else -44)
				shadow.position = center + Vector2(side * offset.x, offset.y)
				shadow.health = 12
				shadow.max_health = 12
			else:
				shadow.position = center + Vector2(side * (240 + (i % 3) * 50), -35 + floori(i / 3.0) * 40)
	if captures:
		await create_timer(0.66 if storm else 0.16, false).timeout
		await capture("storm" if storm else "wave")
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
