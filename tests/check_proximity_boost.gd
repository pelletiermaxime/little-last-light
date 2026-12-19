extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("check")

func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + message)

func check() -> void:
	var scene = load("res://main.tscn").instantiate()
	var path := "/tmp/lll-boost-%d.json" % OS.get_process_id()
	scene.save_path = path
	root.add_child(scene)
	scene.set_process(false)
	var lantern = scene.lantern
	lantern.set_process(false)
	lantern.set_physics_process(false)
	var turret = scene.get_node("Turret")
	var hud = scene.get_node("GameHUD")
	lantern.position = turret.position
	expect(not turret.in_boost_range(), "Preparation cannot boost turrets")
	scene.start_run()
	scene._set_turrets_active(false)
	lantern.position = Vector2(300, 300)
	turret.position = lantern.position + Vector2(110, 0)
	expect(turret.in_boost_range(), "Exact 110-pixel boundary is included immediately")
	turret._process(0.0)
	expect(turret.visual.boost_marker.visible, "Boost marker appears at the boundary even while idle")
	hud.refresh()
	expect(hud.boost_text.visible and hud.boost_text.text.begins_with("1 boosted"), "HUD counts active boosts")
	turret.position.x += 0.1
	expect(not turret.in_boost_range(), "Outside the boundary is unboosted")
	turret._process(0.125)
	expect(not turret.visual.boost_marker.visible, "Boost marker clears as soon as the lantern leaves range")
	expect(is_equal_approx(turret.range_indicator.modulate.a, 0.7), "Unboosted range settles at 70%")
	hud.refresh()
	expect(not hud.boost_text.visible, "HUD drops the boost label outside range")
	turret.position = lantern.position + Vector2(80, 0)
	var second = scene.TURRET_SCENE.instantiate()
	scene.add_child(second)
	second.position = lantern.position + Vector2(-80, 0)
	second.process_mode = Node.PROCESS_MODE_DISABLED
	var pulse = scene.PULSE_TURRET_SCENE.instantiate()
	scene.add_child(pulse)
	pulse.position = lantern.position + Vector2(0, 80)
	pulse.process_mode = Node.PROCESS_MODE_DISABLED
	expect(turret.in_boost_range() and second.in_boost_range(), "Every nearby damage turret benefits")
	expect(not pulse.in_boost_range(), "Slow turrets are excluded")
	second._process(0.0)
	turret._process(0.0625)
	if turret.visual.motion:
		expect(is_equal_approx(turret.range_indicator.modulate.a, 1.05), "Range brightens smoothly over 125 ms")
	turret._process(0.0625)
	expect(is_equal_approx(turret.range_indicator.modulate.a, 1.4), "Boosted range settles at 140%")
	hud.refresh()
	expect(hud.boost_text.text.begins_with("2 boosted"), "HUD counts both damage turrets and excludes Pulse")
	pulse.cooldown = 2.0
	pulse._process(0.5)
	expect(is_equal_approx(pulse.range_indicator.modulate.a, turret.COMBAT_RANGE_ALPHA), "Pulse stays at normal combat opacity")
	expect(pulse.cooldown == 1.5, "Slow turret timing remains unchanged")
	scene.encounters._spawn_enemy()
	var enemy = get_nodes_in_group("enemies")[0]
	enemy.process_mode = Node.PROCESS_MODE_DISABLED
	enemy.position = turret.position + Vector2(40, 0)
	enemy.health = 100.0
	enemy.max_health = 100.0
	turret.cooldown = 0.0
	turret._process(0.0)
	expect(is_equal_approx(enemy.health, 98.5) and turret.boosted, "Boost fires 50% more damage and activates its visual")
	turret._process(0.9)
	expect(is_equal_approx(turret.range_indicator.modulate.a, turret.BOOSTED_RANGE_ALPHA), "Boost stays bright through cooldown")
	expect(is_equal_approx(enemy.health, 98.5) and is_equal_approx(turret.cooldown, 0.15), "Boost advances 1.5 seconds of firing work per second")
	turret._process(0.11)
	expect(is_equal_approx(enemy.health, 97.0) and turret.fire_interval == 1.5, "Boost fires sooner without changing base upgrades")
	lantern.position = turret.position + Vector2(150, 0)
	turret._process(0.5)
	expect(is_equal_approx(turret.range_indicator.modulate.a, turret.COMBAT_RANGE_ALPHA), "Leaving boost restores normal range opacity")
	# The previous shot used 1.0 of the 1.01 boosted seconds, leaving 0.015 firing work.
	expect(not turret.boosted and is_equal_approx(turret.cooldown, 0.985), "Only the time spent in range is boosted")
	lantern.position = turret.position + Vector2(90, 0)
	Input.action_press("move_left")
	lantern._physics_process(0.1)
	Input.action_release("move_left")
	expect(turret.in_boost_range(), "Movement inside the aura keeps the boost")
	lantern._process(5.0)
	var hp: float = lantern.health
	lantern.take_damage(3.0)
	expect(lantern.health == hp - 3.0, "Standing near towers gives no damage absorption")
	turret.process_mode = Node.PROCESS_MODE_INHERIT
	turret._process(0.0)
	scene.get_node("PauseScreen").pause()
	var before: float = turret.cooldown
	var uptime: float = turret.performance.boost_seconds
	for frame in range(4):
		await process_frame
	expect(turret.cooldown == before, "Pausing freezes boosted fire cycles")
	expect(turret.performance.boost_seconds == uptime, "Pausing freezes boost time")
	scene.get_node("PauseScreen").resume()
	scene.end_run(true)
	expect(not turret.boosted and not turret.in_boost_range(), "Ending clears boost and visuals")
	expect(get_node_count_in_group("boosted_turrets") == 0, "End Run clears all boost counts")
	expect(turret.range_indicator.modulate.a == 1.0, "End Run restores full range opacity")
	scene.continue_to_preparation()
	scene.start_run()
	expect(turret.cooldown == 0.0, "New runs start with a fresh fire cycle")
	check_uptime(scene, turret, second)
	check_twin(scene, turret, second, pulse)
	check_cadence(scene, turret)
	scene.free()
	DirAccess.remove_absolute(path)
	if failures == 0:
		print("PASS: boost boundary, multiple towers, slow exclusion, actual shots, movement, full damage, pause and reset")
	quit(1 if failures else 0)


