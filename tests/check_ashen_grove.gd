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
	if hammer:
		_check_hammer()
		print("Living Hammer failures: ", failures)
		quit(1 if failures else 0)
		return
	if practice:
		_expect(get_node_count_in_group("turrets") == 1 and waiting, "Practice starts with one tower")
		_start()
		game.lantern.elapsed = 0.5
		_advance()
		_expect(get_node_count_in_group("active_tunnels") == 1 and next_pack == INF and next_giant == INF, "Practice isolates Burrowers")
		quit(1 if failures else 0)
		return
	if arrival:
		_check_arrival()
		quit(1 if failures else 0)
		return
	var lamp = game.lantern
	_expect(waiting and lamp.elapsed == 0 and lamp.health == 100, "Wait for player")
	_expect(game.forests.unlocked("grove") and game.forests.available("grove"), "Campaign opens at the gate")
	_expect(game.profile_path.begins_with("user://grove-demo-"), "Isolated profile")
	_expect(is_equal_approx(lamp.base_energy_rate(), 3.6), "High earns ×1.5")
	_expect(get_node_count_in_group("turrets") == 4, "Starter layout")
	_key(KEY_SPACE)
	_expect(not waiting and lamp.brightness == 2, "Space starts on High")
	next_pack = INF
	next_tunnel = INF
	next_giant = INF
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
	await _check_giant()
	await _check_burrower()
	_key(KEY_F5)
	await process_frame
	_expect(waiting and lamp.health == 100 and lamp.elapsed == 0, "F5 resets the run")
	_expect(get_node_count_in_group("hazards") == 0 and get_node_count_in_group("enemies") == 0, "Restart removes underground threats")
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


func _check_arrival() -> void:
	_expect(waiting and game.lantern.health == 55, "Arrival waits with two health ranks")
	_expect(get_node_count_in_group("turrets") == 13 and game.pulse_unlocked(), "New ring and shared Deep Freeze")
	_expect(game.banked_energy == 463 and game.forests.tower_credit == 0, "Paid 2,370 from the arrival bank")
	_start()
	next_tunnel = INF
	next_giant = INF
	for phase in 3:
		next_pack = 12.0 + 30.0 * phase
		game.lantern.elapsed = next_pack
		_advance()
		_expect(is_equal_approx(next_pack - game.lantern.elapsed, [4.1, 1.9, 1.25][phase]), "Arrival pack cadence")


func _check_giant() -> void:
	var lamp = game.lantern
	var start: Vector2 = lamp.position + Vector2(175, 0)
	var giant = _giant(start)
	var tower = get_first_node_in_group("turrets")
	var burst = _giant(start)
	var before: float = tower.performance.damage
	for i in 3:
		tower._hit(giant, 4)
	tower._hit(burst, 12)
	_expect(giant.health == giant.max_health - 4.5, "Small hits lose damage individually")
	_expect(burst.health == burst.max_health - 9.5, "One heavy hit pierces more armor")
	_expect(tower.performance.damage == before + 14, "Tower stats count damage after armor")
	burst.free()
	var chip: float = giant.health
	giant.take_damage(1)
	_expect(is_equal_approx(giant.health, chip - 0.2), "Weak attacks still chip the shell")
	giant.take_damage(giant.health - 0.75 * giant.max_health + GIANT.ARMOR)
	_expect(giant.stage == 1, "The chest cracks at 75 percent")
	giant.take_damage(0.25 * giant.max_health + GIANT.ARMOR)
	_expect(giant.stage == 2, "Armor breaks at half health")
	giant.take_damage(0.25 * giant.max_health)
	_expect(giant.stage == 3 and giant.health == 0.25 * giant.max_health, "Exposed heart takes full damage")
	giant.apply_slow(0.5, 1.0)
	giant._process(0.5)
	_expect(is_equal_approx(start.distance_to(giant.position), giant.speed * 0.25), "Frostbell slows the Giant")
	giant.take_damage(999)
	giant.take_damage(999)
	await process_frame
	_expect(get_node_count_in_group("enemies") == 0, "No target remains after collapse")
	_expect(get_node_count_in_group("hazards") == 4, "One fracture per threshold and one collapse")


func _check_burrower() -> void:
	var lamp = game.lantern
	lamp.set_brightness(0)
	var center: Vector2 = game.get_arena_rect().get_center()
	var tower = get_first_node_in_group("turrets")
	for fps: int in [30, 60, 120]:
		var step := 1.0 / fps
		for dodge in [false, true]:
			lamp.position = center
			lamp.health = lamp.max_health
			var tunnel = _dig(center + Vector2(-200, 0))
			for frame in fps:
				if tunnel.phase != TUNNEL.Phase.DIGGING:
					break
				tunnel._process(step)
			_expect(tunnel.phase == TUNNEL.Phase.WARNING_UP and tunnel.mark == center, "Claws lock at the lantern")
			_expect(tower._find_target() == null, "No underground target")
			# Begin moving only after seeing the warning for 0.6 seconds.
			for frame in fps * 2:
				if tunnel.phase == TUNNEL.Phase.OPEN:
					break
				if dodge and frame >= fps * 0.6:
					lamp.touch_direction = Vector2.RIGHT
					lamp._physics_process(step)
				tunnel._process(step)
				if (frame + 1) * step < TUNNEL.WARNING - 0.0001:
					_expect(tunnel.phase != TUNNEL.Phase.OPEN, "Full warning at %d Hz" % fps)
			lamp.touch_direction = Vector2.ZERO
			_expect(tunnel.phase == TUNNEL.Phase.OPEN and tunnel.position == center, "Emergence stays at the lock point")
			var expected: float = lamp.max_health - (0 if dodge else TUNNEL.DAMAGE)
			tunnel._process(0.2)
			_expect(lamp.health == expected, "Single hit or clean dodge at %d Hz" % fps)
			var exposed = tower._find_target()
			_expect(exposed is TUNNEL.BURROWER, "Tower can target the exposed Burrower")
			if exposed:
				exposed._process(0.3)
				_expect(lamp.health == expected, "Recovery prevents immediate contact damage")
				if not dodge:
					_check_repeat(tunnel, exposed, step)
				exposed.free()
			tunnel.free()
	var pending = _dig(lamp.position + Vector2(45, 0))
	pending._process(0.05)
	_key(KEY_ESCAPE)
	await process_frame
	_expect(paused and pending.age == 0.0, "Pause freezes the locked warning")
	_key(KEY_ESCAPE)


