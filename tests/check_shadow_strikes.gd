extends SceneTree


func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	var game = load("res://main.tscn").instantiate()
	game.save_path = "user://shadow-check-%d.json" % OS.get_process_id()
	root.add_child(game)
	current_scene = game
	game.start_run()
	game.set_process(false)
	game._set_turrets_active(false)
	var lamp = game.lantern
	lamp.set_process(false)
	lamp.set_physics_process(false)
	var encounters = game.encounters
	encounters.boss_spawned = true
	lamp.elapsed = 780.0
	encounters.update_rainkeeper_encounter()
	var boss = get_first_node_in_group("rainkeepers")
	boss._process(3.0)
	encounters.shadows.update(game)
	assert(not has_group("hazards"), "No shadows during the Rainkeeper fight")
	boss.take_damage(2000.0)
	await process_frame
	lamp.elapsed = 789.99
	encounters.shadows.update(game)
	assert(not has_group("hazards"), "A late kill still gives ten seconds of peace")
	lamp.elapsed = 790.0
	encounters.update(0.0)
	var first = get_first_node_in_group("hazards")
	assert(first.warning == 2.5)
	paused = true
	await process_frame
	await process_frame
	assert(first.age == 0.0)
	paused = false
	lamp.position.x += 66
	first._process(2.5)
	assert(lamp.health == lamp.max_health, "Stepping just outside the fixed mark avoids the hit")
	game._clear_enemies()
	encounters.reset()
	assert(not has_group("hazards") and encounters.shadows.defeated_at == INF)

	# Walk a normal night in tenths of a second with an early Rainkeeper kill.
	encounters.boss_spawned = true
	encounters.rainkeeper_spawned = true
	encounters.shadows.defeated_at = 670.0
	var marks := []
	for tick in range(7790, 8901):
		lamp.elapsed = tick / 10.0
		encounters.shadows.update(game)
		var mark = get_first_node_in_group("hazards")
		if mark:
			marks.append(lamp.elapsed)
			mark.free()
	assert(marks == [780.0, 792.0, 804.0, 810.0, 818.0, 826.0, 834.0,
		840.0, 841.0, 850.0, 851.0, 860.0, 861.0,
		870.0, 871.0, 872.0, 878.0, 879.0, 880.0, 886.0, 887.0, 888.0])

	# Short nights still give a full second between individual targeting decisions.
	game.assists.short_night = true
	encounters.reset()
	encounters.boss_spawned = true
	encounters.rainkeeper_spawned = true
	encounters.shadows.defeated_at = 400.0
	for i in 3:
		lamp.elapsed = 435.0 + i
		lamp.position.x += 80.0
		encounters.shadows.update(game)
		assert(get_nodes_in_group("hazards").size() == i + 1)
	var triple := get_nodes_in_group("hazards")
	assert(triple[0].position.x == lamp.position.x - 160 and triple[1].position.x == lamp.position.x - 80)
	assert(triple[2].position == lamp.position and triple[2].warning == 1.5)
	lamp.position.x += 65.0
	triple[2]._process(1.49)
	assert(lamp.health == lamp.max_health)
	triple[2]._process(0.02)
	triple[2]._process(0.1)
	assert(lamp.health == lamp.max_health - 8.0, "The marked edge deals 8 damage exactly once")
	game._clear_enemies()
	lamp.elapsed = 443.0
	encounters.shadows.update(game)
	assert(not has_group("hazards"), "Skip triples that cannot finish before the lull")
	lamp.elapsed = 445.0
	encounters.spawn_progress = 1.0
	encounters.update(1.0)
	assert(not has_group("enemies") and not has_group("hazards"))
	lamp.elapsed = 450.0
	encounters.update(0.01)
	assert(has_group("final_bosses") and get_nodes_in_group("enemies").size() > 1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	print("PASS: Shadow Strike timing, targeting, pause, dodge, damage, short nights and Snuffer handoff")
	quit()
