extends "res://tests/check_balance_watch.gd"


func _until(condition: Callable) -> void:
	var until := Time.get_ticks_msec() + 15000
	while not condition.call():
		if Time.get_ticks_msec() >= until:
			printerr("Comparison stalled: ", watch.compare.heading.text)
			quit(1)
			return
		OS.delay_msec(10)
		await process_frame


func _check() -> void:
	# Start the forecast rotation on Full Moon even when more skies are added.
	var first_seed := 2500 - 2500 % NIGHT.Skies.size()
	config = {"watch":true, "compare":true, "fps":30, "nights":2, "motion":"experienced",
		"plan":"damage", "layout":"clusters", "budget":1200, "seed":first_seed,
		"sky":-2, "limit":48, "light":1}
	var full := "--full-night" in OS.get_cmdline_user_args()
	if full:
		config.merge({"budget":35000, "limit":1080, "nights":1}, true)
	else:
		config.compare_spending = true
	_launch()
	await process_frame
	await process_frame
	var grid = watch.compare
	grid.configure({"motion":"veteran","plan":"mixed","layout":"rings","budget":0})
	for i in 4:
		assert(grid.choices[i][0].text == ["Experienced","Strafe","Adaptive Strafe","Veteran"][i])
	grid.configure(config)
	grid._preset(3)
	for i in 4:
		assert(grid.PLANS[grid.choices[i][1].selected] == "hybrid2")
		assert(grid.choices[i][3].selected == i and not grid.choices[i][3].disabled)
	grid.configure(config)
	await _capture("four-setup")
	assert(grid.visible and grid.setup.visible)
	grid.play.pressed.emit()
	assert(grid.speed == 16)
	if full:
		await _until(func(): return grid.lanes.all(func(v): return not v.frame.is_empty()))
		var start := Time.get_ticks_msec()
		var captured := false
		while not grid.complete:
			OS.delay_msec(5)
			await process_frame
			if not captured and grid.lanes[3].frame.seconds >= 608:
				captured = true
				await _capture("four-boss")
		var duration := (Time.get_ticks_msec() - start) / 1000.0
		print("Four bots wall time ", duration, "s   ", grid.lanes.map(func(v): return [v.frame.seconds, v.frame.outcome, v.frame.total]))
		await _capture("four-complete")
		grid._close()
		quit()
		return
	await _until(func(): return grid.lanes.all(func(v): return v.frame.get("seconds",0) > 16))
	grid.upgrades_button.pressed.emit()
	await _capture("four-upgrades")
	var panel = grid.upgrades
	assert(grid.paused and panel.visible and panel.history[0].size() == 4)
	for build in panel.history[0]:
		assert(build.spent + build.balance == config.budget)
	assert(panel.history[0][3].towers.has("pulse"))
	panel.close.pressed.emit()
	assert(not grid.paused)
	grid._pause()
	await _capture("four")
	for lane in grid.lanes:
		assert(lane.frame.sky == "Full Moon" and lane.frame.night == 1)
		assert(lane.frame.towers.size() > 1)
	print("Simulated seconds on all lanes ", grid.lanes.map(func(v): return v.frame.seconds))
	grid._pause()
	await _until(func(): return grid.complete)
	var ended := Time.get_ticks_msec()
	await _until(func(): return grid.night == 2)
	assert(Time.get_ticks_msec() - ended < 1400)
	await _until(func(): return grid.lanes.all(func(v): return v.frame.get("seconds",0) > 3))
	grid._advance()
	await _until(func(): return grid.complete)
	for lane in grid.lanes:
		assert(lane.frame.sky == "Thunderstorm" and lane.frame.night == 2)
		assert(lane.frame.total > lane.frame.energy)
		assert(lane.frame.outcome == "limit")
	await _capture("four-end")
	_key(KEY_U)
	assert(panel.index == 1)
	assert(panel.visible and grid.paused)
	await _capture("four-upgrades-second")
	panel.previous.pressed.emit()
	assert(panel.index == 0)
	_key(KEY_RIGHT)
	assert(panel.index == 1)
	_key(KEY_ESCAPE)
	assert(not panel.visible and not grid.paused)
	grid._inspect(2)
	await _capture("four-stats")
	assert(grid.report.visible and grid.table.entries.size() > 1)
	grid._close()
	await process_frame
	assert(grid.setup.is_visible_in_tree())
	grid.back.pressed.emit()
	assert(watch.setup.visible)
	print("PASS: four isolated live campaigns, 16x, shared clock, auto advance and recaps")
	quit()
