extends SceneTree

var failures := 0
var game: Node2D
var fx: Node2D


func _initialize() -> void:
	call_deferred("check")


func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + message)


func flare() -> void:
	var pickup: Node2D = game.pickups
	pickup.active = true
	pickup.kind = pickup.Kind.FLARE
	pickup.pickup_position = game.lantern.position
	pickup._collect()


func start() -> void:
	game.start_run()
	game._set_turrets_active(false)


func check() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	root.get_node("GameAudio").muted = true
	var display := root.get_node("DisplaySettings")
	display.quality = display.Quality.HIGH
	display.reduce_effects = false
	game = load("res://main.tscn").instantiate()
	game.save_path = "user://major-test-%d.json" % OS.get_process_id()
	root.add_child(game)
	current_scene = game
	game.set_process(false)
	game.lantern.set_process(false)
	game.lantern.set_physics_process(false)
	start()
	fx = game.get_node("MajorEffects")
	var combat := game.get_node("CombatEffects")
	var results := game.get_node("ResultsScreen")
	var center: Vector2 = game.lantern.global_position
	for i in 501:
		var target := game.encounters.ENEMY_SCENE.instantiate() as Node2D
		target.position = center + Vector2.RIGHT * (320 if i < 500 else 321)
		target.speed = 0.0
		game.add_child(target)
	flare()
	var killed := 0
	for enemy in get_nodes_in_group("enemies"):
		if enemy.is_queued_for_deletion():
			killed += 1
		else:
			expect(enemy.position.x == center.x + 321 and enemy.health == 1, "Outside edge stays untouched")
	expect(killed == 500 and combat.deaths == combat.MAX_DEATHS, "500 instant kills share one capped smoke budget")
	expect(fx.flare_radius == 320 and fx.flare_origin == center, "Wave matches gameplay radius and origin")
	fx._process(0.02)
	var shift: Vector2 = fx.forest.position
	expect(shift.length() > 0 and shift.length() <= 1.5 and game.lantern.global_position == center, "Only scenery moves")
	paused = true
	var left: float = fx.flare_left
	await process_frame
	await process_frame
	expect(fx.flare_left == left and fx.forest.position == shift, "Pause holds wave and scenery")
	paused = false
	display.quality = display.Quality.MEDIUM
	display.changed.emit()
	expect(fx.forest.position == Vector2.ZERO and fx.flare_left > 0, "Medium keeps wave and stops movement")
	fx._process(1.0)
	expect(not fx.is_processing(), "No idle processing")
	game.encounters._spawn_boss()
	var drencher = get_first_node_in_group("bosses")
	drencher.take_damage(2000)
	expect(fx.collapses.size() == 1 and fx.collapses[0].kind == fx.Boss.DRENCHER, "Drencher leaves a breaking heart and splash")
	for i in 8:
		fx.collapse(drencher)
	expect(fx.collapses.size() == 3, "Concurrent collapses are bounded")
	await process_frame
	await process_frame
	expect(not is_instance_valid(drencher) and not fx.collapses.is_empty(), "Animation outlives the boss")
	display.reduce_effects = true
	display.changed.emit()
	flare()
	expect(fx.collapses.is_empty() and fx.kick_left == 0 and fx.flare_left > 0, "Reduced Effects leaves the Flare outline")
	game.lantern.take_damage(10000)
	expect(not fx.is_processing() and results.overlay.modulate.a == 1, "Reduced defeat is immediate")
	game.continue_to_preparation()
	display.reduce_effects = false
	display.quality = display.Quality.LOW
	display.changed.emit()
	start()
	flare()
	expect(fx.kick_left == 0 and fx.flare_left > 0, "Low avoids scenery motion")
	game.end_run(false, true)
	expect(fx.dawn and not fx.sky.visible, "Low uses a simple dawn ring")
	game.continue_to_preparation()
	display.quality = display.Quality.HIGH
	display.changed.emit()
	var toast = game.get_node("AchievementToasts")
	toast._process(5.0) # Let the earlier Drencher notification expire.
	start()
	game.lantern.elapsed = game.night_duration()
	game.encounters.update_final_encounter()
	var snuffer = get_first_node_in_group("final_bosses")
	snuffer._process(snuffer.arrival_remaining)
	snuffer.global_position = center + Vector2.UP * 120
	snuffer.health = 17.0
	flare()
	expect(snuffer.health == 1.0 and game.phase == game.Phase.RUNNING, "Flare caps boss damage at sixteen")
	flare()
	expect(game.last_run.victory and results.continue_button.has_focus(), "Killing Flare immediately completes the run")
	toast._process(0.1)
	expect(not toast.panel.visible and toast.queue.has("defeat_snuffer"), "First win queues the achievement without covering dawn")
	expect(fx.dawn and fx.sky.visible and fx.collapses.size() == 1 and fx.collapses[0].kind == fx.Boss.SNUFFER, "Final collapse survives run cleanup")
	expect(game.pickups.notice_remaining == 0 and fx.flare_left == 0, "No stray pickup notice or wave")
	fx._process(0.19)
	expect(fx.forest.position.length() <= 2, "Boss motion stays within two pixels")
	fx._process(1.8)
	expect(fx.sky.visible and fx.ending_left > 0, "Rays linger after the Snuffer falls")
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = center
	root.push_input(touch)
	touch.pressed = false
	root.push_input(touch)
	expect(results.overlay.modulate.a == 1.0 and game.phase == game.Phase.RESULTS, "A tap reveals the card without leaving victory")
	game.continue_to_preparation()
	toast._process(0.1)
	expect(toast.panel.visible and toast.label.text.contains("Last Light Standing"), "The queued achievement survives a quick Continue")
	expect(not fx.is_processing() and not fx.sky.visible and fx.forest.position == Vector2.ZERO, "Quick Continue clears all effects")
	expect(results.overlay.modulate.a == 1 and results.overlay.color == results.normal_overlay_color, "Overlay restored")
	start()
	# Touch input can change the playable area for the next run.
	var last_position: Vector2 = game.lantern.global_position
	game.lantern.take_damage(10000)
	expect(not fx.dawn and fx.sky.visible and fx.wick == last_position, "Darkness closes around the lantern")
	fx._process(2.0)
	expect(not fx.is_processing() and not fx.sky.visible, "Defeat retires its shader")
	game.continue_to_preparation()
	start()
	game.end_run(true)
	expect(not fx.is_processing() and not fx.sky.visible, "Voluntary ending skips the sequence")
	game.continue_to_preparation()
	await check_atmosphere(display)
	var achievements_path: String = game.achievements.path
	var path: String = game.save_path
	game.free()
	DirAccess.remove_absolute(achievements_path)
	DirAccess.remove_absolute(path)
	print("Major effect checks: %d failures" % failures)
	quit(1 if failures else 0)


