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
	for kind in ["pulse", "sniper", "ember", "tidecaller", "stormglass"]:
		var tower = game.turret_scene(kind).instantiate()
		game.configure_turret(tower)
		game.add_child(tower)
		tower.position = lamp.position
		towers.append(tower)
	var pulse = towers[1]
	var watch = towers[2]
	var pot = towers[3]
	var tide = towers[4]
	var storm = towers[5]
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
		expect(tower.visual.boost_marker.visible == (tower != pulse and tower != guardian), "Boost marker eligibility for " + tower.turret_type)
	expect(lamp.visual.boost_phase > 0, "The spark travels while boosted")
	expect(is_equal_approx(lamp.visual.head.rotation, -PI / 2) and lamp.visual.head.position.y > 3.9, "Lamp recoils away from its shot")
	expect(pulse.visual.core.scale.x > 0.25 and pulse.visual.left.rotation != 0, "Pulse crystal and orbit animate")
	expect(is_equal_approx(watch.visual.head.rotation, watch.aim_angle), "Watchlight lens points at its hit")
	expect(pot.visual.left.rotation > 0 and pot.visual.right.rotation < 0, "Pot handles lift on launch")
	expect(guardian.visual.left.rotation == -guardian.visual.right.rotation, "Guardian wings spread together")
	var before: float = pulse.visual.clock
	var first_beat: float = storm.visual.charge
	paused = true
	await process_frame
	await process_frame
	expect(before == pulse.visual.clock, "Pause freezes the orbit")
	expect(storm.visual.charge == first_beat, "Pause freezes the crown")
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
	expect(storm.visual.charge == 1.0 and tide.visual.charge == 1.0, "Reduced effects settle the boss towers")
	expect(storm.visual.lit_charges == 2, "Reduced effects keep the actual charge count")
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
	lamp._process(0.47)
	expect(is_equal_approx(lamp.visual.charge, 0.5), "Half a second at 1.5x boost extends the lamp halfway")
	var crystal: float = pulse.visual.core.position.y
	var flame: float = pot.visual.core.scale.y
	var pearl: float = tide.visual.core.position.y
	pulse._process(1.5)
	pot._process(1.0)
	tide._process(1.2)
	expect(pulse.visual.core.position.y < crystal, "Crystal lifts between pulses")
	expect(pot.visual.core.scale.y > flame and pot.visual.left.rotation < 0.4, "Fire builds and handles open")
	expect(tide.visual.core.position.y < pearl, "Pearl rises before the next wave")
	for side in [-1, 1]:
		game.encounters._spawn_enemy()
		var shadow = get_nodes_in_group("enemies").back()
		shadow.position = lamp.position + Vector2(185 * side, 0)
		shadow.speed = 0
	storm._process(0.37)
	expect(is_equal_approx(storm.visual.charge, 0.5), "Crown follows the boosted strike interval")
	storm._process(0.4)
	expect(storm.visual.charge < 0.001, "Second strike drops the crown")
	expect(storm.visual.lit_charges == 1, "Second strike leaves one light on")
	storm._process(0.8)
	storm._process(1.6)
	expect(is_equal_approx(storm.visual.charge, 0.5), "After the third strike the crown follows boosted recovery")
	expect(storm.visual.lit_charges == 0, "All lights stay dark during reload")
	storm.reset_attack()
	expect(storm.visual.lit_charges == 3, "A fresh run starts with all three lights on")
	storm._process(0.01)
	guardian._process(14.0)
	expect(guardian.visual.modulate.a < 1.0 and guardian.remaining > 0, "Sentinel fades before expiry")
	game.damage_level = 3
	game.slow_levels.slow_duration = 5
	game._set_turrets_active(false)
	for tower in get_nodes_in_group("turrets"):
		game.configure_turret(tower)
		expect(tower.trim_tier == (2 if tower == pulse else 0), "Only tower-specific upgrades count toward trim")
		expect(tower.visual.trim.visible == (tower == pulse), "Global damage adds no fireflies")
		expect(tower.visual.trim.get_parent() == tower.visual, "Fireflies stay level while aiming")
		expect(not tower.visual.star.visible and tower.visual.clock == 0, "Round reset restores idle pose")
		expect(tower.visual.charge == 1.0, "Round reset restores the ready pose even during a volley")
		expect(not tower.visual.boost_marker.visible, "Round reset clears boost marker")
	game.unlocked_towers.assign(["stormglass"])
	for points in range(16):
		game.storm_levels.conduction = mini(points, 5)
		game.storm_levels.downpour = clampi(points - 5, 0, 5)
		game.storm_levels.thunderhead = maxi(0, points - 10)
		game.configure_turret(storm)
		var tier: int = [0,1,1,1,1,2,2,2,2,2,3,3,3,3,3,4][points]
		expect(storm.trim_tier == tier and storm.visual.trim.visible == (tier > 0), "Fireflies at %d points" % points)
		expect(storm.visual.trim.tier == tier, "Firefly count at %d points" % points)
	var sparks = storm.visual.trim
	var region: Rect2 = sparks.region_rect
	await process_frame
	expect(sparks.region_rect == region and not sparks.can_process(), "Pause freezes sparks")
	display.reduce_effects = true
	display.changed.emit()
	expect(not sparks.is_processing() and sparks.visible, "Reduced effects retain still fireflies")
	display.reduce_effects = false
	display.quality = display.Quality.HIGH
	display.changed.emit()
	expect(sparks.is_processing(), "Restoring motion restarts sparks")
	sparks._process(1.0 / 30.0)
	expect(sparks.region_rect != region, "The fireflies advance at 30 fps")
	sparks._process(239.0 / 30.0)
	expect(sparks.region_rect == region, "Animation loops after eight seconds")
	storm.position.y = game.get_arena_rect().end.y - 20
	storm.visual.force_update_transform()
	expect(sparks.position.y <= -34, "Fireflies move above a tower at the bottom edge")
	storm.position.y = game.get_arena_rect().get_center().y
	storm.visual.force_update_transform()
	expect(sparks.position.y >= 34, "Fireflies clear the boost ring and charge lights")
	paused = false
	var path: String = game.achievements.path
	game.free()
	DirAccess.remove_absolute(path)
	print("Turret art checks: %d failures" % failures)
	quit(1 if failures else 0)
