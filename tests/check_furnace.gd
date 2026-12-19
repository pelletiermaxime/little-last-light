extends "res://tests/playtest_furnace.gd"


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	await _launch()
	var lamp = game.lantern
	var hud = game.get_node("GameHUD")
	assert(waiting and lamp.elapsed == 0 and lamp.brightness == 0)
	for step in 5:
		var right := InputEventAction.new()
		right.action = "ui_right"
		right.pressed = true
		_input(right)
	assert(lamp.move_speed == 275)
	for step in 5:
		var left := InputEventAction.new()
		left.action = "ui_left"
		left.pressed = true
		_input(left)
	assert(lamp.move_speed == 220)
	_start()
	_advance()
	assert(hud.boss_card.visible and hud.boss_text.text == "THE FURNACE")
	assert(boss.health == 3200 and boss.max_health == 3200)
	boss.take_damage(50)
	assert(boss.health == boss.max_health)
	boss._process(FURNACE.ARRIVAL)
	boss._process(FURNACE.INHALE)
	var hp: float = lamp.health
	lamp.position = boss.position + Vector2.from_angle(boss.gap_angle) * 160
	boss._process(0.4)
	assert(lamp.health == hp)
	boss._enter(FURNACE.Phase.RELEASE)
	lamp.position = boss.position + Vector2.from_angle(boss.gap_angle + 1) * 160
	for i in 30:
		boss._process(1.0 / 60)
	assert(lamp.health == hp - 10)
	boss._enter(FURNACE.Phase.AIM)
	lamp.position = boss.position + Vector2.LEFT * 125
	boss._process(FURNACE.TRACK)
	lamp.position.y += 80
	boss._process(FURNACE.LOCK)
	assert(boss.beam_radius() == 12.0)
	boss._process(0.45)
	assert(boss.aim.is_equal_approx(Vector2.LEFT) and lamp.health == hp - 10)
	lamp.position.y -= 80
	boss._process(0.1)
	assert(lamp.health < hp - 10)
	assert(lamp.damage_taken.sources.furnace.attacks.Breath == 10)
	assert(lamp.damage_taken.sources.furnace.attacks.Lance > 0)
	assert(is_equal_approx(absf(rad_to_deg(Vector2.LEFT.angle_to(boss.aim))), 1.0))
	boss.take_damage(boss.max_health * 0.5)
	assert(boss.rage)
	var previous := boss.position
	boss._enter(FURNACE.Phase.ROOTS)
	assert(not boss.is_in_group("enemies") and boss.is_in_group("hazards"))
	boss._process(FURNACE.TRAVEL)
	assert(boss.is_in_group("enemies") and not boss.is_in_group("hazards"))
	assert(boss.position.distance_to(previous) > 140 and boss.double_wave)
	boss._process(FURNACE.INHALE)
	boss._process(FURNACE.SECOND + 0.1)
	assert(boss.wave_radius(0) > 450 and boss.wave_radius(1) > 62)
	for distance in [150, 500, 800]:
		var travel: float = (distance - 62.0) / FURNACE.WAVE_SPEED
		var shift := absf(boss.opening(0, travel) - boss.opening(1, travel))
		assert(is_equal_approx(rad_to_deg(shift), 35))
		# From the middle of the first gap, leave 250 ms to react and 4 degrees of clearance.
		assert((shift - FURNACE.GAP + deg_to_rad(4)) * distance < (FURNACE.SECOND - 0.25) * lamp.move_speed)
	boss._enter(FURNACE.Phase.AIM)
	boss._process(FURNACE.TRACK)
	boss._process(FURNACE.LOCK)
	var direction := boss.aim
	boss._process(0.9)
	assert(is_equal_approx(absf(rad_to_deg(direction.angle_to(boss.aim))), 14.4))
	boss.take_damage(boss.health)
	hud.refresh()
	assert(hud.boss_text.text == "THE FURNACE DEFEATED" and end_at < INF)
	var restart := InputEventKey.new()
	restart.keycode = KEY_F5
	restart.pressed = true
	_input(restart)
	await process_frame
	assert(waiting and not boss and lamp.health == 100 and get_node_count_in_group("hazards") == 0)
	print("PASS: Furnace wave openings, hits, locked aim, relocation, overheat, defeat and restart")
	quit()