func check_uptime(scene, first, second) -> void:
	var report = scene.get_node("ResultsScreen").defense
	var pickups = scene.pickups
	scene.lantern.position = first.position
	second.position = first.position + Vector2(300, 0)
	pickups.grant_overcharge()
	for tower in [first, second]:
		tower._process(0.25)
		tower._process(0.75)
	report.present({"defense":scene.defense, "duration":1.0})
	expect(report._boost_text(first.performance) == "100%" and report._boost_text(second.performance) == "0%", "Boost time follows each tower even while idle")
	expect(report._boost_text(report.totals.damage) == "50%", "Two Firstlights share an average, independent of Overcharge")
	expect(report._boost_text(report.totals.pulse) == "—", "Frostbell has no boost percentage")
	pickups.bonuses[pickups.Kind.TWIN] = 5.0
	pickups.twin = second.position
	second._process(0.25)
	expect(second.performance.boost_seconds == 0.25, "Twin Flame counts outside lantern range")
	second.afterglow = 1.0
	second._process(0.25)
	pickups.bonuses.erase(pickups.Kind.TWIN)
	second._process(0.5)
	expect(second.performance.boost_seconds == 1.0, "Twin Flame and Afterglow count only once when overlapping")
	report.present({"defense":scene.defense, "duration":0.0})
	expect(report._boost_text(report.totals.damage) == "—", "An instant exit has no measurable uptime")
	pickups.reset()
	second.reset_attack()


func check_twin(scene, first, second, pulse) -> void:
	var lamp = scene.lantern
	var pickups = scene.pickups
	var third = scene.SNIPER_TURRET_SCENE.instantiate()
	scene.add_child(third)
	third.pickups = pickups
	lamp.position = Vector2(100, 300)
	first.position = Vector2(260, 300)
	pulse.position = Vector2(260, 380)
	# The far pair can only share a boost if the flame aims between them.
	second.position = Vector2(640, 210)
	third.position = Vector2(640, 390)
	pickups.kind = pickups.Kind.TWIN
	pickups.pickup_position = lamp.position
	pickups.active = true
	pickups._collect()
	for i in 8:
		pickups._process(0.25)
	for tower in [first, second, third]:
		tower._advance_cooldown(0.0)
	expect(second.ghost_boost and third.ghost_boost and not first.boosted, "Twin prefers two distant towers over a nearby tower and Frostbell")
	var spot: Vector2 = pickups.twin
	pickups._process(0.25)
	expect(pickups.twin == spot, "Twin holds a spot that already covers the most towers")
	lamp.position = Vector2(640, 300)
	first.afterglow = 1.0
	pickups._process(0.25)
	expect(pickups.twin == spot, "Twin waits when the lantern and Afterglow cover every tower")
	first._advance_cooldown(1.0)
	pickups._process(0.25)
	expect(pickups.twin.x < spot.x, "Twin switches groups as soon as another tower needs a boost")
	pickups._process(1.0)
	first._advance_cooldown(0.0)
	second._advance_cooldown(0.0)
	expect(first.ghost_boost and second.boosted and not second.ghost_boost, "Twin complements the lantern without stacking")


func check_cadence(scene, turret) -> void:
	scene.lantern.position = turret.position
	scene.fire_rate_level = 5
	scene.proximity_level = 5
	scene.specialist_levels.quickfire = 5
	scene.configure_turret(turret)
	var enemy = scene.encounters.ENEMY_SCENE.instantiate()
	enemy.position = turret.position + Vector2(40, 0)
	enemy.max_health = 1000.0
	scene.add_child(enemy)
	for fps in [60, 200]:
		for overcharge in [false, true]:
			scene.pickups.reset()
			turret.reset_attack()
			enemy.health = enemy.max_health
			if overcharge:
				scene.pickups.grant_overcharge()
			var seconds := 8 if overcharge else 60
			for frame in fps * seconds:
				turret._attack(1.0 / fps)
				if overcharge:
					scene.pickups._update_bonuses(1.0 / fps)
			var shots: float = (enemy.max_health - enemy.health) / scene.proximity_multiplier()
			expect(shots == (60 if overcharge else 225), "Quickfire keeps its boosted cadence at %d FPS" % fps)
