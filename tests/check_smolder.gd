extends "res://tests/playtest_smolder.gd"


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	await _launch()
	var lamp = game.lantern
	var hud = game.get_node("GameHUD")
	assert(waiting and lamp.elapsed == 0 and lamp.brightness == 0)
	assert(get_node_count_in_group("turrets") == (8 if chaos else 4))
	_start()
	_advance()
	assert(hud.boss_card.visible and hud.boss_text.text == boss.boss_title())
	boss.take_damage(100)
	assert(boss.health == boss.max_health)
	boss._process(boss.ARRIVAL)
	boss._plan()
	var first := boss.route.duplicate()
	var opening := first[0].distance_to(first[-1])
	lamp.position.x -= 70
	boss._process(boss.WINDUP * 0.9)
	assert(boss.route == first and boss.state == SMOLDER.State.COIL)
	boss._process(boss.WINDUP * 0.11)
	assert(boss.state == SMOLDER.State.SWEEP)
	boss.apply_slow(0.5, 1.0)
	assert(boss.slow_factor > 0.5 and boss.slow_factor < 1.0)
	for i in 240:
		boss._process(1.0 / 60)
		if boss.state == SMOLDER.State.HUNT:
			break
	assert(boss.position.is_equal_approx(first[-1]))
	var fire := boss.trail
	var width := fire.radius(2)
	assert(fire.points.size() > 40 and width > fire.radius(0.1))
	boss.take_damage(boss.health * 0.5)
	boss._plan()
	assert(boss.rage and boss.spin == 1 and fire.radius(2) > width)
	assert(boss.route[0].distance_to(boss.route[-1]) < opening)
	hud.refresh()
	assert(hud.boss_bar.tint == boss.boss_color())
	fire.leave(lamp.position)
	fire.leave(lamp.position + Vector2.RIGHT * 60)
	fire.leave(lamp.position)
	var hp: float = lamp.health
	fire._process(0.5)
	assert(is_equal_approx(lamp.health, hp - fire.DPS * 0.5))
	boss.take_damage(boss.health)
	fire._process(0.25)
	hud.refresh()
	assert(is_equal_approx(lamp.health, hp - fire.DPS * 0.5))
	assert(hud.boss_text.text == boss.boss_title() + " DEFEATED")
	assert(end_at < INF and not boss.is_in_group("enemies"))
	var restart := InputEventKey.new()
	restart.keycode = KEY_F5
	restart.pressed = true
	_input(restart)
	await process_frame
	assert(waiting and not boss and get_node_count_in_group("hazards") == 0)
	assert(lamp.health == 100 and lamp.elapsed == 0)
	# The smaller defense needs extra damage. Keep the swarm alive long
	# enough for all three enemy types to appear together in chaos mode.
	game.damage_level = 3 if chaos else 4
	game.fire_rate_level = 4
	for turret in get_nodes_in_group("turrets"):
		game.configure_turret(turret)
	_start()
	var full_swarm := false
	while lamp.running and lamp.elapsed < 70 and end_at == INF:
		_orbit_for_capture()
		await process_frame
		if chaos and not full_swarm:
			var types := get_nodes_in_group("enemies").map(func(enemy): return enemy.get_script())
			full_swarm = SMOLDER in types and CINDER in types and GIANT in types and TUNNEL.BURROWER in types
	assert(not chaos or full_swarm)
	print("Smolder encounter ended at ", lamp.elapsed, "s with ", lamp.health, " HP")
	assert(end_at < INF and lamp.health > 0)
	for frame in 600:
		if waiting:
			break
		await process_frame
	assert(waiting and not boss and get_node_count_in_group("hazards") == 0)
	assert(get_node_count_in_group("enemies") == 0)
	print("PASS: Smolder arrival, fixed sweep, gap, rage, non-stacking burns, defeat and replay")
	quit()
