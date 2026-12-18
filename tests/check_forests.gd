extends SceneTree

var game
var prep
var path := "user://forests-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()


func _initialize() -> void:
	_check.call_deferred()


func _load_game() -> void:
	game = load("res://main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	current_scene = game
	prep = game.get_node("PreparationUI")


func _capture(file: String) -> void:
	for i in 8:
		await process_frame
	if OS.has_environment("LLL_MAP_CAPTURE"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("LLL_MAP_CAPTURE").path_join(file + ".png"))


func _preview() -> void:
	root.title = "Little Last Light · Forest map preview"
	game.banked_energy = 1280
	game.assisted_progress = true
	var map = prep.forest_map
	var next := Button.new()
	map.canvas.add_child(next)
	map.MENU.option(next)
	next.position = Vector2(948, 22)
	next.size = Vector2(180, 44)
	next.text = "Reveal Grove"
	next.pressed.connect(func():
		var forest = game.forests
		if not forest.unlocked("grove"):
			forest.finish(10000 - forest.lifetime, false)
			next.text = "Reveal Wilds"
		elif not forest.unlocked("wilds"):
			forest.finish(40000 - forest.lifetime, false)
			next.text = "Earn seal"
		elif not forest.cleared.has("woods"):
			forest.finish(0, true)
			next.text = "Reset preview"
		else:
			forest.lifetime = 9280
			forest.cleared.clear()
			forest.reveal = ""
			next.text = "Reveal Grove"
		map.refresh()
	)
	prep.open_view(prep.View.MAP)


func _check() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	await process_frame
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1152,648)
	_load_game()
	game.get_node("Diagnostics").hide()
	await process_frame
	var forest = game.forests
	assert(forest.lifetime == 0 and forest.available("woods") and not forest.unlocked("grove"))
	forest.lifetime = 9280
	if "--preview" in OS.get_cmdline_user_args():
		_preview()
		if OS.has_environment("LLL_MAP_CAPTURE"):
			var next := prep.forest_map.canvas.get_child(-1) as Button
			for file in ["preview", "grove", "wilds", "moonrise"]:
				await _capture(file)
				next.pressed.emit()
			assert(forest.lifetime == 9280 and forest.cleared.is_empty())
			print("PASS: forest preview cycle")
			quit()
		return
	prep.map_button.pressed.emit()
	await _capture("map")
	assert(prep.forest_map.is_visible_in_tree() and not prep.card.visible)
	var map = prep.forest_map
	for id in ["woods", "grove", "wilds", "woods"]:
		var click := InputEventMouseButton.new()
		click.position = map.buttons[id].get_global_rect().get_center()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		root.push_input(click, true)
		click.pressed = false
		root.push_input(click, true)
		assert(map.visible and forest.current == "woods" and map.selected == id)
		assert(map.travel.disabled == (id != "woods"))
		if id == "grove":
			await _capture("inspect")
	map.travel.pressed.emit()
	assert(prep.view == prep.View.HOME)
	game.start_run()
	game.lantern.energy = 720
	assert(game.save_progress() and game.save_progress())
	var saved = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(saved.lifetime_energy == 10000 and forest.lifetime == 9280)
	game.end_run()
	game.end_run()
	assert(forest.lifetime == 10000 and game.banked_energy == 720)
	assert(forest.unlocked("grove") and not game.select_forest("grove"))
	game.continue_to_preparation()
	assert(prep.forest_map.visible)
	await _capture("reveal")
	prep.go_back()
	assert(game.buy_upgrade("damage"))
	var build = game.get_node("BuildController")
	build.begin_placement("pulse")
	assert(build.try_place(Vector2(145,145)))
	assert(game.banked_energy == 300 and forest.lifetime == 10000)
	# Exercise future layout switching independently of the public preview gate.
	game.PROGRESS_STORE.switch_layout(game, "grove")
	assert(get_node_count_in_group("turrets") == 1 and get_first_node_in_group("turrets").turret_type == "damage")
	assert(build.tower_credit() == 0 and build.turret_cost() == 60 and game.damage_level == 1)
	assert(game.defense_investment() == 360 and game.banked_energy == 300 and game.best_time == 0)
	assert(game.energy_multiplier() == 1.5)
	build.begin_placement("ember")
	assert(build.try_place(Vector2(250,145)) and game.banked_energy == 240)
	build.begin_placement("sniper")
	assert(build.try_place(Vector2(350,145)) and game.banked_energy == 155)
	build.begin_move(get_nodes_in_group("turrets")[2])
	assert(build.sell_selected_turret() and game.banked_energy == 155)
	assert(build.tower_credit() == 85 and build.turret_cost() == 0)
	assert(build.ember_button.text.contains("Credits"))
	build.begin_move(get_nodes_in_group("turrets")[1])
	assert(build.try_place(Vector2(270,145)) and build.tower_credit() == 85)
	forest.finish(30000, false)
	assert(forest.unlocked("wilds") and not forest.available("wilds"))
	assert(game.select_forest("woods"))
	assert(get_nodes_in_group("turrets")[1].turret_type == "pulse")
	assert(build.tower_credit() == 0 and build.turret_cost() == 85)
	build.begin_placement("damage")
	assert(build.try_place(Vector2(250,145)) and game.banked_energy == 70)
	# Sell the cheaper tower first. Spend 60 credits and 25 energy on its replacement.
	build.begin_move(get_nodes_in_group("turrets")[1])
	assert(build.sell_selected_turret() and build.turret_cost() == 25)
	assert(build.price_text() == "60 credits + 25 energy")
	game.banked_energy = 24
	build.begin_placement("ember")
	assert(not build.placing and build.tower_credit() == 60)
	game.banked_energy = 70
	build.begin_placement("ember")
	assert(not build.try_place(Vector2(250,145)) and build.tower_credit() == 60)
	assert(build.try_place(Vector2(145,145)) and game.banked_energy == 45)
	assert(build.tower_credit() == 0 and build.layout_refund() == 170)
	assert(build.reset_layout() and build.reset_layout() and game.banked_energy == 45)
	assert(build.tower_credit() == 170 and game.defense_investment() == 360)
	assert(not game.buy_upgrade("health"))
	game.start_run()
	game.lantern.elapsed = 935
	game.end_run(false, true)
	game.continue_to_preparation()
	assert(forest.cleared.has("woods") and prep.forest_map.visible)
	await _capture("seal")
	prep.go_back()
	await _capture("refuge")
	game.free()
	_load_game()
	assert(game.save_is_readable and game.forests.lifetime == 40000 and game.forests.cleared.has("woods"))
	build = game.get_node("BuildController")
	assert(game.banked_energy == 45 and game.best_time == 900 and build.tower_credit() == 170)
	game.PROGRESS_STORE.switch_layout(game, "grove")
	assert(game.best_time == 0 and game.version_clears.is_empty())
	assert(get_nodes_in_group("turrets")[1].turret_type == "ember" and build.tower_credit() == 85)
	game.PROGRESS_STORE.switch_layout(game, "wilds")
	assert(get_node_count_in_group("turrets") == 1 and build.tower_credit() == 0)
	assert(build.reset_layout() and game.banked_energy == 45 and build.turret_cost() == 60)
	game.PROGRESS_STORE.switch_layout(game, "grove")
	assert(build.reset_layout() and build.tower_credit() == 145)
	build.begin_placement("sniper")
	assert(build.try_place(Vector2(110,110)) and build.tower_credit() == 85)
	assert(game.banked_energy == 45 and game.defense_investment() == 420)
	assert(game.select_forest("woods") and game.best_time == 900 and build.tower_credit() == 170)
	assert(game.forests.lifetime == 40000)
	root.size = Vector2i(640,480)
	prep.open_view(prep.View.MAP)
	await _capture("small")
	assert(root.get_visible_rect().encloses(prep.forest_map.travel.get_global_rect()))
	var old = JSON.parse_string(FileAccess.get_file_as_string(path))
	for invalid in [-1, 1.5, "60", INF]:
		var bad = old.duplicate(true)
		bad.tower_credit = invalid
		assert(not game._valid_save(bad))
		bad = old.duplicate(true)
		bad.other_forests.grove.tower_credit = invalid
		assert(not game._valid_save(bad))
	# Profiles without credits retain their layouts and bank without a windfall.
	old.erase("tower_credit")
	old.other_forests.grove.erase("tower_credit")
	assert(game.PROGRESS_STORE.write_atomic(path, old))
	game.free()
	_load_game()
	assert(game.save_is_readable and game.banked_energy == 45 and game.forests.tower_credit == 0)
	game.PROGRESS_STORE.switch_layout(game, "grove")
	assert(game.forests.tower_credit == 0 and get_nodes_in_group("turrets")[1].purchase_cost == 60)
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PASS: lifetime earnings, gates, previews, separate layouts and records, refunds, dawn seal and save/reopen")
	quit()
