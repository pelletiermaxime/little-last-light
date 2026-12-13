extends SceneTree


func _initialize() -> void:
	call_deferred("check")


func check() -> void:
	var scene = load("res://main.tscn").instantiate()
	var display = root.get_node("DisplaySettings")
	display.quality = display.Quality.HIGH
	display.reduce_effects = false
	var path := "user://lll-boss-test-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	scene.save_path = path
	root.add_child(scene)
	scene.start_run()
	scene.set_process(false)
	scene.lantern.set_process(false)
	scene._set_turrets_active(false)
	var hud = scene.get_node("GameHUD")
	hud.set_process(false)
	scene.lantern.elapsed = scene.encounters.BOSS_TIME - 0.1
	scene._process(0.01)
	assert(get_nodes_in_group("bosses").is_empty())
	scene.lantern.elapsed = scene.encounters.BOSS_TIME
	scene._process(0.01)
	assert(get_nodes_in_group("bosses").size() == 1)
	var boss = get_nodes_in_group("bosses")[0]
	hud.refresh()
	assert(hud.boss_card.visible and not hud.boss_status.visible, "Arrival keeps its warning card")
	await process_frame
	assert(hud.boss_card.size.y <= 80, "The arrival card fits its warning text")
	boss.set_process(false)
	boss.trail.set_process(false)
	assert(boss.health == 700 and boss.speed == 78 and boss.contact_distance == 44)
	scene._process(0.01)
	assert(get_nodes_in_group("bosses").size() == 1)
	var start: Vector2 = boss.position
	boss._process(2.9)
	assert(boss.position == start and boss.trail.puddles.is_empty())
	assert(boss.body == boss.water and is_equal_approx(boss.water.clock, 2.9), "Water rises during the stationary arrival")
	boss._process(1.1)
	assert(boss.position.distance_to(start) > 60 and boss.trail.puddles.size() >= 2)
	assert(is_equal_approx(boss.water.clock, 4.0) and boss.water.fury == 0.0)
	assert(is_equal_approx(boss.trail.puddles[0].point.distance_to(start), 24.0), "First drop uses original spacing")
	hud.refresh()
	await process_frame
	assert(not hud.boss_card.visible and hud.boss_status.visible and hud.boss_bar.visible, "Combat replaces the card with an unboxed health display")
	assert(hud.boss_status.size.y <= 54 and hud.boss_text.text == "THE DRENCHER")
	assert(hud.boss_hp.text == "700 / 700" and hud.boss_bar.tint == hud.boss_bar.DRENCHER)
	hud._process(0.31)
	assert(hud.boss_bar.fill > 0.0 and hud.boss_bar.fill < 1.0)
	hud._process(0.4)
	assert(hud.boss_bar.fill == 1.0)
	# Test water timing without incidental movement/contact.
	var trail = boss.trail
	trail.puddles.clear()
	trail.leave_puddle(scene.lantern.position)
	trail.leave_puddle(scene.lantern.position)
	var hp: float = scene.lantern.health
	trail._process(0.6)
	assert(scene.lantern.health == hp)
	trail._process(0.5)
	assert(is_equal_approx(scene.lantern.health, hp - 4), "Overlap does not multiply water damage")
	scene.lantern.position += Vector2(200, 0)
	trail._process(8)
	assert(trail.puddles.is_empty())
	# Large body uses the same swept contact calculation with its own radius.
	boss.position = scene.lantern.position + Vector2(100, 0)
	boss.heading = Vector2.LEFT
	boss._process(1.0)
	assert(is_equal_approx(boss.position.distance_to(scene.lantern.position), 44))
	# Existing turrets can acquire the boss as a regular enemy.
	for enemy in get_nodes_in_group("enemies"):
		if enemy != boss:
			enemy.remove_from_group("enemies")
			enemy.queue_free()
	var turret = scene.get_node("Turret")
	turret.position = boss.position + Vector2(60, 0)
	turret._process(0.01)
	assert(is_equal_approx(boss.health, 698.5))
	assert(boss.water.ripple == 1.0, "A hit sends a ripple through the wave")
	hud.refresh()
	assert(hud.boss_hp.text == "699 / 700" and hud.boss_bar.trail > hud.boss_bar.fraction)
	hud._process(0.3)
	assert(hud.boss_bar.trail == hud.boss_bar.fraction)
	scene.get_node("PauseScreen").pause()
	var age: float = trail.puddles[0].age
	var clock: float = boss.water.clock
	boss.set_process(true)
	trail.set_process(true)
	await process_frame
	await process_frame
	assert(trail.puddles[0].age == age)
	assert(boss.water.clock == clock and boss.water.ripple == 1.0, "Pause freezes water and hit reaction")
	scene.get_node("PauseScreen").resume()
	boss.set_process(false)
	trail.set_process(false)
	boss.take_damage(580)
	boss._process(0.4)
	assert(boss.water.fury > 0.5 and boss.water.ripple == 0.0, "Wounded current quickens and the impact fades")
	assert(boss.speed == 78 and boss.contact_distance == 44)
	boss.take_damage(1000)
	assert(trail.is_queued_for_deletion())
	await process_frame
	scene._process(0.01)
	assert(get_nodes_in_group("bosses").is_empty() and scene.encounters.boss_spawned)
	hud.refresh()
	assert(hud.boss_status.visible and not hud.boss_card.visible and hud.boss_bar.fraction == 0.0)
	assert(hud.boss_hp.text == "0 / 700")
	assert(hud.boss_text.text == "THE DRENCHER DEFEATED")
	hud._process(2.5)
	assert(not hud.boss_bar.visible and not hud.boss_hp.visible, "Health fades before victory text")
	assert(hud.boss_status.visible and is_equal_approx(hud.boss_text.modulate.a, 0.5), "Victory fades during its final second")
	hud._process(0.6)
	hud.refresh()
	assert(not hud.boss_status.visible and not hud.boss_card.visible, "Victory disappears even though boss_spawned remains true")
	hud._process(5.0)
	assert(not hud.boss_status.visible, "Refreshes do not restart the victory message")
	scene.end_run()
	scene.continue_to_preparation()
	scene.start_run()
	assert(not scene.encounters.boss_spawned)
	hud.refresh()
	assert(not hud.boss_status.visible and hud.boss_victory_remaining == 0.0, "New runs clear victory state")
	scene.lantern.elapsed = scene.encounters.BOSS_TIME
	scene._process(0.01)
	assert(get_nodes_in_group("bosses").size() == 1)
	hud.refresh()
	assert(hud.boss_card.visible, "A new boss shows its arrival warning again")
	display.reduce_effects = true
	display.changed.emit()
	boss = get_first_node_in_group("bosses")
	clock = boss.water.clock
	boss._process(3.1)
	boss.take_damage(175)
	assert(not boss.water.animated and boss.water.clock == clock and boss.water.ripple == 0.0)
	hud.refresh()
	assert(hud.boss_bar.fill == 1.0 and hud.boss_bar.trail == 0.75, "Reduced effects show current HP immediately")
	display.reduce_effects = false
	display.changed.emit()
	scene.get_node("PauseScreen").pause()
	scene.get_node("PauseScreen").end_run()
	assert(not paused and get_nodes_in_group("bosses").is_empty() and get_nodes_in_group("hazards").is_empty())
	hud.refresh()
	assert(hud.boss_victory_remaining == 0.0 and not hud.boss_status.visible, "Ending a run does not announce a boss victory")
	var achievements_path: String = scene.achievements.path
	scene.free()
	DirAccess.remove_absolute(achievements_path)
	DirAccess.remove_absolute(path)
	print("PASS: timed boss, arrival, trail, damage, expiry, large contact, turret hits, pause, death and restart")
	quit()
