extends SceneTree

var path := "user://specialists-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
var game
var prep


func _initialize() -> void:
	_check.call_deferred()


func _load_game() -> void:
	game = load("res://main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	current_scene = game
	game.get_node("Diagnostics").hide()
	game.get_node("AchievementToasts").hide()
	prep = game.get_node("PreparationUI")


func _target(pulse: Node2D) -> Node2D:
	game.start_run()
	game.encounters._spawn_enemy()
	var enemy = get_nodes_in_group("enemies").back()
	enemy.health = 50
	enemy.position = pulse.position + Vector2(40, 0)
	return enemy


func _check() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	await process_frame
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1152, 648)
	_load_game()
	await process_frame
	game.banked_energy = 5000
	var build = game.get_node("BuildController")
	build.begin_placement("pulse")
	assert(build.try_place(Vector2(250, 250)))
	build.begin_placement("ember")
	assert(build.try_place(Vector2(400, 250)))
	prep.open_view(prep.View.UPGRADES)
	prep.workshop.select("pulse")
	assert(game.buy_upgrade("slow_rate") and game.buy_upgrade("slow_strength"))
	assert(prep.effects.freeze.disabled and not game.select_pulse("brittle"))
	assert(game.buy_upgrade("slow_duration") and prep.effects.freeze.button_pressed)
	prep.splash_button.pressed.emit()
	assert(game.splash_level == 1 and game.banked_energy == 4575)
	assert(game.buy_upgrade("energy"))
	if "--preview" in OS.get_cmdline_user_args():
		game.assisted_progress = true
		root.title = "Little Last Light · Upgrade preview"
		return
	for i in 8:
		await process_frame
	if OS.has_environment("LLL_UPGRADE_CAPTURE"):
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("LLL_UPGRADE_CAPTURE").path_join("upgrades.png"))
	var pulse = get_nodes_in_group("turrets")[1]
	var enemy = _target(pulse)
	assert(not game.select_pulse("brittle"))
	for i in 5:
		pulse.cooldown = 0
		pulse._process(0.01)
		assert(enemy.freeze_left == (1.0 if i == 4 else 0.0))
		assert(enemy.rime.locked == (i == 4))
	var position: Vector2 = enemy.position
	enemy._process(1.0)
	assert(enemy.position == position and enemy.freeze_left == 0)
	assert(enemy.rime.visible and not enemy.rime.locked)
	enemy._process(0.1)
	assert(enemy.position != position)
	game.encounters._spawn_boss()
	var boss = get_nodes_in_group("bosses")[0]
	boss.apply_pulse(pulse, true)
	assert(boss.freeze_left == 0)
	assert(boss.rime.visible and not boss.rime.locked)
	game.end_run(true)
	game.continue_to_preparation()
	prep.open_view(prep.View.UPGRADES)
	var balance: float = game.banked_energy
	prep.effects.brittle.pressed.emit()
	assert(game.banked_energy == balance and not prep.effects.freeze.button_pressed)
	game.free()
	await process_frame
	_load_game()
	pulse = get_nodes_in_group("turrets")[1]
	var ember = get_nodes_in_group("turrets")[2]
	assert(pulse.effect == "brittle" and ember.splash_radius == 72)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	saved.pulse_effect = "unknown"
	assert(not game._valid_save(saved))
	saved.erase("pulse_effect")
	saved.upgrades.erase("splash")
	assert(game._valid_save(saved))
	enemy = _target(pulse)
	pulse._process(0.01)
	ember.shot_endpoint = enemy.position + Vector2(70, 0)
	ember.launched_damage = 10
	ember._release_attack()
	assert(enemy.health == 36.5)
	enemy._consume_slow(2)
	ember._release_attack()
	assert(enemy.health == 26.5)
	game.end_run(true)
	game.continue_to_preparation()
	assert(game.select_pulse("frostbite"))
	enemy = _target(pulse)
	enemy.apply_pulse(pulse, false)
	enemy._consume_slow(0.25)
	enemy.apply_pulse(pulse, false)
	enemy._consume_slow(0.25)
	assert(enemy.health == 49.5)
	enemy._consume_slow(2)
	assert(enemy.health == 48.5 and pulse.performance.damage == 1.5)
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PASS: specialist unlock, switching, persistence, freeze, brittle, splash and frostbite credit")
	quit()