func check_atmosphere(display) -> void:
	start()
	var forest = game.clearing
	var backdrop = forest.atmosphere
	var weather = forest.weather
	game.lantern.elapsed = 300.0
	game._process(0.0)
	var drencher = get_first_node_in_group("bosses")
	backdrop._process(1.5)
	expect(backdrop.fields[0].z == 1.0, "Drencher lights the forest")
	game.lantern.elapsed = 600.0
	game._process(0.0)
	var keeper = get_first_node_in_group("rainkeepers")
	backdrop._process(1.5)
	expect(backdrop.fields[1].z == 1.0 and backdrop.fields[0].z == 0.0, "Rainkeeper takes precedence")
	expect(weather.thunder_delay > 0.0 and drencher.health > 0.0, "Storm arrives with the Drencher still alive")
	keeper._process(keeper.arrival_remaining)
	keeper.take_damage(keeper.max_health)
	expect(fx.collapses.size() == 1 and fx.collapses[0].kind == fx.Boss.RAINKEEPER, "Rainkeeper leaves a sinking crown")
	await process_frame
	await process_frame
	fx._process(fx.COLLAPSE_TIME)
	expect(fx.collapses.is_empty(), "Crown and ripple retire with the collapse")
	backdrop._process(1.5)
	expect(backdrop.fields[1].z == 0.0 and backdrop.fields[0].z == 1.0, "Surviving Drencher regains its light")
	game.lantern.elapsed = 872.0
	game._process(0.0)
	backdrop._process(1.5)
	var still: float = forest.time
	forest._process(1.0)
	expect(still == forest.time and backdrop.fields[0].z == 0.0, "The last half-minute stills even a surviving boss backdrop")
	game.lantern.elapsed = game.night_duration()
	game._process(0.0)
	var final = get_first_node_in_group("final_bosses")
	backdrop._process(1.5)
	expect(backdrop.visible and backdrop.halo < 1.0, "Snuffer draws in the lantern glow")
	var frozen: float = backdrop.time
	paused = true
	await process_frame
	await process_frame
	expect(backdrop.time == frozen, "Pause freezes the shadow")
	paused = false
	final._process(final.arrival_remaining)
	final.take_damage(final.max_health * 0.75)
	backdrop._process(2.0)
	expect(backdrop.fields[2].w == 1.0, "Desperation changes the shadow")
	display.reduce_effects = true
	display.changed.emit()
	expect(not backdrop.visible and not backdrop.is_processing() and backdrop.halo == 1.0, "Reduced effects puts the full glow back")
	display.reduce_effects = false
	display.changed.emit()
	backdrop._process(1.5)
	expect(backdrop.visible, "Re-enabling effects follows the live encounter")
	game.end_run(true)
	game.continue_to_preparation()
	expect(not backdrop.visible and backdrop.halo == 1.0 and not backdrop.is_processing(), "No shadow carries over into preparation")
