extends SceneTree

# Use -- --preview for a disposable refuge after both Grove bosses.
const COIL := preload("res://turrets/cindercoil.gd")
var path := "user://grove-check-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
var capture := OS.get_environment("LLL_GROVE_CAPTURE")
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


func _shot(label: String) -> void:
	if capture.is_empty():
		return
	for i in 6:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(capture.path_join(label + ".png"))


func _check() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	await process_frame
	_load_game()
	var prep = game.get_node("PreparationUI")
	var map = prep.forest_map
	game.forests.lifetime = 9999
	assert(not game.select_forest("grove") and not game.buy_upgrade("wildfire"))
	game.forests.finish(1, false)
	prep.open_view(prep.View.MAP)
	map.buttons.grove.pressed.emit()
	assert(not map.travel.disabled)
	map.travel.pressed.emit()
	assert(game.forests.current == "grove" and not game.clearing.visible)
	assert(get_node_count_in_group("turrets") == 1 and game.energy_multiplier() == 1.5)
	if "--night" in OS.get_cmdline_user_args():
		await _full_night()
		return
	game.start_run()
	game.lantern.elapsed = 16
	game.encounters.update(12.1)
	var director = game.encounters
	assert(director.seen.has("giant") and director.seen.has("cinder"))
	var tunnel = get_first_node_in_group("active_tunnels")
	tunnel.mark = Vector2(50, 100)
	tunnel._breach()
	assert(director.seen.has("burrower"))
	game.lantern.elapsed = 299.9
	director.update(0.1)
	assert(not director.boss_spawned)
	game.lantern.elapsed = 300
	director.update(0.1)
	var boss = get_first_node_in_group("bosses")
	assert(boss.get_script() == preload("res://ashen/smolder.gd") and director.seen.has("smolder"))
	assert(boss.health == 1500 and boss.max_health == 1500)
	assert(not director.seen.has("drencher") and not director.seen.has("pursuer"))
	await _shot("grove")
	boss._process(boss.ARRIVAL)
	boss.take_damage(boss.health)
	var earned: float = game.lantern.energy
	assert(earned >= 450 and game.earned_towers == ["cindercoil"])
	assert(game.grove_outro == 0 and game.lantern.running)
	if not capture.is_empty():
		await create_timer(2.9).timeout
	await _shot("unlock")
	game.lantern.elapsed = 599.9
	director.update(0.1)
	assert(not director.seen.has("furnace"))
	game.lantern.elapsed = 600
	director.update(0.1)
	var furnace = get_first_node_in_group("bosses")
	assert(furnace.get_script() == preload("res://ashen/furnace.gd") and director.seen.has("furnace"))
	assert(furnace.health == 3200 and "sunspire" not in game.unlocked_towers)
	furnace._process(furnace.ARRIVAL)
	furnace.take_damage(furnace.health)
	assert(game.earned_towers == ["cindercoil", "sunspire"])
	assert(get_node_count_in_group("enemies") == 0)
	earned = game.lantern.energy
	game._process(7)
	assert(game.phase == game.Phase.RESULTS and game.last_run.grove_complete)
	assert(game.banked_energy == earned and not game.last_run.victory)
	assert(game.forests.cleared.is_empty() and game.leaderboard_profile.pending.is_empty())
	await _shot("reward")
	game.continue_to_preparation()
	await process_frame
	prep.open_view(prep.View.CODEX)
	for tab in [1, 2, 5]:
		prep.codex_page.select(tab)
		await _shot("codex%d" % tab)
	assert(prep.codex_page.rows.cindercoil.portrait.revealed)
	prep.open_view(prep.View.PLACEMENT)
	var build = game.get_node("BuildController")
	assert(build.coil_button.is_visible_in_tree())
	build.coil_button.pressed.emit()
	assert(build.try_place(game.get_arena_rect().get_center() - Vector2(80, 0)))
	prep.open_view(prep.View.UPGRADES)
	var workshop = prep.workshop
	workshop.tabs.cindercoil.grab_focus()
	for kind in game.coil_levels:
		workshop.buttons[kind].grab_focus()
		assert(workshop.preview.kind == kind and not workshop.buttons[kind].disabled)
		workshop.buttons[kind].pressed.emit()
		assert(workshop.preview.rank == 1)
	assert(is_equal_approx(game.banked_energy, earned - 360))
	assert(game.save_progress())
	game.free()
	await process_frame
	_load_game()
	assert(game.save_is_readable and game.forests.current == "grove" and game.grove_background.visible)
	assert(game.unlocked_towers == ["cindercoil", "sunspire"] and game.coil_levels.values().count(1) == 3)
	var tower = get_nodes_in_group("turrets")[1]
	assert(tower is COIL and tower.wildfire == 1 and tower.attack_range == 348 and tower.inferno == 1)
	assert(game.PROGRESS_STORE.valid_run_layout(game._run_turret_layout()))
	prep = game.get_node("PreparationUI")
	game.banked_energy = 8000
	game.damage_level = 3
	game.fire_rate_level = 2
	game.health_level = 5
	game.configure_lantern()
	for turret in get_nodes_in_group("turrets"):
		game.configure_turret(turret)
	prep.open_view(prep.View.UPGRADES)
	prep.workshop.tabs.cindercoil.grab_focus()
	prep.workshop.inspect("wildfire")
	await process_frame
	if "--preview" in OS.get_cmdline_user_args():
		root.title = "Little Last Light · Ashen Grove · Offline playtest"
		return
	prep.workshop.preview.clock = 1.18
	await _shot("workshop")
	prep.workshop.preview.clock = 1.89
	await _shot("wildfire")
	prep.go_back()
	game.start_run()
	_check_wildfire(tower)
	game.end_run(true)
	game.continue_to_preparation()
	assert(game.select_forest("woods") and game.clearing.visible)
	assert(get_node_count_in_group("turrets") == 1 and game.best_time == 0)
	build = game.get_node("BuildController")
	build.begin_placement("cindercoil")
	assert(build.try_place(Vector2(144, 144)))
	game.start_run()
	game.lantern.elapsed = 301
	game.encounters.update(0.1)
	assert(get_first_node_in_group("bosses").get_script() == game.encounters.BOSS_SCRIPT)
	game.end_run(true)
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("PASS: Grove travel, both bosses, rewards, workshop, save, Wildfire and return to Woods")
	quit()


