extends "res://tests/playtest_grove.gd"

var failures := 0


func _initialize() -> void:
	_check.call_deferred()


func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)


func _key(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.physical_keycode = code
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	key = key.duplicate()
	key.pressed = false
	Input.parse_input_event(key)
	Input.flush_buffered_events()


func _check() -> void:
	await _launch()
	await process_frame
	var lamp = game.lantern
	_expect(waiting and lamp.elapsed == 0 and lamp.health == 100, "Wait for player")
	_expect(game.forests.unlocked("grove") and not game.forests.available("grove"), "Campaign stays locked")
	_expect(game.profile_path.begins_with("user://grove-demo-"), "Isolated profile")
	_expect(is_equal_approx(lamp.base_energy_rate(), 3.6), "High earns ×1.5")
	_expect(get_node_count_in_group("turrets") == 4, "Starter layout")
	_key(KEY_SPACE)
	_expect(not waiting and lamp.brightness == 2, "Space starts on High")
	next_pack = INF
	_key(KEY_ESCAPE)
	await process_frame
	_expect(paused and heat.charge == 0, "Pause freezes the ground")
	_key(KEY_ESCAPE)
	heat._process(4.5)
	_key(KEY_SPACE)
	heat._process(0.2)
	heat._process(0.7)
	_expect(lamp.brightness == 0 and lamp.health == 100 and heat.charge == 0, "Lowering the flame cancels a near eruption")
	lamp.set_brightness(2)
	heat._process(4.5)
	lamp.position.x += heat.RADIUS + 1
	heat._process(0.2)
	heat._process(0.7)
	_expect(lamp.health == 100 and heat.charge == 0, "Leaving the heated footprint is safe")
	heat._process(4.61)
	heat._process(0.5)
	_expect(lamp.health == 93 and heat.eruption, "One hit per eruption")
	_spawn(Vector2(130, 130), Vector2.RIGHT, false)
	var enemy = get_first_node_in_group("enemies")
	enemy.take_damage(10.0)
	enemy.take_damage(10.0)
	await process_frame
	var pair := get_nodes_in_group("enemies")
	_expect(pair.size() == 2, "A Cinder splits only once")
	for spark in pair:
		_expect(spark.fragment and spark.max_health < 6, "Fragments are weaker")
		spark.take_damage(10.0)
	await process_frame
	_expect(get_node_count_in_group("enemies") == 0, "Fragments never split")
	_key(KEY_F5)
	await process_frame
	_expect(waiting and lamp.health == 100 and lamp.elapsed == 0, "F5 resets the run")
	_start()
	lamp.set_brightness(0)
	while lamp.running and lamp.elapsed < DURATION + 1:
		await process_frame
	print("Holding Low, survived ", lamp.elapsed, "s, HP ", lamp.health)
	_expect(game.phase == game.Phase.RESULTS, "Trial reaches results")
	_key(KEY_F5)
	await process_frame
	_expect(waiting and lamp.running and lamp.health == 100, "Replay from results")
	_key(KEY_SPACE)
	var center: Vector2 = game.get_arena_rect().get_center()
	while lamp.running and lamp.elapsed < DURATION + 1:
		# Orbit the defenses using real movement and pursuit, including turns.
		var destination := center + Vector2.from_angle(lamp.elapsed * 1.62) * 116.0
		lamp.touch_direction = lamp.position.direction_to(destination)
		await process_frame
	print("Circling on High, survived ", lamp.elapsed, "s, HP ", lamp.health)
	_expect(game.phase == game.Phase.RESULTS, "Moving trial reaches results")
	_expect(is_equal_approx(game.last_run.energy, lamp.elapsed * 3.6), "Full High income while moving")
	print("Ashen Grove failures: ", failures)
	quit(1 if failures else 0)
