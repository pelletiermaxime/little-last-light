extends SceneTree

var path := "user://eclipse-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()


func _initialize() -> void:
	_check.call_deferred()


func _load():
	var game = load("res://main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	current_scene = game
	return game


func _check() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	await process_frame
	var game = _load()
	var build = game.get_node("BuildController")
	var prep = game.get_node("PreparationUI")
	game.banked_energy = 4000
	build.begin_placement("eclipse")
	assert(not build.placing and not game.buy_upgrade("gravity"))
	game.start_run()
	game.lantern.elapsed = 901
	game.encounters.update_final_encounter()
	var boss = get_first_node_in_group("final_bosses")
	boss._process(3.01)
	assert(game.unlocked_towers.is_empty())
	boss.take_damage(9999)
	assert(game.last_run.victory and game.earned_towers == ["eclipse"])
	assert(game.get_node("ResultsScreen").summary_page.get_node("Bonus").text.contains("Eclipse unlocked"))
	assert(JSON.parse_string(FileAccess.get_file_as_string(path)).unlocked_towers == ["eclipse"])
	game.continue_to_preparation()
	prep.open_view(prep.View.CODEX)
	prep.codex_page.select(5)
	assert(prep.codex_page.rows.eclipse.portrait.revealed)
	prep.open_view(prep.View.PLACEMENT)
	assert(build.eclipse_button.is_visible_in_tree())
	build.eclipse_button.pressed.emit()
	assert(build.preview.turret_type == "eclipse" and build.try_place(Vector2(260, 260)))
	prep.open_view(prep.View.UPGRADES)
	prep.workshop.select("eclipse")
	for key in prep.workshop.GROUPS.eclipse:
		var button = prep.workshop.buttons[key]
		assert(button.is_visible_in_tree())
		prep.workshop.inspect(key)
		button.pressed.emit()
		await process_frame
	assert(game.defense_investment() == 360)
	var saved = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(game._valid_save(saved))
	saved.unlocked_towers.clear()
	saved.turret_types[1] = "damage"
	assert(not game._valid_save(saved))
	game.free()
	await process_frame
	game = _load()
	var tower = get_nodes_in_group("turrets").back()
	assert(tower.turret_type == "eclipse" and tower.radius == 112 and tower.trim_tier == 1)
	assert(is_equal_approx(tower.strength, 1.15) and is_equal_approx(tower.duration, 2.75))
	assert(game.buy_upgrade("damage") and game.buy_upgrade("fire_rate"))
	assert(tower.damage == 0 and is_equal_approx(tower.fire_interval, 3.25 / 1.25))
	game.start_run()
	var layout: Dictionary = game._run_turret_layout()
	assert(layout.turrets[1].type == "eclipse" and game.PROGRESS_STORE.valid_run_layout(layout))
	game.lantern.position = tower.position + Vector2(0, 90)
	game.encounters._spawn_boss()
	boss = get_first_node_in_group("bosses")
	boss.position = tower.position + Vector2(150, 0)
	tower._process(0.01)
	assert(is_inf(tower.age), "A lone boss does not waste a cast")
	var pack := []
	for offset in [-70, 70, 110, 130]:
		game.encounters._spawn_enemy()
		var enemy = get_nodes_in_group("enemies").back()
		enemy.position = boss.position + Vector2(0, offset)
		enemy.speed = 0
		pack.append(enemy)
	var audio = root.get_node("GameAudio")
	audio.muted = false
	audio.volume = 0.5
	audio.mix.effects = 1.0
	audio.stop_combat()
	var cues: Array[StringName] = []
	audio.cue_played.connect(func(cue): cues.append(cue))
	tower._process(0.11)
	assert(cues == [&"eclipse_cast"] and tower.boosted)
	game.get_node("GameHUD").refresh()
	assert(game.get_node("GameHUD").boost_text.text.contains("reload speed"))
	assert(tower.shot_endpoint.is_equal_approx(boss.position))
	var other = game.ECLIPSE_SCENE.instantiate()
	other.position = tower.position + Vector2(-20, -85)
	game.add_child(other)
	other._process(0.01)
	assert(is_inf(other.age), "A cast in flight reserves its victims")
	var start: Vector2 = pack[0].position
	tower._process(tower.FLIGHT - 0.05)
	assert(pack[0].position == start)
	tower._process(0.15)
	assert(cues == [&"eclipse_cast", &"eclipse_pull"])
	var force := 64.0 + 134.0 * pow(sin(PI * 0.1 / tower.INTERVAL), 2.0)
	assert(is_equal_approx(pack[0].position.distance_to(boss.position), 70 - 0.1 * force * 1.15))
	assert(tower.performance.hits == 3)
	assert(pack[3].position == boss.position + Vector2(0, 130))
	assert(boss.position == tower.position + Vector2(150, 0))
	for i in 26:
		tower._process(0.1)
	assert(tower.vortices[0].captured.size() == 3 and tower.performance.hits == 3 and tower.performance.damage == 0)
	assert(is_equal_approx(pack[0].position.distance_to(boss.position), 27.0))
	assert(is_equal_approx(tower.cooldown, tower.fire_interval - 0.15 * game.proximity_multiplier()))
	tower._process(0.15)
	assert(is_equal_approx(tower.cooldown, tower.fire_interval - 0.3 * game.proximity_multiplier()))
	assert(get_node_count_in_group("vortices") == 0)
	for shadow in pack:
		shadow._process(2.85)
	other._process(0.11)
	assert(is_inf(other.age), "Released shadows have time to escape")
	for shadow in pack:
		shadow._process(1.5)
	other._process(0.11)
	assert(not is_inf(other.age))
	other.reset_attack()
	_check_giant(game, other)
	_check_cadence(game, tower)
	game.lantern.take_damage(9999)
	assert(get_node_count_in_group("vortices") == 0 and is_inf(tower.age))
	assert(game.last_run.defense[1].hits == 3)
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PASS: Eclipse unlock, Codex, placement, upgrades, saves, overlap, Giant resistance and bracing, boss immunity, audio, reload and stats")
	quit()


func _check_giant(game, tower) -> void:
	var center: Vector2 = tower.position + Vector2(0, 160)
	var giant := preload("res://ashen/giant.gd").new()
	var shadow := preload("res://enemies/enemy.gd").new()
	for enemy in [giant, shadow]:
		enemy.target = game.lantern
		enemy.position = center + Vector2(80, 0)
		game.add_child(enemy)
	tower._cast(center)
	tower._process(tower.FLIGHT + 0.1)
	var normal := shadow.position - center
	var heavy := giant.position - center
	assert(absf((80 - heavy.length()) - (80 - normal.length()) * 0.3) < 0.001)
	assert(absf(heavy.angle() - normal.angle() * 0.3) < 0.00001)
	giant.cooldown = 0
	giant._attack(0.0)
	assert(giant.windup > 0)
	var planted := giant.position
	tower._process(giant.WINDUP)
	assert(giant.position == planted)
	giant._attack(giant.WINDUP)
	tower._process(0.1)
	assert(giant.position.distance_to(center) < heavy.length())
	tower.reset_attack()


func _check_cadence(game, tower) -> void:
	game._clear_enemies()
	game.fire_rate_level = 5
	game.proximity_level = 5
	game.encounters._spawn_enemy()
	var target = get_first_node_in_group("enemies")
	target.position = tower.position + Vector2(-180, 0)
	target.speed = 0
	var first: Vector2 = tower.position + Vector2(170, 0)
	for level in range(game.upgrade_cap("singularity") + 1):
		tower.reset_attack()
		game.eclipse_levels.singularity = level
		game.configure_turret(tower)
		tower._cast(first)
		tower._process(tower.FLIGHT + tower.DURATION)
		assert(is_equal_approx(tower.cooldown, tower.fire_interval))
		tower._process(tower.fire_interval / game.proximity_multiplier() - 0.01)
		assert(tower.cooldown > 0 and tower.shot_endpoint == first)
		tower._process(0.02)
		assert(tower.shot_endpoint == target.position, "Singularity must never delay the next cast")
	assert(get_node_count_in_group("vortices") == 2)
	assert(tower.vortices[0].global_position == first)
	tower._process(0.3)
	assert(get_node_count_in_group("vortices") == 1)
