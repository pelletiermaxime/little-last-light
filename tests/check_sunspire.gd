extends SceneTree

const SPIRE := preload("res://turrets/sunspire.gd")
var path := "user://sunspire-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
var game


func _initialize() -> void:
	_check.call_deferred()


func _load() -> void:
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
	_load()
	game.banked_energy = 12000
	var build = game.get_node("BuildController")
	build.begin_placement("sunspire")
	assert(not build.placing and not game.buy_upgrade("radiance"))
	game.forests.lifetime = 10000
	assert(game.select_forest("grove"))
	game.start_run()
	game.lantern.elapsed = 600
	game.encounters.update(0.1)
	var grove = game.encounters.grove
	assert(not grove.furnace_spawned)
	var boss = get_first_node_in_group("bosses")
	boss._process(boss.ARRIVAL)
	boss.take_damage(boss.health)
	game.encounters.update(0.1)
	assert(not grove.furnace_spawned)
	game.lantern.elapsed += 7
	game.encounters.update(0.1)
	assert(grove.furnace_spawned)
	game.lantern.take_damage(1000)
	assert(not game.last_run.grove_complete and "sunspire" not in game.unlocked_towers)
	game.continue_to_preparation()
	var prep = game.get_node("PreparationUI")
	prep.open_view(prep.View.CODEX)
	assert(prep.codex_page.rows.sunspire.unknown.text == "Defeat the Furnace")
	game.start_run()
	game.lantern.elapsed = 300
	game.encounters.update(0.1)
	boss = get_first_node_in_group("bosses")
	boss._process(boss.ARRIVAL)
	boss.take_damage(boss.health)
	game.lantern.elapsed = 600
	game.encounters.update(0.1)
	boss = get_first_node_in_group("bosses")
	boss._process(boss.ARRIVAL)
	boss.take_damage(boss.health)
	game._process(7)
	assert(game.earned_towers == ["sunspire"] and game.last_run.grove_complete)
	game.continue_to_preparation()
	await process_frame
	assert(game.select_forest("woods"))
	prep.open_view(prep.View.PLACEMENT)
	assert(build.sun_button.is_visible_in_tree())
	build.sun_button.pressed.emit()
	assert(build.try_place(game.get_arena_rect().get_center() - Vector2(80, 0)))
	prep.open_view(prep.View.UPGRADES)
	var workshop = prep.workshop
	workshop.tabs.sunspire.grab_focus()
	for key in game.sun_levels:
		workshop.buttons[key].grab_focus()
		assert(workshop.preview.kind == key and workshop.preview.solar.visible)
		workshop.buttons[key].pressed.emit()
		assert(workshop.preview.rank == 1)
	assert(game.save_progress())
	var saved = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(game._valid_save(saved))
	saved.unlocked_towers.erase("sunspire")
	assert(not game._valid_save(saved))
	game.free()
	await process_frame
	_load()
	assert(game.save_is_readable and game.sun_levels.values().count(1) == 3)
	var spire: SPIRE = get_nodes_in_group("turrets")[1]
	assert(spire.trim_tier == 1 and spire.peak == 3.0 and spire.retention == 0.1)
	assert(game.PROGRESS_STORE.valid_run_layout(game._run_turret_layout()))
	if "--preview" in OS.get_cmdline_user_args():
		root.title = "Little Last Light   ·   Sunspire   ·   Offline workshop"
		prep = game.get_node("PreparationUI")
		prep.open_view(prep.View.UPGRADES)
		prep.workshop.tabs.sunspire.grab_focus()
		return
	for key in game.sun_levels:
		for i in 4:
			assert(game.buy_upgrade(key))
		assert(not game.buy_upgrade(key))
	assert(spire.trim_tier == 4 and spire.charge_speed == 1.75 and spire.peak == 3.8 and spire.retention == 0.5)
	game.start_run()
	_beam(spire)
	game.lantern.elapsed = game.night_duration()
	game.encounters.update_final_encounter()
	var snuffer = get_first_node_in_group("final_bosses")
	snuffer.position = spire.position + Vector2(25, 0)
	snuffer._process(3.1)
	snuffer.health = 0.1
	var dealt: float = spire.performance.damage
	spire._attack(0.5)
	assert(game.phase == game.Phase.RESULTS and game.last_run.victory)
	assert(is_equal_approx(spire.performance.damage, dealt + 0.1))
	var report = game.get_node("ResultsScreen")
	report.defense_button.pressed.emit()
	assert(report.defense.totals.sunspire.damage > 0)
	assert(spire.lock == null and spire.retained == 0 and not spire.draft.playing)
	var achievements: String = game.achievements.path
	game.free()
	for file in [path, achievements]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("PASS: Sunspire gate, late boss, replay, shop, save, all upgrades, lock, focus, retention and run stats")
	quit()


func _enemy(point: Vector2, hp: float) -> Node2D:
	var foe := preload("res://enemies/enemy.gd").new()
	foe.target = game.lantern
	foe.position = point
	foe.max_health = hp
	game.add_child(foe)
	return foe


func _beam(spire: SPIRE) -> void:
	var first := _enemy(spire.position + Vector2(155, 0), 100)
	var other := _enemy(spire.position + Vector2(35, 0), 50)
	spire._attack(0.5)
	assert(spire.lock == first)
	assert(is_equal_approx(spire.focus, 0.5 * 1.75 * 1.5 / 4))
	first.health = 40
	spire._attack(1.5)
	assert(spire.lock == first and spire.focus == 1)
	var before: float = first.health
	spire._attack(0.5)
	assert(is_equal_approx(before - first.health, 0.5 * 3.8 * 1.2 * game.turret_damage() * game.turret_shots_per_second()))
	first.free()
	spire._attack(0.01)
	assert(spire.lock == null and spire.retained == 0.5)
	spire._attack(0.3)
	assert(spire.lock == other and spire.focus > 0.5)
	other.position.x += 250
	spire._attack(0.01)
	assert(spire.retained > 0)
	spire._attack(1.1)
	assert(spire.focus == 0 and spire.retained == 0)
