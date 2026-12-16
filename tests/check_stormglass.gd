extends SceneTree

var path := "user://stormglass-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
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


func _defeat_keeper() -> void:
	game.encounters._spawn_rainkeeper()
	var keeper = get_first_node_in_group("rainkeepers")
	keeper._process(3.01)
	keeper.take_damage(9999)


func _check() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	await process_frame
	_load()
	game.banked_energy = 2500
	prep.open_view(prep.View.PLACEMENT)
	build.begin_placement("stormglass")
	assert(not build.placing and not build.storm_button.visible and not game.buy_upgrade("conduction"))
	game.start_run()
	_defeat_keeper()
	assert(game.unlocked_towers == ["stormglass"] and game.has_node("StormglassUnlock"))
	assert(JSON.parse_string(FileAccess.get_file_as_string(path)).unlocked_towers == ["stormglass"])
	game.lantern.take_damage(999)
	game.free()
	await process_frame
	_load()
	await process_frame
	prep.open_view(prep.View.CODEX)
	prep.codex_page.select(5)
	assert(prep.codex_page.rows.stormglass.info.is_visible_in_tree())
	prep.open_view(prep.View.PLACEMENT)
	assert(build.storm_button.is_visible_in_tree())
	build.storm_button.pressed.emit()
	assert(build.preview.turret_type == "stormglass" and build.try_place(Vector2(210, 215)))
	prep.open_view(prep.View.UPGRADES)
	prep.workshop.select("stormglass")
	for key in prep.workshop.GROUPS.stormglass:
		var button = prep.workshop.buttons[key]
		assert(button.is_visible_in_tree())
		button.pressed.emit()
	assert(game.banked_energy == 2140 and game.defense_investment() == 360)
	game.free()
	await process_frame
	_load()
	await process_frame
	var tower = get_nodes_in_group("turrets")[1]
	assert(tower.turret_type == "stormglass" and tower.jumps == 3)
	assert(tower.radius == 78 and tower.duration == 3.0)
	var saved = JSON.parse_string(FileAccess.get_file_as_string(path))
	saved.unlocked_towers = []
	assert(not game._valid_save(saved))
	game.start_run()
	var layout: Dictionary = game._run_turret_layout()
	assert(layout.turrets[1].type == "stormglass" and game.PROGRESS_STORE.valid_run_layout(layout))
	game.lantern.position = tower.position + Vector2(90, 0)
	for offset in [80, 100, 120, 140, 156, 160]:
		game.encounters._spawn_enemy()
		var shadow = get_nodes_in_group("enemies").back()
		shadow.position = tower.position + Vector2(offset, 0)
		shadow.speed = 0
		shadow.max_health = 100
		shadow.health = 100
	var pack := get_nodes_in_group("enemies")
	var audio = root.get_node("GameAudio")
	audio.muted = false
	audio.volume = 0.5
	audio.mix.effects = 1.0
	audio.stop_combat()
	var cues: Array[StringName] = []
	audio.cue_played.connect(func(cue): cues.append(cue))
	tower._process(0.01)
	assert(cues == [&"storm_cast"] and tower.performance.hits == 0)
	assert(tower.boosted and tower.strikes_left == 2 and tower.storms.size() == 1)
	assert(tower.storms[0].global_position == pack[0].global_position)
	# Even a second tower reserves the area while the crystal is in flight.
	var other = game.STORMGLASS_SCENE.instantiate()
	other.position = tower.position + Vector2(0, 85)
	game.configure_turret(other)
	game.add_child(other)
	other._process(0.01)
	assert(other.strikes_left == 3 and other.storms.is_empty())
	# Downpour increases the radius, but must not block two packs 120 px apart.
	pack[5].position = pack[0].position + Vector2(120, 0)
	other._process(0.11)
	assert(other.strikes_left == 2 and other.storms[0].global_position == pack[5].global_position)
	other.reset_attack()
	pack[5].position = pack[0].position + Vector2(80, 0)
	other.free()
	tower._process(0.47)
	assert(cues.size() == 1)
	tower._process(0.02)
	assert(cues.back() == &"stormglass" and tower.performance.hits == 0)
	tower._process(0.16)
	assert(cues.back() == &"storm_arc" and tower.performance.hits == 4)
	for i in 4:
		assert(is_equal_approx(pack[i].health, 99.4))
	assert(pack[4].health == 100 and pack[5].health == 100)
	tower._process(0.09)
	assert(cues.back() == &"storm_jump" and &"hit" not in cues)
	# The zone stays put and finds new targets each time. One more jump fits,
	# but the sixth shadow is outside the upgraded radius.
	pack[0].position += Vector2(500, 0)
	tower._process(0.41)
	assert(is_equal_approx(pack[4].health, 99.4) and pack[5].health == 100)
	assert(tower.strikes_left == 2 and tower.storms.size() == 1)
	tower._process(2.0)
	assert(tower.performance.hits == 24 and tower.strikes_left == 2)
	for shadow in pack:
		shadow.position = tower.position + Vector2(500, 0)
	tower._process(0.5)
	assert(tower.storms.is_empty() and tower.performance.hits == 24)
	# A lone kill leaves two stored charges.
	tower.reset_attack()
	pack[0].health = 0.5
	pack[0].position = tower.position + Vector2(80, 0)
	tower._process(0.1)
	tower._process(0.65)
	assert(pack[0].is_queued_for_deletion() and tower.strikes_left == 2)
	assert(&"pop" in cues and &"hit" not in cues)
	tower._process(12.0)
	assert(tower.strikes_left == 2 and tower.visual.lit_charges == 2 and tower.visual.charge == 1.0)
	tower.reset_attack()
	for i in 3:
		pack[i + 1].position = tower.position + Vector2.from_angle(TAU * i / 3) * 180
	game.lantern.position = tower.position + Vector2(180, 0)
	tower._process(0.01)
	assert(tower.strikes_left == 2)
	# Half of the first interval unboosted, the other half at 1.5x.
	tower._process(0.6)
	game.lantern.position = tower.position + Vector2(90, 0)
	tower._process(0.39)
	assert(tower.strikes_left == 2)
	tower._process(0.01)
	assert(tower.strikes_left == 1)
	# Leave the boost partway through the next interval.
	tower._process(0.4)
	game.lantern.position = tower.position + Vector2(180, 0)
	tower._process(0.59)
	assert(tower.strikes_left == 1)
	tower._process(0.01)
	assert(tower.strikes_left == 0)
	tower.reset_attack()
	game.fire_rate_level = 5
	game.proximity_level = 5
	game.configure_turret(tower)
	tower._process(0.01)
	assert(is_equal_approx(tower.strike_interval, 1.2 / 2.25))
	tower._process(0.52)
	assert(tower.strikes_left == 2)
	tower._process(tower.strike_interval - 0.52)
	assert(tower.strikes_left == 1)
	game.lantern.position = tower.position + Vector2(90, 0)
	tower._process(1.2 / 4.5 / 2)
	assert(is_equal_approx(tower.visual.charge, 0.5))
	tower._process(1.2 / 4.5 / 2)
	assert(tower.strikes_left == 0)
	assert(tower.storms.size() == 3)
	tower._process(1.06)
	assert(tower.strikes_left == 0)
	tower._process(0.01)
	assert(tower.strikes_left == 3, "All three zones are still covered")
	tower.reset_attack()
	assert(get_node_count_in_group("stormclouds") == 0)
	tower._process(0.01)
	# Overcharge expires halfway through the frame, so only 0.05s gets doubled.
	game.pickups.bonuses[game.pickups.Kind.OVERCHARGE] = 0.05
	tower._process(0.1)
	assert(is_equal_approx(tower.next_strike, tower.strike_interval - 0.3))
	game.pickups.bonuses.clear()
	pack[1].take_damage(1.0)
	assert(&"hit" in cues, "Other damage keeps the normal hit sound")
	_defeat_keeper()
	assert(game.earned_towers.is_empty() and not game.has_node("StormglassUnlock"))
	game.lantern.take_damage(999)
	assert(tower.strikes_left == 3 and tower.storms.is_empty() and game.last_run.defense[1].kind == "stormglass")
	# The final hit ends combat synchronously, even mid-chain.
	game.continue_to_preparation()
	game.start_run()
	game.lantern.elapsed = 900
	game.encounters.update_final_encounter()
	var snuffer = get_first_node_in_group("final_bosses")
	snuffer._process(3.0)
	snuffer.position = tower.position + Vector2(80, 0)
	snuffer.speed = 0
	snuffer.health = 0.25
	tower._process(0.01)
	tower._process(0.65)
	assert(game.last_run.victory and tower.storms.is_empty())
	assert(get_node_count_in_group("stormclouds") == 0)
	assert(game.last_run.defense[1].damage == 0.25)
	game.free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_load()
	game.start_run()
	game.encounters._spawn_boss()
	get_first_node_in_group("bosses").take_damage(9999)
	_defeat_keeper()
	game.lantern.take_damage(999)
	assert(game.earned_towers == ["tidecaller", "stormglass"])
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PASS: Stormglass unlock, save, Codex, workshop, clouds, chains, retargeting, recovery, stats and double reward")
	quit()
