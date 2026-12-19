extends SceneTree

var path := "user://workshop-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
var game


func _initialize() -> void:
	_check.call_deferred()


func _load_game() -> void:
	game = load("res://main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	current_scene = game
	game.get_node("Diagnostics").hide()
	game.get_node("AchievementToasts").hide()


func _check() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	await process_frame
	_load_game()
	var prep = game.get_node("PreparationUI")
	var build = game.get_node("BuildController")
	var workshop = prep.workshop
	prep.open_view(prep.View.PLACEMENT)
	assert(build.build_button.text.begins_with("Firstlight") and build.pulse_button.text.begins_with("Frostbell"))
	assert(workshop._title("damage") == "Firstlight" and workshop._title("pulse") == "Frostbell")
	prep.go_back()
	game.banked_energy = 6200
	build.begin_placement("sniper")
	assert(build.try_place(Vector2(280, 200)))
	build.begin_placement("ember")
	assert(build.try_place(Vector2(440, 200)))
	if "--preview" in OS.get_cmdline_user_args():
		root.title = "Little Last Light · Upgrade workshop · Offline preview"
		game.unlocked_towers.append("tidecaller")
		for kind in ["undertow", "slow_rate", "slow_strength", "slow_duration", "health", "energy"]:
			game.buy_upgrade(kind)
		prep.open_view(prep.View.UPGRADES)
		workshop.tabs.tidecaller.grab_focus()
		workshop.inspect("high_tide")
		return
	prep.open_view(prep.View.UPGRADES)
	for key in ["damage", "sniper", "ember"]:
		workshop.tabs[key].grab_focus()
		for kind in workshop.GROUPS[key]:
			var button: Button = workshop.buttons[kind]
			assert(button.is_visible_in_tree() and not button.disabled)
			var before: float = game.banked_energy
			var price: float = game.upgrade_cost(kind)
			button.grab_focus()
			assert(workshop.preview.kind == kind and workshop.preview.rank == 0)
			button.pressed.emit()
			assert(game.banked_energy == before - price and workshop.preview.rank == 1)
			assert(workshop.sparks[key].tier == 1)
	assert(game.defense_investment() == 6200 - game.banked_energy)
	assert(workshop.preview.current_trim == 1 and workshop.preview.next_trim == 1)
	workshop.buttons.hot_core.pressed.emit()
	assert(workshop.preview.current_trim == 1 and workshop.preview.next_trim == 2)
	workshop.buttons.hot_core.pressed.emit()
	assert(workshop.sparks.ember.tier == 2 and workshop.preview.current_trim == 2)
	await process_frame
	assert(workshop.preview.sparks.tier == 2)
	prep.open_view(prep.View.CODEX)
	prep.codex_page.select(5)
	assert(prep.codex_page.rows.ember.sparks.tier == 2)
	assert(not prep.codex_page.rows.eclipse.sparks.visible)
	assert(not workshop.sparks.ember.is_processing())
	game.free()
	await process_frame
	_load_game()
	assert(game.save_is_readable and game.specialist_levels.values().count(1) == 7 and game.specialist_levels.hot_core == 3)
	var turrets := get_nodes_in_group("turrets")
	var damage = turrets[0]
	var sniper = turrets[1]
	var ember = turrets[2]
	for tower in turrets:
		assert(tower.trim_tier == (2 if tower == ember else 1) and tower.visual.trim.visible)
	assert(damage.attack_range == 232 and is_equal_approx(damage.fire_interval, 1.5 / 1.05))
	assert(sniper.attack_range == 380 and is_equal_approx(sniper.fire_interval, 3.75 / 1.05))
	assert(ember.splash_radius == 72 and is_equal_approx(ember.flight_time, 0.41))
	game.start_run()
	game.lantern.position = Vector2.ZERO
	game.encounters._spawn_enemy()
	var target = get_first_node_in_group("enemies")
	for pair in [[damage, 110, 1.1], [damage, 111, 1.0], [damage, 231, 1.0],
			[sniper, 239, 3.0], [sniper, 240, 3.15], [sniper, 379, 3.15]]:
		target.health = 100
		target.position = pair[0].position + Vector2(pair[1], 0)
		pair[0].reset_attack()
		pair[0]._process(0.01)
		assert(is_equal_approx(target.health, 100.0 - pair[2]))
	target.health = 100
	target.position = ember.position + Vector2.RIGHT * 80
	ember._process(0.01)
	assert(is_equal_approx(ember.pending_time, 0.41))
	game.encounters._spawn_enemy()
	var edge = get_nodes_in_group("enemies").back()
	edge.health = 100
	edge.position = target.position + Vector2.RIGHT * 37
	target.position += Vector2.LEFT * 36
	ember._process(0.42)
	assert(is_equal_approx(target.health, 98.7) and edge.health == 99.0)
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PASS: specialist purchases, preview, reload, range, cadence, precision boundaries, flight and splash")
	quit()
