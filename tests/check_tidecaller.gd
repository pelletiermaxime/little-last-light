extends SceneTree

var path := "user://tidecaller-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
var game
var build
var prep


func _initialize() -> void:
	_check.call_deferred()


func _load() -> void:
	game = load("res://main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	current_scene = game
	build = game.get_node("BuildController")
	prep = game.get_node("PreparationUI")


func _check() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	await process_frame
	_load()
	game.banked_energy = 2500
	game.start_run()
	game.encounters._spawn_boss()
	game.lantern.take_damage(999)
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	old.erase("unlocked_towers")
	game.achievements.unlock("defeat_drencher")
	game.free()
	await process_frame
	assert(preload("res://game/progress_store.gd").write_atomic(path, old))
	_load()
	await process_frame
	assert(game.save_is_readable and game.banked_energy == 2500)
	assert(game.unlocked_towers.is_empty() and "defeat_drencher" in game.achievements.data.unlocked)
	prep.open_view(prep.View.PLACEMENT)
	build.begin_placement("tidecaller")
	assert(not build.placing and not build.tide_button.visible and not game.buy_upgrade("undertow"))
	game.start_run()
	game.encounters._spawn_boss()
	get_first_node_in_group("bosses").take_damage(9999)
	assert(game.unlocked_towers == ["tidecaller"] and game.get_node_or_null("TidecallerUnlock"))
	assert(JSON.parse_string(FileAccess.get_file_as_string(path)).unlocked_towers == ["tidecaller"])
	game.lantern.take_damage(999)
	game.free()
	await process_frame
	_load()
	await process_frame
	assert(game.banked_energy == 2800)
	prep.open_view(prep.View.CODEX)
	prep.codex_page.select(5)
	assert(prep.codex_page.rows.tidecaller.info.is_visible_in_tree())
	prep.open_view(prep.View.PLACEMENT)
	assert(build.tide_button.is_visible_in_tree())
	build.tide_button.pressed.emit()
	assert(build.placing and build.preview.turret_type == "tidecaller")
	assert(not build.try_place(get_first_node_in_group("turrets").position))
	assert(build.try_place(Vector2(210, 215)))
	assert(game.banked_energy == 2740)
	prep.open_view(prep.View.UPGRADES)
	prep.workshop.select("tidecaller")
	assert(prep.workshop.ITEMS.undertow[0] == "Ebb and Flow")
	assert(prep.workshop._stat("undertow") == "0%" and prep.workshop._stat("undertow", 1) == "20%")
	for button in prep.tide_buttons.values():
		assert(button.is_visible_in_tree())
		button.pressed.emit()
	assert(game.banked_energy == 2500 and game.defense_investment() == 300)
	# Exercise the future forest layout switch without opening its travel gate.
	game.PROGRESS_STORE.switch_layout(game, "grove")
	assert(game.unlocked_towers == ["tidecaller"] and game.tide_levels.undertow == 1)
	assert(get_node_count_in_group("turrets") == 1)
	build.begin_placement("tidecaller")
	assert(build.try_place(Vector2(310, 215)) and game.banked_energy == 2440)
	var bought = get_nodes_in_group("turrets")[1]
	assert(bought.turret_type == "tidecaller" and bought.return_ratio == 0.2 and bought.wave_width == 96)
	assert(game.select_forest("woods"))
	assert(get_nodes_in_group("turrets")[1].position.is_equal_approx(Vector2(210,215)))
	var home = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(game._valid_save(home) and home.other_forests.grove.turret_types == ["damage", "tidecaller"])
	game.free()
	await process_frame
	_load()
	await process_frame
	var tide = get_nodes_in_group("turrets")[1]
	assert(tide.turret_type == "tidecaller" and tide.return_ratio == 0.2 and tide.wave_width == 96)
	assert(is_equal_approx(tide.pool_duration, 2.4))
	var saved = JSON.parse_string(FileAccess.get_file_as_string(path))
	saved.unlocked_towers = []
	assert(not game._valid_save(saved))
	game.start_run()
	game.lantern.position = tide.position + Vector2(90, 0)
	game.encounters._spawn_enemy()
	var shadow = get_first_node_in_group("enemies")
	shadow.position = tide.position + Vector2(80, 0)
	shadow.health = 100
	game.encounters._spawn_boss()
	var boss = get_first_node_in_group("bosses")
	boss.position = tide.position + Vector2(175, 0)
	var before: Vector2 = boss.position
	var start: Vector2 = shadow.position
	var audio = root.get_node("GameAudio")
	audio.muted = false
	audio.volume = 0.5
	audio.mix[&"effects"] = 1.0
	var heard: Array[StringName] = []
	audio.cue_played.connect(func(cue): heard.append(cue))
	for i in 14:
		tide._process(1.0/30)
	assert(tide.boosted and is_equal_approx(shadow.health, 98.5))
	assert(shadow.position.is_equal_approx(start + Vector2(38, 0)))
	assert(tide.return_front > 0)
	assert(boss.position == before and boss.health < boss.max_health)
	var hits: int = tide.performance.hits
	for i in 6:
		tide._process(1.0/30)
	assert(shadow.health < 98.5 and tide.performance.hits > hits)
	assert(heard.count(&"tide") == 1 and not heard.has(&"hit"))
	_check_return(tide, shadow, boss)
	boss.take_damage(9999)
	assert(game.unlocked_towers.size() == 1 and not game.has_node("TidecallerUnlock"))
	_check_overlaps(tide, shadow)
	game.lantern.take_damage(999)
	assert(tide.pools.is_empty() and tide.pushes.is_empty() and tide.front == 0 and tide.return_front == 0)
	assert(game.last_run.defense[1].kind == "tidecaller" and game.last_run.defense[1].damage > 0)
	game.continue_to_preparation()
	prep.open_view(prep.View.PLACEMENT)
	build.begin_move(tide)
	assert(build.sell_selected_turret())
	assert(game.banked_energy == 2740 and build.tower_credit() == 60 and game.unlocked_towers == ["tidecaller"])
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PASS: Tidecaller unlock, saved Ebb and Flow ranks, return timing, overlapping shots, pools, bosses and refund")
	quit()


func _check_return(tide, shadow, boss) -> void:
	var origin: Vector2 = tide.position
	var boss_start: Vector2 = boss.position
	for rank in range(6):
		game.tide_levels.undertow = rank
		game.configure_turret(tide)
		for fps in [1, 30, 60]:
			tide.reset_attack()
			tide.tick = 10.0 # Isolate the crest from pool damage.
			game.lantern.position = origin
			shadow.position = origin + Vector2(80, 0)
			shadow.health = 100.0
			var hp: float = boss.health
			var before: float = tide.performance.damage
			for frame in fps:
				tide._process(1.0 / fps)
				game.lantern.position = origin + Vector2(0, 200)
			var expected := 1.5 * (1.0 + rank * 0.2)
			assert(is_equal_approx(hp - boss.health, expected) and boss.position == boss_start)
			assert(is_equal_approx(100.0 - shadow.health, expected))
			assert(is_equal_approx(tide.performance.damage - before, expected * 2))
			assert(shadow.position.is_equal_approx(origin + Vector2(118, 0)))
			assert(tide.pools.size() == 6 and tide.return_front == 0)
	# A fast second shot must not redirect or cancel the first wave on its way home.
	tide.reset_attack()
	tide.tick = 10.0
	tide.fire_interval = 0.5
	shadow.position = origin + Vector2(80, 0)
	tide._process(0.01)
	tide._process(0.49)
	shadow.position = origin + Vector2(0, 80)
	var hp: float = boss.health
	tide._process(0.15)
	assert(tide.direction == Vector2.DOWN and tide.return_direction == Vector2.RIGHT)
	assert(tide.front > 0 and tide.return_front > 0 and is_equal_approx(hp - boss.health, 1.0))
	tide.reset_attack()
	assert(tide.return_front == 0 and tide.return_hit.is_empty())
	game.tide_levels.undertow = 1
	game.configure_turret(tide)


func _check_overlaps(tide, shadow) -> void:
	var sources := [tide]
	for offset in [Vector2(80, 80), Vector2(80, -80)]:
		var other = game.turret_scene("tidecaller").instantiate()
		game.add_child(other)
		other.position = tide.position + offset
		sources.append(other)
	tide.reset_attack()
	shadow.health = 100
	for i in sources.size():
		var source = sources[i]
		var point: Vector2 = shadow.position - source.position
		# Two puddles per source must only contribute once.
		for dx in [-10, 10]:
			source.pools.append({"point": point + Vector2(dx, 0), "life": 2.0, "damage": 12.0, "angle": 0.0})
		var before: float = shadow.health
		for j in range(i + 1):
			sources[j].tick = 0.0
			sources[j]._soak(0.01)
		assert(is_equal_approx(before - shadow.health, [12.0, 18.0, 21.0][i]))
	# Coverage is checked on each tick, even when the other towers aren't firing.
	sources[1].position += Vector2(100, 0)
	sources[2].reset_attack()
	var hp: float = shadow.health
	tide._soak(0.5)
	assert(is_equal_approx(hp - shadow.health, 12.0))
	sources[1].free()
	sources[2].free()