# Optional full-length smoke test with a heavily upgraded mixed defense.
func _full_night() -> void:
	seed(623)
	game.damage_level = 5
	game.fire_rate_level = 5
	game.health_level = 5
	game.proximity_level = 5
	game.splash_level = 5
	game.banked_energy = 8000
	game.configure_lantern()
	game.configure_turret(get_first_node_in_group("turrets"))
	var build = game.get_node("BuildController")
	var center: Vector2 = game.get_arena_rect().get_center()
	var kinds := ["damage", "sniper", "ember", "pulse", "sniper", "damage", "sniper", "ember", "sniper", "damage"]
	var points := preload("res://tests/balance_bot.gd").positions("rings", center, 0)
	for i in range(1, kinds.size()):
		build.begin_placement(kinds[i])
		assert(build.try_place(points[i - 1]))
	game.start_run(game.night.Skies.STORM)
	var veteran := preload("res://tests/simulate_grove.gd").GroveVeteran.new()
	veteran.heat = get_first_node_in_group("hazards")
	veteran.begin(game, {"motion": "veteran"})
	physics_frame.connect(veteran.steer)
	while game.lantern.running and game.lantern.elapsed < 840:
		await process_frame
	physics_frame.disconnect(veteran.steer)
	print("Grove run ", game.lantern.elapsed, "s, HP ", game.lantern.health, ", towers ", game.earned_towers)
	assert(game.last_run.grove_complete and game.earned_towers == ["cindercoil", "sunspire"])
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	quit()


func _check_wildfire(tower: COIL) -> void:
	for rank in range(6):
		assert(COIL.spread_radius(rank) == [0, 40, 48, 56, 64, 72][rank])
		assert(COIL.spread_count(rank) == [0, 1, 1, 2, 2, 3][rank])
	var fire := COIL.Wake.new()
	fire.tower = tower
	fire.dps = 2.0
	game.add_child(fire)
	var foe := preload("res://enemies/enemy.gd").new()
	foe.position = Vector2(100, 120)
	foe.target = game.lantern
	game.add_child(foe)
	fire.leave(foe.position)
	fire._burn(0.1, 0)
	foe.position.x += 100
	foe.take_damage(1)
	assert(is_equal_approx(fire.lifetime, 3.3))
	var neighbor := _neighbor(foe.position + Vector2(40, 0))
	var outside := _neighbor(foe.position + Vector2(41, 0))
	fire._burn(0.1, 0)
	assert(fire.secondary.has(neighbor.get_instance_id()) and fire.secondary.size() == 1)
	neighbor.position.x += 120
	for i in 11:
		fire._burn(0.1, 0)
	assert(is_equal_approx(neighbor.health, 1) and outside.health == 3 and fire.burning.is_empty())
	# A real Cinder splits only after emitting killed. Both fragments should ignite.
	tower.wildfire = 3
	fire.dps = 20
	var cinder := preload("res://ashen/cinder.gd").new()
	cinder.position = Vector2(100, 120)
	cinder.heading = Vector2.RIGHT
	cinder.target = game.lantern
	cinder.split.connect(game.encounters.grove._split.bind(game))
	game.add_child(cinder)
	var untouched := _neighbor(cinder.position + Vector2(45, 0))
	fire._burn(0.1, 0)
	assert(fire.secondary.size() == 2)
	for id in fire.secondary:
		assert(instance_from_id(id).fragment)
	fire.points.clear()
	fire._burn(0.1, 0)
	assert(fire.burning.is_empty() and fire.deaths.is_empty() and untouched.health == 3)


func _neighbor(point: Vector2) -> Node2D:
	var enemy := preload("res://enemies/enemy.gd").new()
	enemy.position = point
	enemy.max_health = 3
	enemy.target = game.lantern
	game.add_child(enemy)
	return enemy
