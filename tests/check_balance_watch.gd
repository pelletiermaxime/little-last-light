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
	watch._reset()
	await process_frame
	print("PASS: spectator setup, speeds, pause, stats, progression and restart")
	quit()
