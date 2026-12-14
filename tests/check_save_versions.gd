extends SceneTree

var path := "/tmp/lll-save-version-%d.json" % OS.get_process_id()
var slots := {}

func _initialize() -> void:
	call_deferred("check")

func game(version: String, legacy := false) -> Node2D:
	ProjectSettings.set_setting("application/config/version", version)
	var scene = load("res://main.tscn").instantiate()
	scene.game_version = version
	scene.profile_path = path
	if legacy:
		scene.save_path = path
	root.add_child(scene)
	slots[scene.save_path] = true
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	return scene

func check() -> void:
	var original: String = ProjectSettings.get_setting("application/config/version")
	var scene := game("0.1.5", true)
	scene.banked_energy = 1047.0
	scene.damage_level = 5
	scene.proximity_level = 3
	var builder = scene.get_node("BuildController")
	builder.begin_placement("pulse")
	assert(builder.try_place(Vector2(100, 100)))
	var token: String = scene.leaderboard_profile.token
	scene.start_run()
	scene.lantern.elapsed = 150
	scene.end_run(true)
	assert(scene.save_progress())
	var old := FileAccess.get_file_as_string(path)
	scene.free()
	await process_frame
	scene = game("0.1.6")
	assert(scene.banked_energy == 987.0 and scene.best_time == 150, "Import a compatible legacy patch")
	assert(scene.save_path != path and scene.save_progress())
	scene.free()
	await process_frame
	scene = game("0.2.0")
	var current: String = scene.save_path
	assert(scene.banked_energy == 0 and scene.damage_level == 0 and scene.proximity_level == 0, "New minor starts fresh")
	assert(scene.best_time == 0 and scene.leaderboard_profile.pending.is_empty())
	assert(scene.leaderboard_profile.token == token and scene.achievements.data.unlocked.has("first_tower"))
	assert(get_nodes_in_group("turrets").size() == 1 and scene.save_is_readable)
	scene.banked_energy = 600
	assert(scene.buy_upgrade("damage"))
	builder = scene.get_node("BuildController")
	builder.begin_placement("pulse")
	assert(builder.try_place(Vector2(100, 100)))
	scene.start_run()
	scene.lantern.elapsed = 940
	scene.end_run(false, true)
	assert(FileAccess.get_file_as_string(path) == old, "Old builds can still open their original save")
	scene.free()
	await process_frame
	scene = game("0.2.10")
	assert(scene.save_path == current and scene.damage_level == 1 and scene.banked_energy == 180)
	var turrets := get_nodes_in_group("turrets")
	assert(turrets.size() == 2 and turrets[1].turret_type == "pulse" and turrets[1].purchase_cost == 60)
	assert(turrets[1].position.is_equal_approx(Vector2(100, 100)))
	assert(scene.best_time == 900 and scene.version_clears["0.2.10"] == 940)
	assert(scene.leaderboard_profile.pending.version == "0.2.0", "Pending offers keep the original release")
	scene.start_run()
	scene.lantern.elapsed = 950
	scene.end_run(false, true)
	assert(not scene.last_run.new_best and scene.leaderboard_profile.pending.version == "0.2.0")
	scene.continue_to_preparation()
	scene.start_run()
	scene.lantern.elapsed = 910
	scene.end_run(false, true)
	assert(scene.last_run.new_best and scene.leaderboard_profile.pending.version == "0.2.10")
	scene.free()
	await process_frame
	scene = game("0.2.0")
	assert(scene.version_clears["0.2.0"] == 910 and scene.leaderboard_profile.pending.clearTimeMs == 910000, "Patch rollback shares the fastest clear")
	assert(scene.set_assist("cheap_upgrades", true))
	scene.free()
	await process_frame
	scene = game("0.2.1")
	assert(scene.assisted_progress and not scene.leaderboard_eligible(), "Patch changes cannot clear assisted history")
	scene.free()
	await process_frame
	scene = game("0.1.6")
	assert(scene.banked_energy == 987.0 and scene.damage_level == 5 and scene.proximity_level == 3)
	assert(scene.best_time == 150 and scene.leaderboard_profile.pending.version == "0.1.5")
	assert(scene.leaderboard_eligible() and FileAccess.get_file_as_string(path) == old)
	scene.free()
	await process_frame
	scene = game("0.20.0")
	assert(scene.save_path != current and scene.banked_energy == 0 and scene.best_time == 0)
	scene.free()
	await process_frame
	scene = game("1.0.0-alpha.1")
	var alpha_slot: String = scene.save_path
	assert(alpha_slot.ends_with("-1.0-alpha.json") and scene.banked_energy == 0)
	assert(not scene.PROGRESS_STORE.same_board("1.0.0-alpha.1", "1.0.0-alpha.01"))
	scene.banked_energy = 123
	scene.forests.lifetime = 41620
	scene.forests.cleared.woods = true
	assert(scene.save_progress())
	scene.free()
	await process_frame
	scene = game("1.0.0-alpha.12")
	assert(scene.save_path == alpha_slot and scene.banked_energy == 123, "Alpha updates share progress")
	assert(scene.forests.unlocked("wilds") and scene.forests.cleared.has("woods"))
	scene.free()
	await process_frame
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"version":1,"energy":999,"best_time":300,"turrets":[[0.5,0.5]]}')
	file.close()
	scene = game("1.0.0")
	assert(scene.save_path != alpha_slot and not scene.PROGRESS_STORE.same_board("1.0.0-alpha.1", "1.0.0"))
	assert(scene.banked_energy == 0.0 and scene.best_time == 0.0, "Unversioned old saves start fresh")
	assert(scene.forests.lifetime == 0 and scene.forests.cleared.is_empty(), "1.0 starts with no alpha earnings or seals")
	scene.free()
	ProjectSettings.set_setting("application/config/version", original)
	for slot in slots:
		if FileAccess.file_exists(slot):
			DirAccess.remove_absolute(slot)
	DirAccess.remove_absolute(path + ".achievements-editor.json")
	print("PASS: legacy saves, patch upgrades and rollback, independent minor versions, lifetime achievements and identity")
	quit()
