extends "res://tests/playtest_grove.gd"

# godot --windowed --script tests/playtest_cindercoil.gd
const COIL := preload("res://turrets/cindercoil.gd")
var coil: COIL
var camera := Camera2D.new()


func _showcase_defense() -> void:
	get_first_node_in_group("turrets").free()
	game.health_level = 5
	game.damage_level = 2
	game.proximity_level = 2
	game.configure_lantern()
	# Let the player watch successive attacks without having to kite.
	game.damage_taken_factor = 0.0
	game.unlocked_towers.append("cindercoil")
	coil = game.turret_scene("cindercoil").instantiate()
	game.configure_turret(coil)
	coil.position = game.get_arena_rect().get_center() - Vector2(78, 0)
	game.add_child(coil)
	game.add_child(camera)
	camera.position = game.get_arena_rect().get_center()


func _title_card(hud: CanvasLayer) -> void:
	super._title_card(hud)
	root.title = "Little Last Light   ·   Cindercoil   ·   Z for close-up   ·   F5 to restart"
	title.get_child(1).text = "Cindercoil   ·   Ignition"
	title.get_child(2).text = "Safe practice   ·   Stay close to boost   ·   Z for a closer look"


func _input(event: InputEvent) -> void:
	if not paused and event is InputEventKey and event.pressed and not event.is_echo() and event.keycode == KEY_Z:
		_zoom()
		return
	super._input(event)


func _zoom() -> void:
	camera.zoom = Vector2.ONE * (1.0 if camera.zoom.x > 1 else 2.0)
	camera.position = coil.position if camera.zoom.x > 1 else game.get_arena_rect().get_center()


func _begin() -> void:
	super._begin()
	game.lantern.set_brightness(0)
	coil.set_process(false)
	next_pack = 3.68


func _start() -> void:
	super._start()
	coil.set_process(true)


func _advance() -> void:
	if game.phase == game.Phase.PREPARATION:
		_begin()
	if paused or waiting or game.phase != game.Phase.RUNNING:
		return
	if game.lantern.elapsed >= DURATION:
		game.end_run(true)
		return
	for enemy in get_nodes_in_group("enemies"):
		if enemy.position.distance_to(game.lantern.position) <= enemy.contact_distance + 1:
			enemy.queue_free()
	if game.lantern.elapsed < next_pack:
		return
	var angle: float = [3.06, -0.16, 3.52, 0.41, 2.71, -0.56][wave % 6]
	var dir := Vector2.from_angle(angle)
	var center: Vector2 = game.get_arena_rect().get_center()
	for i in 8:
		var p := center + dir * (398 + floori(i / 4.0) * 108) + dir.orthogonal() * ((i % 4 - 1.5) * 96)
		_spawn(p, p.direction_to(game.lantern.position), false)
	wave += 1
	next_pack += COIL.WINDUP + COIL.FLIGHT + COIL.RELOAD / game.proximity_multiplier()


func _capture() -> void:
	_zoom()
	for i in 8:
		await RenderingServer.frame_post_draw
	_shot("perch")
	_start()
	for t in [4.8, 5.6, 6.0, 6.25, 6.55, 6.85, 7.15, 12.5]:
		while game.lantern.running and game.lantern.elapsed < t:
			await RenderingServer.frame_post_draw
		_shot(str(t))
		print("Hits ", coil.performance.hits, " damage ", coil.performance.damage)
	quit()