func _check_repeat(tunnel, enemy, step: float) -> void:
	var lamp = game.lantern
	var center: Vector2 = lamp.position
	enemy.take_damage(8.0)
	_expect(enemy.chase >= 5.0 and enemy.chase <= 7.0, "Stagger chase durations")
	enemy.age = enemy.RECOVERY + enemy.chase - 0.5 * step
	var other = _dig(center)
	var second = _dig(center)
	enemy._process(step)
	_expect(enemy.digging == 0.0, "Two tunnels block a third dive")
	second.free()
	enemy._process(step)
	_expect(enemy.digging > 0 and enemy.is_in_group("enemies"), "Windup remains vulnerable")
	enemy.freeze_left = 1.0
	enemy._process(0.9)
	_expect(enemy.is_in_group("enemies") and enemy.digging <= step, "Frostbell interrupts the dig")
	enemy._process(0.11)
	for frame in ceili(0.7 / step):
		if not enemy.is_processing():
			break
		enemy._process(step)
	_expect(not enemy.visible and not enemy.is_in_group("enemies"), "Underground hunter cannot be targeted")
	_expect(get_node_count_in_group("active_tunnels") == 2, "Windup transfers its slot")
	other.free()
	lamp.position.x += lamp.move_speed * step
	tunnel._physics_process(step)
	tunnel._process(step)
	var lock: Vector2 = tunnel.mark
	_expect(lock.x > lamp.position.x + 100.0, "Repeat aims ahead of movement")
	lamp.position = center
	var before: float = lamp.health
	for frame in ceili(1.2 / step):
		tunnel._physics_process(step)
		tunnel._process(step)
		if (frame + 1) * step < TUNNEL.WARNING - 0.0001:
			_expect(tunnel.phase == TUNNEL.Phase.WARNING_UP, "Repeat gives a full warning")
	_expect(tunnel.mark == lock and lamp.health == before, "Reversing evades the locked strike")
	_expect(enemy.position == lock and enemy.visible and enemy.is_in_group("enemies"), "Same enemy resurfaces")
	_expect(enemy.health == 40 and enemy.age == 0 and enemy.digging == 0, "Health persists and recovery restarts")


func _check_hammer() -> void:
	_expect(waiting and get_node_count_in_group("turrets") == 0, "Duel waits without tower fire")
	_start()
	var lamp = game.lantern
	var center: Vector2 = game.get_arena_rect().get_center()
	var giant = _giant(center)
	giant.cooldown = 0.0
	giant._attack(0.01)
	_expect(giant.windup == GIANT.WINDUP, "Hammer lifts before the first hit")
	giant.freeze_left = 1.0
	giant._process(0.1)
	_expect(giant.windup == 0 and giant.paths.is_empty() and giant.cooldown > 0, "Freeze cancels the attack")
	giant.freeze_left = 0.0
	for stage in 4:
		giant.stage = stage
		giant.cooldown = 0
		giant.recoil = 0
		lamp.position = center + Vector2(275, 0)
		giant._attack(0.01)
		var locked: PackedVector2Array = giant.paths[0]
		_expect(giant.paths.size() == [1, 2, 2, 3][stage], "Armor changes the pattern")
		if stage == 1:
			_expect(giant.paths[1][0] == locked[16], "Spur starts on the main crack")
		lamp.position = center - Vector2(200, 0)
		giant._attack(GIANT.WINDUP - 0.01)
		_expect(get_node_count_in_group("hazards") == 0, "Full warning before impact")
		giant._attack(0.02)
		var slam = get_first_node_in_group("hazards")
		_expect(slam.paths[0] == locked, "Stepping aside cannot redirect the slam")
		var hp: float = lamp.health
		lamp.position = slam.position + locked[8]
		slam._process(0.1)
		_expect(lamp.health == hp, "Unreached ground is safe")
		slam._process(0.3)
		_expect(lamp.health == hp - GIANT.SLAM.DAMAGE, "Swept front hits even on a long frame")
		for path in slam.paths:
			lamp.position = slam.position + path[14]
			slam._process(0.5)
		_expect(lamp.health == hp - GIANT.SLAM.DAMAGE, "All branches share a single hit")
		slam.free()
	var scar := GIANT.SLAM.new()
	scar.position = center
	scar.paths = GIANT.SLAM.plan(Vector2.RIGHT, 0)
	game.add_child(scar)
	var before: float = lamp.health
	lamp.position = center + Vector2(0, 100)
	scar._process(1.3)
	lamp.position = center + scar.paths[0][5]
	scar._process(0.1)
	_expect(lamp.health == before, "Crossing a cooling scar is safe")
