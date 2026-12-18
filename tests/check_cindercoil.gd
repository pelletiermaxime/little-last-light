extends "res://tests/playtest_cindercoil.gd"


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	await _launch()
	var lamp = game.lantern
	await process_frame
	assert(waiting and coil.pet.eyes == 0 and lamp.elapsed == 0)
	_zoom()
	assert(camera.zoom.x == 2)
	_zoom()
	_start()
	while lamp.elapsed < 2.2:
		await process_frame
	assert(coil.boosted and coil.pet.charge > 0.58 and coil.pet.eyes == 0)
	while lamp.elapsed < 4.95:
		await process_frame
	assert(coil.pet.head.length() > 120 and coil.pet.eyes == 1)
	assert(coil.performance.damage > 0 and coil.trail.points.size() > 10)
	var wake := coil.trail
	var hit: float = coil.performance.damage
	var head := coil.pet.head
	paused = true
	await process_frame
	await process_frame
	assert(coil.pet.head == head)
	paused = false
	while lamp.elapsed < 6.5:
		await process_frame
	assert(coil.performance.damage > hit and coil.pet.head.length() < 20)
	assert(is_instance_valid(wake) and not wake.points.is_empty())
	game.damage_taken_factor = 1.0
	lamp.position = wake.points.back()
	await process_frame
	assert(lamp.health == lamp.max_health)
	lamp.position = coil.position + Vector2(0, 200)
	var before := coil.cooldown
	while lamp.elapsed < 7:
		await process_frame
	assert(not coil.boosted and abs(before - coil.cooldown - 0.5) < 0.1)
	while lamp.elapsed < 8.5:
		await process_frame
	assert(not is_instance_valid(wake))
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_F5
	_input(key)
	await process_frame
	assert(waiting and get_node_count_in_group("hazards") == 0 and coil.flight == 0)
	assert(coil.performance.damage == 0 and coil.pet.charge == 0)
	_check_ignition()
	print("PASS: Cindercoil charge, boost, sweep, pause, ignition, return and restart")
	quit()


func _check_ignition() -> void:
	var fire := COIL.Wake.new()
	fire.tower = coil
	fire.dps = 2.0
	game.add_child(fire)
	_spawn(Vector2(100, 100), Vector2.RIGHT, false)
	var enemy = get_first_node_in_group("enemies")
	fire.leave(enemy.position)
	fire._burn(0.1, 0)
	enemy.position.x += 100
	for i in 5:
		fire._burn(0.1, 0)
	assert(is_equal_approx(enemy.health, 4.8))
	# Crossing again refreshes the timer without doubling the damage.
	enemy.position.x -= 100
	fire._burn(0.1, 0)
	fire.points.clear()
	fire.born.clear()
	fire.finished = true
	for i in 10:
		fire._burn(0.1, 0)
	assert(is_equal_approx(enemy.health, 2.6) and fire.burning.is_empty())
	fire._burn(0.1, 0)
	assert(fire.is_queued_for_deletion() and is_equal_approx(coil.performance.damage, 3.4))
