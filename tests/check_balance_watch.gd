extends "res://tests/simulate_balance.gd"

func _initialize() -> void:
	_check.call_deferred()


func _capture(name: String) -> void:
	for i in 5:
		await process_frame
	if OS.has_environment("LLL_WATCH_CAPTURE"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("LLL_WATCH_CAPTURE").path_join(name + ".png"))


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _check_veteran() -> void:
	var player := BOT.new()
	player.begin(game, {"motion":"veteran"})
	var pack := []
	for i in 24:
		game.encounters._spawn_enemy()
		var enemy: Node2D = get_nodes_in_group("enemies").back()
		enemy.position = player.home + Vector2(300, 0)
		pack.append(enemy)
		if i == 19:
			assert(player._veteran_light(self, 1) == 2)
		if i == 21:
			assert(player._veteran_light(self, 2) == 2 and player._veteran_light(self, 1) == 1)
	assert(player._veteran_light(self, 2) == 1)
	game.pickups.kindling_remaining = 5
	assert(player._veteran_light(self, 1) == 2)
	var hp: float = game.lantern.health
	game.lantern.health = game.lantern.max_health * 0.2
	assert(player._veteran_light(self, 2) == 0)
	game.lantern.health = hp
	pack[0].add_to_group("bosses")
	assert(player._veteran_light(self, 2) == 0)
	pack[0].remove_from_group("bosses")
	game.pickups.kindling_remaining = 0
	assert(not player._overwhelmed(player.home))
	for i in 4:
		pack[i].position = player.home + Vector2(90, 0)
	assert(player._overwhelmed(player.home))
	game.pickups.charges = 3
	assert(not player._overwhelmed(player.home))
	game.pickups.charges = 0
	game.pickups.stillness_remaining = 5.0
	game.pickups._freeze_enemies()
	player._scan(player.home)
	assert(not player._overwhelmed(player.home) and player.threats.is_empty())
	game.pickups.stillness_remaining = 0.3
	player._scan(player.home)
	assert(player._overwhelmed(player.home) and not player.threats.is_empty())
	game.pickups._thaw_enemies()
	game.pickups.stillness_remaining = 0.0
	for i in 4:
		pack[i].captured = true
	player._scan(player.home)
	assert(not player._overwhelmed(player.home) and player.threats.is_empty())
	for i in 4:
		pack[i].captured = false
	player.escaping = true
	assert(player._overwhelmed(player.home + Vector2(-190, 0)))
	for enemy in pack:
		enemy.free()
	assert(not player._overwhelmed(player.home))
	var turret = game.get_node("Turret")
	var afterglow = game.pickups.Kind.AFTERGLOW
	game.pickups.bonuses[afterglow] = 12.0
	player._scan(turret.position)
	assert(turret.position in player.refresh_boosts)
	turret.afterglow = 2.0
	player._scan(turret.position)
	assert(turret.position not in player.refresh_boosts)
	turret.afterglow = 0.0
	game.pickups.bonuses.erase(afterglow)
	player._scan(turret.position)
	assert(player.refresh_boosts.is_empty())
	player.begin(game, {"motion":"veteran"})
	assert(not player.escaping)


func _check() -> void:
	config = {"watch":true, "fps":30, "nights":2, "motion":"experienced", "plan":"frost",
		"layout":"clusters", "budget":5000, "seed":2500, "sky":-2, "limit":60, "light":1}
	_launch()
	await process_frame
	await process_frame
	await _capture("setup")
	assert(watch.setup.visible and watch.play.is_visible_in_tree())
	watch.play.pressed.emit()
	await _capture("start")
	assert(watch.toolbar.visible and game.lantern.running and not game.leaderboard_eligible())
	assert(root.get_visible_rect().encloses(watch.toolbar.get_global_rect()))
	var count := get_node_count_in_group("turrets")
	assert(count > 1)
	watch._pause()
	assert(paused)
	var elapsed: float = game.lantern.elapsed
	watch.upgrades_button.pressed.emit()
	await _capture("solo-upgrades")
	assert(watch.upgrades.visible and watch.upgrades.history[0][0].levels == game.upgrade_levels())
	watch.upgrades.close.pressed.emit()
	assert(paused)
	assert(elapsed == game.lantern.elapsed)
	watch._pause()
	for speed in [2, 4, 8, 16, 1]:
		watch._speed(speed)
		assert(Engine.time_scale == speed)
	watch._speed(4)
	while game.lantern.elapsed < 12 and game.lantern.running:
		await process_frame
	await _capture("running")
	watch._finish()
	await _capture("summary")
	assert(not paused and Engine.time_scale == 1)
	var results = game.get_node("ResultsScreen")
	assert(results.continue_button.text == "Next night")
	_key(KEY_U)
	assert(watch.upgrades.visible and not paused)
	_key(KEY_U)
	assert(not watch.upgrades.visible and not paused)
	assert(game.last_run.defense.size() >= count)
	results.defense_button.pressed.emit()
	await _capture("stats")
	assert(results.defense.visible and results.defense.totals.has("pulse"))
	var report = results.defense
	var selected: int = report.selected
	report.next.pressed.emit()
	assert(report.selected != selected)
	var click := InputEventMouseButton.new()
	click.position = report._marker(selected)
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	report._gui_input(click)
	assert(report.selected == selected)
	assert(report.totals.damage.hits + report.totals.sniper.hits > 0)
	assert(root.get_visible_rect().encloses(results.card.get_global_rect()))
	results.continue_button.pressed.emit()
	await _capture("second")
	assert(watch.night == 2 and game.lantern.running)
	assert(watch.upgrades.history.size() == 2)
	watch._reset()
	await process_frame
	await process_frame
	assert(watch.setup.visible and Engine.time_scale == 1)
	watch.play.pressed.emit()
	await process_frame
	await process_frame
	assert(watch.night == 1 and game.lantern.running)
	assert(watch.upgrades.history.size() == 1)
	_check_veteran()
	watch._reset()
	await process_frame
	print("PASS: spectator setup, speeds, pause, stats, progression and restart")
	quit()
