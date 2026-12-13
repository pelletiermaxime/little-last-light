extends SceneTree

var failures := 0


func _initialize() -> void:
	call_deferred("check")


func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + message)


func check() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	var display = root.get_node("DisplaySettings")
	display.quality = display.Quality.HIGH
	display.reduce_effects = false
	root.get_node("GameAudio").muted = true
	var game = load("res://main.tscn").instantiate()
	game.save_path = "user://combat-test-%d.json" % OS.get_process_id()
	root.add_child(game)
	current_scene = game
	game.start_run()
	game.set_process(false)
	game.lantern.set_process(false)
	game.lantern.set_physics_process(false)
	game._set_turrets_active(false)
	var fx = game.get_node("CombatEffects")
	var lamp = game.get_node("Turret")
	game.encounters._spawn_enemy()
	var enemy = get_nodes_in_group("enemies")[0]
	enemy.position = lamp.position + Vector2(60, 0)
	enemy.health = 50
	enemy.max_health = 50
	for strength in [1, 5, 6, 10, 11, 50]:
		enemy.max_health = strength
		var expected := 0 if strength < 6 else (1 if strength < 11 else 2)
		expect(enemy._mantle() == expected, "Pursuer outline follows spawn strength at %d HP" % strength)
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	enemy.apply_slow(0.5, 1.0)
	var slow_time: float = enemy.slow_remaining
	lamp._process(0.0)
	expect(enemy.hit_flash and enemy.body.self_modulate != Color.WHITE, "Hit lights up the frozen body")
	expect(enemy.body.scale.x < 1.0 and enemy.contact_distance == 20.0, "Hit compresses only the artwork")
	expect(fx.bursts.size() == 1 and fx.bursts[0].kind == fx.Kind.GOLD, "Lamp hit creates gold sparks")
	paused = true
	await process_frame
	await process_frame
	expect(fx.bursts[0].age == 0 and enemy.hit_flash, "Pause holds sparks and flashes")
	paused = false
	fx._process(0.1)
	expect(not enemy.hit_flash and enemy.body.self_modulate == Color.WHITE and enemy.slow_remaining == slow_time, "Flash expires while disabled without clearing the slow")
	expect(enemy.body.scale == Vector2.ONE, "Hit pose clears with the flash")
	for kind in ["sniper", "pulse", "ember"]:
		var tower = game.turret_scene(kind).instantiate()
		tower.position = lamp.position
		game.add_child(tower)
		tower.set_process(false)
		tower._process(0.0)
		match kind:
			"sniper":
				expect(fx.bursts.back().kind == fx.Kind.BEAM, "Watchlight leaves an afterimage")
			"pulse":
				expect(fx.ripples == 1 and fx.bursts.back().age < 0, "Ripple waits for the wave front")
				fx._process(0.15)
				expect(fx.bursts.back().age == 0, "Ripple starts when wave reaches target")
			"ember":
				expect(tower.pending_time > 0 and fx.bursts.back().kind != fx.Kind.EMBERS, "No early explosion")
				tower._process(tower.FLIGHT_TIME)
				expect(fx.bursts.back().kind == fx.Kind.EMBERS, "Embers scatter at the landing point")
	var pickups = game.pickups
	pickups.active = true
	pickups.kind = pickups.Kind.SENTINEL
	pickups.pickup_position = lamp.position
	pickups._collect()
	pickups.sentinel._process(0.01)
	expect(fx.bursts.back().kind == fx.Kind.BOLT, "Sentinel trails a bolt")
	pickups.sentinel._process(15.0)
	expect(fx.bursts.back().kind == fx.Kind.SPIRIT, "Expiring Sentinel leaves a dissolve")
	display.reduce_effects = true
	display.changed.emit()
	enemy.take_damage(1.0)
	expect(fx.bursts.is_empty() and not fx.is_processing() and not enemy.hit_flash, "Reduced effects clear active and future flourishes")
	display.reduce_effects = false
	display.quality = display.Quality.LOW
	display.changed.emit()
	enemy.take_damage(1.0)
	fx.explode(enemy.position, 65)
	expect(fx.bursts.is_empty() and enemy.hit_flash, "Low keeps brief hit feedback without particle bursts")
	display.quality = display.Quality.HIGH
	display.changed.emit()
	fx.ripple(lamp.position, enemy, 175, 0.45)
	enemy.take_damage(1000)
	expect(enemy.is_queued_for_deletion() and fx.deaths == 1, "Death is immediate and leaves smoke")
	expect(not fx.bursts.back().ember_shell, "Pursuers leave violet wisps")
	var charger = game.encounters.CHARGER_SCENE.instantiate()
	charger.target = game.lantern
	game.add_child(charger)
	charger.take_damage(100)
	expect(fx.bursts.back().ember_shell and fx.deaths == 2, "Chargers use the shared smoke budget for embers")
	await process_frame
	await process_frame
	fx._process(0.1)
	expect(fx.ripples == 0 and fx.flashes.is_empty(), "Discard a deleted ripple target and its flash")
	fx.reset()
	for i in 300:
		var target = game.encounters.ENEMY_SCENE.instantiate()
		target.position = lamp.position + Vector2.from_angle(i * 2.4) * 110
		game.add_child(target)
	pickups.kind = pickups.Kind.FLARE
	pickups.active = true
	pickups.pickup_position = lamp.position
	pickups._collect()
	expect(fx.deaths == fx.MAX_DEATHS, "Mass kills cap simultaneous smoke")
	for target in get_nodes_in_group("enemies"):
		expect(target.is_queued_for_deletion(), "Burst budget never limits damage")
	for i in 100:
		fx.shot("damage", lamp.position, lamp.position + Vector2.RIGHT * i)
	expect(fx.bursts.size() == fx.MAX_BURSTS, "Combined effects have a hard limit")
	fx._process(1.0)
	expect(fx.bursts.is_empty() and not fx.is_processing(), "No idle processing after effects expire")
	fx.dissolve(lamp.position)
	game.end_run(true)
	expect(fx.bursts.is_empty() and not fx.is_processing(), "Round end clears the canvas")
	var achievements_path: String = game.achievements.path
	var path: String = game.save_path
	game.free()
	DirAccess.remove_absolute(achievements_path)
	DirAccess.remove_absolute(path)
	print("Combat effect checks: %d failures" % failures)
	quit(1 if failures else 0)
