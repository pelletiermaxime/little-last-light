extends SceneTree

const NIGHT := preload("res://game/forest_night.gd")
var path := "user://codex-check-%d.json" % OS.get_process_id()


func _initialize() -> void:
	check.call_deferred()


func new_game():
	var game = load("res://main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	current_scene = game
	return game


func check() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	var game = new_game()
	var fresh = game.get_node("PreparationUI")
	fresh.open_view(fresh.View.CODEX)
	fresh.codex_page.select(5)
	for key in ["damage", "pulse", "sniper", "ember"]:
		var row = fresh.codex_page.rows[key]
		assert(row.info.is_visible_in_tree() and row.portrait.revealed)
	assert(fresh.codex_page.sections.back().progress.text == "4 / 8 unlocked")
	for i in 6:
		await process_frame
	var tower_size: Vector2 = fresh.codex_page.pages.size
	var back_position: Vector2 = fresh.back_button.global_position
	for key in ["tidecaller", "stormglass", "eclipse", "cindercoil"]:
		var row = fresh.codex_page.rows[key]
		assert(row.unknown.text == "Locked" and row.unknown.is_visible_in_tree())
		assert(row.portrait.tinted_lock and not row.portrait.revealed and not row.info.visible)
	fresh.go_back()
	game.encounters._spawn_enemy()
	game.encounters._spawn_boss()
	assert(game.encounters.seen.is_empty())
	game.start_run()
	game.encounters._spawn_enemy()
	game.encounters._spawn_enemy()
	game.encounters._spawn_charger()
	game.encounters._spawn_boss()
	assert(game.encounters.seen.size() == 3)
	game.lantern.take_damage(999)
	game.free()
	game = new_game()
	await process_frame
	var prep = game.get_node("PreparationUI")
	var codex = prep.codex_page
	prep.codex_button.pressed.emit()
	codex.select(1)
	assert(codex.rows.pursuer.info.is_visible_in_tree() and codex.rows.charger.info.is_visible_in_tree())
	codex.select(2)
	assert(codex.rows.drencher.info.is_visible_in_tree() and codex.rows.drencher.portrait.revealed)
	assert(codex.rows.rainkeeper.unknown.is_visible_in_tree() and not codex.rows.rainkeeper.portrait.revealed)
	assert(not codex.rows.snuffer.info.is_visible_in_tree())
	codex.select(5)
	assert(codex.rows.tidecaller.unknown.is_visible_in_tree() and not codex.rows.tidecaller.portrait.revealed)
	assert(codex.rows.tidecaller.unknown.text == "Defeat the Drencher")
	assert(codex.rows.stormglass.unknown.text == "Locked" and codex.rows.eclipse.unknown.text == "Locked")
	prep.go_back()
	game.start_run()
	game.encounters._spawn_boss()
	get_first_node_in_group("bosses").take_damage(9999)
	game.lantern.elapsed = 600
	game.encounters.update_rainkeeper_encounter()
	assert(game.encounters.seen.has("rainkeeper") and not game.encounters.seen.has("snuffer"))
	codex.refresh(game, false)
	assert(codex.rows.stormglass.unknown.text == "Defeat the Rainkeeper" and codex.rows.eclipse.unknown.text == "Locked")
	game.lantern.elapsed = game.night_duration()
	game.encounters.update_final_encounter()
	game.end_run(true)
	game.continue_to_preparation()
	prep.codex_button.pressed.emit()
	assert(game.encounters.seen.size() == 5)
	codex.select(2)
	assert(codex.rows.snuffer.info.is_visible_in_tree() and codex.rows.rainkeeper.portrait.revealed)
	codex.select(3)
	var star := NIGHT.event_key(NIGHT.Event.STAR)
	assert(codex.rows[star].unknown.is_visible_in_tree())
	prep.go_back()
	prep.forecast.choose(1)
	var played := NIGHT.forecast_key(prep.forecast.selected)
	var unplayed := NIGHT.forecast_key(prep.forecast.offers[0])
	assert(not game.encounters.seen.has(played))
	game.start_tonight()
	assert(game.encounters.seen.has(played) and not game.encounters.seen.has(unplayed))
	for i in 2:
		game.night.start_event(NIGHT.Event.STAR)
		game.night._advance_event(10)
	assert(game.pickups.discovered.is_empty(), "Missing the star should not reveal Overcharge")
	game.end_run(true)
	game.free()
	game = new_game()
	await process_frame
	prep = game.get_node("PreparationUI")
	codex = prep.codex_page
	prep.codex_button.pressed.emit()
	codex.select(3)
	assert(codex.rows[star].info.is_visible_in_tree() and codex.rows[star].portrait.revealed)
	assert(game.encounters.seen.size() == 7)
	codex.select(4)
	assert(codex.rows[played].info.is_visible_in_tree() and codex.rows[unplayed].unknown.is_visible_in_tree())
	prep.go_back()
	for sky in NIGHT.Skies.values():
		game.start_run(sky)
		for kind in NIGHT.Event.values():
			game.night.start_event(kind)
		game.end_run(true)
		game.continue_to_preparation()
	assert(game.encounters.seen.size() == 10 + NIGHT.Skies.size())
	prep.codex_button.pressed.emit()
	assert(codex.sections.back().progress.text == "5 / 8 unlocked")
	assert(codex.rows.stormglass.unknown.text == "Defeat the Rainkeeper")
	assert(codex.rows.eclipse.unknown.text == "Defeat the Snuffer")
	for tab in [2, 4, 5]:
		codex.select(tab)
		for i in 6:
			await process_frame
		assert(codex.pages.size == tower_size and prep.back_button.global_position.is_equal_approx(back_position))
	for key in codex.rows:
		assert(codex.rows[key].portrait.revealed == (key not in ["stormglass", "eclipse", "cindercoil", "cinder", "burrower", "giant", "smolder"]))
	game.unlocked_towers.assign(game.BOSS_TOWERS)
	codex.refresh(game, false)
	for i in 6:
		await process_frame
	var text_x: float = codex.rows.damage.info.get_child(1).global_position.x
	for key in codex.TOWERS:
		var row = codex.rows[key]
		var copy = row.info.get_child(1)
		assert(row.line.global_position.x == codex.rows.damage.line.global_position.x)
		assert(copy.global_position.x == text_x and copy.get_child(0).get_line_count() == 1)
		assert(copy.get_child(1).get_line_count() == 1)
	assert(codex.pages.size == tower_size and prep.back_button.global_position.is_equal_approx(back_position))
	# Simulate the first tower of the next page without altering the roster.
	if codex.tower_rows.size() == codex.TOWERS_PER_PAGE:
		var extra := HBoxContainer.new()
		codex.tower_rows[0].get_parent().add_child(extra)
		codex.tower_rows.append(extra)
		codex._add_tower_navigation(codex.sections.back().progress)
		assert(not extra.visible)
		codex._turn_page(1)
		for i in 6:
			await process_frame
		assert(extra.visible and not codex.tower_rows[0].visible)
		assert(codex.pages.size == tower_size and prep.back_button.global_position.is_equal_approx(back_position))
		codex._turn_page(1)
		assert(not extra.visible and codex.tower_rows[0].visible)
	codex.refresh(game, true)
	assert(codex.rows.eclipse.info.vertical and codex.rows.eclipse.line.custom_minimum_size.x == 0)
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PASS: Codex sightings, reload, boss hints, tower progress, stable layout, events and forecasts")
	quit()
