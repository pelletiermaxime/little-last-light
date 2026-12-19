extends SceneTree

var path := "user://lifetime-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
var game


func _initialize() -> void:
	_check.call_deferred()


func _load_game() -> void:
	game = load("res://main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	current_scene = game
	game.set_process(false)


func _press(key: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 3
	event.button_index = key
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _saved() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _check() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	root.get_node("GameAudio").muted = true
	root.get_node("DisplaySettings").reduce_effects = true
	root.size = Vector2i(1152, 648)
	root.content_scale_size = root.size
	_load_game()
	await process_frame
	var prep = game.get_node("PreparationUI")
	var page = prep.statistics_page
	prep.statistics_button.grab_focus()
	_press(JOY_BUTTON_A)
	for i in 6:
		await process_frame
	assert(prep.view == prep.View.STATISTICS and page.stats.runs == 0)
	assert(root.gui_get_focus_owner() == page.tabs.get_child(0))
	assert(page.forest_buttons.keys() == ["", "woods", "grove"])
	_press(JOY_BUTTON_DPAD_UP)
	assert(root.gui_get_focus_owner() == page.forest_buttons[""])
	_press(JOY_BUTTON_DPAD_RIGHT)
	_press(JOY_BUTTON_A)
	assert(page.forest == "woods" and page.stats.runs == 0)
	_press(JOY_BUTTON_DPAD_DOWN)
	_press(JOY_BUTTON_A)
	assert(page.selected == page.tabs.get_child(1) and page.forest == "woods")
	assert(page.body.get_child_count() == 1)
	_press(JOY_BUTTON_DPAD_RIGHT)
	_press(JOY_BUTTON_A)
	assert(page.selected == page.tabs.get_child(2) and page.body.get_child_count() == 1)
	_press(JOY_BUTTON_B)
	assert(prep.view == prep.View.HOME and root.gui_get_focus_owner() == prep.statistics_button)

	game.start_run()
	var lamp = game.lantern
	var tower = get_first_node_in_group("turrets")
	game.encounters._spawn_enemy()
	tower._hit(get_first_node_in_group("enemies"), 500)
	game.encounters._spawn_charger()
	get_first_node_in_group("chargers").take_damage(100)
	game.pickups.kind = game.pickups.Kind.KINDLING
	game.pickups.active = true
	game.pickups._collect()
	game.pickups._collect()
	lamp.elapsed = 61.5
	lamp.energy = 100
	tower.performance.boost_seconds = 10
	lamp.take_damage(4, "pursuer")
	lamp.heal(2.5)
	assert(game.save_progress() and game.save_progress())
	var partial: Dictionary = _saved().statistics
	assert(partial.runs == 1 and partial.playtime == 61.5 and partial.deaths == 0)
	assert(partial.damage == 1 and partial.kills == 2 and partial.sources.charger.kills == 1)
	assert(partial.pickups == 1 and partial.healed == 2.5)
	assert(partial.by_forest.woods.playtime == 61.5 and partial.by_forest.woods.energy == 100)
	assert(partial.by_forest.woods.pickups == 1 and partial.by_forest.grove.runs == 0)
	lamp.elapsed = 75
	lamp.take_damage(999, "charger", "Charge")
	game.end_run()
	assert(game.save_progress())
	game.continue_to_preparation()
	var first: Dictionary = game.statistics.data
	assert(first.runs == 1 and first.deaths == 1 and first.playtime == 75)
	assert(first.sources.charger.deaths == 1 and first.sources.charger.lost == 23.5)
	assert(first.lost == 27.5 and first.damage == 1 and first.kills == 2)
	game.start_run()
	lamp.elapsed = 20
	tower.record_hit(2.5)
	game.end_run(true)
	game.continue_to_preparation()
	assert(game.save_progress())
	game.free()
	_load_game()
	var totals: Dictionary = game.statistics.data
	assert(totals.runs == 2 and totals.deaths == 1 and totals.playtime == 95)
	assert(totals.longest == 75 and totals.most_damage == 2.5 and totals.damage == 3.5)
	assert(totals.towers.damage.hits == 2 and totals.towers.damage.seconds == 95)
	assert(totals.towers.damage.boost_seconds == 10)
	assert(totals.by_forest.woods.towers.damage == totals.towers.damage)
	assert(totals.by_forest.woods.sources == totals.sources)
	# Saves made before the filter can be attributed if there was no travel.
	var old: Dictionary = _saved().statistics
	old.erase("by_forest")
	var legacy := preload("res://game/lifetime_stats.gd").new()
	legacy.restore(old, game.forests)
	assert(legacy.data.by_forest.woods.runs == 2 and legacy.data.by_forest.woods.energy == 100)
	assert(legacy.data.by_forest.woods.sources.charger.deaths == 1)

	# The Snuffer triggers Results inside the tower's damage call.
	game.start_run()
	game.lantern.elapsed = 925
	game.lantern.energy = 9900
	game.encounters.update_final_encounter()
	var boss = get_first_node_in_group("final_bosses")
	boss._process(3.0)
	get_first_node_in_group("turrets")._hit(boss, 9999)
	await process_frame
	await process_frame
	var won: Dictionary = _saved().statistics
	assert(won.clears == 1 and won.fastest_clear == 925 and won.deaths == 1)
	assert(won.bosses == 1 and won.sources.snuffer.kills == 1 and won.kills == 3)
	assert(won.damage == 1203.5 and won.most_damage == 1200)
	game.continue_to_preparation()
	assert(game.forests.lifetime == 10000)
	assert(game.select_forest("grove"))
	game.start_run()
	game.lantern.elapsed = 10
	game.lantern.energy = 25
	get_first_node_in_group("turrets").record_hit(17.25)
	game.lantern.take_damage(0.25, "fissure")
	assert(game.save_progress() and game.save_progress())
	game.free()
	_load_game()
	prep = game.get_node("PreparationUI")
	page = prep.statistics_page
	prep.statistics_button.pressed.emit()
	assert(page.stats.runs == 4 and page.stats.playtime == 1030 and page.stats.deaths == 1)
	assert(page.stats.sources.fissure.lost == 0.25 and page.stats.sources.pursuer.lost == 4)
	assert(page.forest.is_empty() and page.energy == 10025 and page.stats.damage == 1220.75)
	assert(not page.history_note.visible)
	page.forest_buttons.woods.pressed.emit()
	assert(page.stats.runs == 3 and page.stats.damage == 1203.5 and page.stats.playtime == 1020)
	assert(page.stats.fastest_clear == 925 and page.stats.deaths == 1 and page.energy == 10000)
	assert(not page.stats.sources.has("fissure") and page.stats.pickups == 1)
	page.select(page.Tab.TOWERS)
	page.forest_buttons.grove.pressed.emit()
	assert(page.selected == page.tabs.get_child(page.Tab.TOWERS))
	assert(page.stats.runs == 1 and page.stats.damage == 17.25 and page.stats.playtime == 10)
	assert(page.stats.towers.damage.hits == 1 and page.stats.most_damage == 17.25)
	assert(page.stats.fastest_clear == 0 and page.stats.deaths == 0 and page.energy == 25)
	page.select(page.Tab.ENEMIES)
	assert(page.stats.sources.keys() == ["fissure"] and page.body.get_child_count() == 2)
	assert(page.stats.lost == 0.25 and page.stats.bosses == 0)
	page.forest_buttons[""].pressed.emit()
	assert(page.stats.runs == 4 and page.stats.towers.damage.damage == 1220.75)
	assert(game.forests.current == "grove" and game.forests.lifetime == 10025)
	assert(page._number(1203.5) == "1,203.5" and page._time(90061) == "25:01:01")
	for index in 3:
		page.select(index)
		for i in 6:
			await process_frame
		assert(root.get_visible_rect().encloses(prep.card.get_global_rect()))
		if index == 2:
			assert(page.body.get_child_count() == 5)
			assert(page.body.get_child(1).get_child(0).entry == "charger")
	root.size = Vector2i(360, 640)
	root.content_scale_size = root.size
	var touch := InputEventScreenTouch.new()
	touch.position = Vector2(6, 6)
	touch.pressed = true
	root.push_input(touch)
	touch.pressed = false
	root.push_input(touch)
	for index in 3:
		page.select(index)
		for i in 6:
			await process_frame
		assert(page.compact and page.highlights.columns == 2)
		assert(root.get_visible_rect().encloses(prep.card.get_global_rect()))
		assert(page.tabs.size.x <= prep.touch_scroll.size.x)
		assert(page.filters.size.x <= prep.touch_scroll.size.x)
		for button in page.forest_buttons.values():
			assert(button.size.x >= button.get_combined_minimum_size().x)
	var saved := _saved()
	saved.statistics.erase("by_forest")
	assert(game.PROGRESS_STORE.write_atomic(path, saved))
	game.free()
	_load_game()
	prep = game.get_node("PreparationUI")
	prep.statistics_button.pressed.emit()
	page = prep.statistics_page
	assert(page.stats.runs == 4 and page.history_note.visible)
	page.filter_by("woods")
	assert(page.stats.runs == 0 and page.energy == 0)
	page.filter_by("grove")
	assert(page.stats.runs == 0 and page.stats.sources.is_empty())
	saved.erase("statistics")
	assert(game.PROGRESS_STORE.write_atomic(path, saved))
	game.free()
	_load_game()
	assert(game.save_is_readable and game.statistics.data.runs == 0 and game.forests.lifetime == 10025)
	# Chapter rewards count as boss kills without awarding a dawn or a death.
	game.start_run()
	game.lantern.elapsed = 300
	game.encounters.update(0.1)
	var smolder = get_first_node_in_group("bosses")
	smolder._process(smolder.ARRIVAL)
	smolder.take_damage(smolder.health)
	game.lantern.elapsed = 600
	game.encounters.update(0.1)
	var furnace = get_first_node_in_group("bosses")
	furnace._process(furnace.ARRIVAL)
	furnace.take_damage(furnace.health)
	game._process(7)
	game.continue_to_preparation()
	var grove: Dictionary = game.statistics.data
	assert(grove.bosses == 2 and grove.deaths == 0 and grove.clears == 0)
	assert(grove.sources.smolder.kills == 1 and grove.sources.furnace.kills == 1)
	assert(grove.by_forest.grove.bosses == 2 and grove.by_forest.woods.bosses == 0)
	assert(grove.by_forest.grove.energy == game.last_run.energy)
	game.start_run()
	game.defense.append({"kind": "sunspire", "hits": 2, "damage": 18.75, "boost_seconds": 1.0})
	game.lantern.elapsed = 4
	game.end_run(true)
	game.continue_to_preparation()
	assert(game.statistics.data.towers.sunspire.damage == 18.75)
	var achievements: String = game.achievements.path
	game.free()
	for file in [path, achievements]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("PASS: lifetime stats, forest filters, autosaves, lethal hits, exits, legacy saves and menu navigation")
	quit()
