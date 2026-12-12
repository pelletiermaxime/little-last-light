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
	var game = load("res://main.tscn").instantiate()
	game.save_path = "user://turret-art-%d.json" % OS.get_process_id()
	var display = root.get_node("DisplaySettings")
	display.quality = display.Quality.HIGH
	display.reduce_effects = false
	root.get_node("GameAudio").muted = true
	root.add_child(game)
	current_scene = game
	game.start_run()
	game.set_process(false)
	game.lantern.set_process(false)
	game.lantern.set_physics_process(false)
	game.pickups.set_process(false)
	var lamp = game.get_node("Turret")
	var towers := [lamp]
	for kind in ["pulse", "sniper", "ember"]:
		var tower = game.turret_scene(kind).instantiate()
		game.configure_turret(tower)
		game.add_child(tower)
		tower.position = lamp.position
		towers.append(tower)
	var pulse = towers[1]
	var watch = towers[2]
	var pot = towers[3]
	game.pickups.active = true
	game.pickups.kind = game.pickups.Kind.SENTINEL
	game.pickups.pickup_position = lamp.position
	game.pickups._collect()
	var guardian = game.pickups.sentinel
	towers.append(guardian)
	game.encounters._spawn_enemy()
	var target = get_nodes_in_group("enemies").back()
	target.set_process(false)
	target.position = lamp.position + Vector2(0, -90)
	target.max_health = 1000.0
	target.health = 1000.0

	game.lantern.position = lamp.position + Vector2.RIGHT * 80
	for tower in towers:
		tower._process(0.0)
		expect(tower.visual.star.visible, "Activation light for " + tower.turret_type)
		tower._process(0.03)
		expect(tower.visual.boost_marker.visible == (tower in [lamp, watch, pot]), "Boost marker eligibility for " + tower.turret_type)
	expect(lamp.visual.boost_phase > 0, "The spark travels while boosted")
	expect(is_equal_approx(lamp.visual.head.rotation, -PI / 2) and lamp.visual.head.position.y > 3.9, "Lamp recoils away from its shot")
	expect(pulse.visual.core.scale.x > 0.25 and pulse.visual.left.rotation != 0, "Pulse crystal and orbit animate")
	expect(is_equal_approx(watch.visual.head.rotation, watch.aim_angle), "Watchlight lens points at its hit")
	expect(pot.visual.left.rotation > 0 and pot.visual.right.rotation < 0, "Pot handles lift on launch")
	expect(guardian.visual.left.rotation == -guardian.visual.right.rotation, "Guardian wings spread together")
	var before: float = pulse.visual.clock
	paused = true
	await process_frame
	await process_frame
	expect(before == pulse.visual.clock, "Pause freezes the orbit")
	var flight: float = pot.pending_time
	display.reduce_effects = true
	display.changed.emit()
	var phase: float = lamp.visual.boost_phase
	lamp.visual.advance(0.1)
	expect(lamp.visual.boost_marker.visible and lamp.visual.boost_phase == phase, "Reduced effects retain a static boost marker")
	for tower in towers:
		expect(not tower.visual.star.visible and not tower.visual.glow.visible, "Reduced effects remove shine")
	expect(lamp.visual.head.position == Vector2.ZERO and pulse.visual.left.rotation == 0, "Reduced effects settle moving parts immediately")
	expect(pot.pending_time == flight and pot.visual.left.rotation == 0, "Settings preserve coal in flight")
	display.reduce_effects = false
	display.quality = display.Quality.LOW
	display.changed.emit()
	watch.visual.advance(0.1)
	expect(watch.visual.boost_marker.visible and watch.visual.boost_phase == phase, "Low keeps the boost marker without motion")
	expect(not watch.visual.glow.visible and watch.visual.head.position == Vector2.ZERO, "Low keeps the Watchlight steady")
	display.quality = display.Quality.HIGH
	display.changed.emit()
	var opening: float = watch.visual.right.position.y
	watch._process(1.0)
	expect(watch.visual.right.position.y > opening, "Shutters open during recharge")
	guardian._process(14.0)
	expect(guardian.visual.modulate.a < 1.0 and guardian.remaining > 0, "Sentinel fades before expiry")
	game.damage_level = 3
	game.slow_levels.slow_duration = 5
	game._set_turrets_active(false)
	for tower in get_nodes_in_group("turrets"):
		game.configure_turret(tower)
		expect(tower.visual.trim.visible and tower.visual_level == (5 if tower == pulse else 3), "Upgrade trim works in preparation")
		expect(not tower.visual.star.visible and tower.visual.clock == 0, "Round reset restores idle pose")
		expect(not tower.visual.boost_marker.visible, "Round reset clears boost marker")
	paused = false
	var path: String = game.achievements.path
	game.free()
	DirAccess.remove_absolute(path)
	print("Turret art checks: %d failures" % failures)
	quit(1 if failures else 0)
