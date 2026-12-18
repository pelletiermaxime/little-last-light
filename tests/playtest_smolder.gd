extends "res://tests/playtest_grove.gd"

# godot --windowed --script tests/playtest_smolder.gd
# Add -- --chaos to fight the boss alongside the Grove waves.
const SMOLDER := preload("res://ashen/smolder.gd")
var chaos := OS.get_cmdline_user_args().has("--chaos")
var boss: SMOLDER
var end_at := INF


func _title_card(hud: CanvasLayer) -> void:
	super._title_card(hud)
	root.title = "Little Last Light   ·   The Smoldering One   ·   F5 to restart"
	title.get_child(1).text = "The Smoldering One"
	title.get_child(2).text = "Leave yourself a way through the fire."
	if chaos:
		title.get_child(1).text = "The Smoldering One   ·   Full swarm"
		title.get_child(2).text = "Watch the claws. Dodge the hammer. Find the gap."


func _showcase_defense() -> void:
	super._showcase_defense()
	game.damage_level = 3
	game.fire_rate_level = 2
	for turret in get_nodes_in_group("turrets"):
		game.configure_turret(turret)
	if chaos:
		var build = game.get_node("BuildController")
		var center: Vector2 = game.get_arena_rect().get_center()
		for i in 4:
			build.begin_placement(["damage", "ember", "damage", "sniper"][i])
			if not build.try_place(center + Vector2.from_angle(deg_to_rad(57 + i * 90)) * 150):
				push_error("Cannot place the swarm defense")
				quit(1)
				return


func _begin() -> void:
	super._begin()
	game.lantern.set_brightness(0)
	boss = null
	end_at = INF
	if chaos:
		next_pack = 0.7
		next_giant = 3.3
		next_tunnel = 5.5
		wave = 2


func _advance() -> void:
	if game.phase == game.Phase.PREPARATION:
		_begin()
	if paused or waiting or game.phase != game.Phase.RUNNING:
		return
	if game.lantern.elapsed >= end_at:
		game.end_run(true)
		game.continue_to_preparation()
		return
	if chaos and end_at == INF:
		super._advance()
	if not is_instance_valid(boss) and end_at == INF:
		var arena: Rect2 = game.get_arena_rect()
		boss = SMOLDER.new()
		boss.position = arena.get_center() + Vector2(minf(arena.size.x * 0.32, 355), -80)
		boss.target = game.lantern
		boss.defeated.connect(_defeated)
		game.add_child(boss)
		game.get_node("GameHUD").refresh()


func _defeated() -> void:
	end_at = game.lantern.elapsed + 3.2
	if chaos:
		# Leave the boss collapse and cooling trail visible during the victory beat.
		heat.set_process(false)
		heat.hide()
		for group in ["enemies", "hazards"]:
			for node in get_nodes_in_group(group):
				if node != boss and node != boss.trail:
					node.process_mode = Node.PROCESS_MODE_DISABLED
					node.queue_free()


func _orbit_for_capture() -> void:
	var lamp = game.lantern
	if lamp.elapsed > (6.7 if chaos else 9.2):
		var center: Vector2 = game.get_arena_rect().get_center()
		var aim := center + Vector2.from_angle(lamp.elapsed * 1.65) * 145
		lamp.touch_direction = lamp.position.direction_to(aim)


func _capture() -> void:
	for i in 6:
		await RenderingServer.frame_post_draw
	_start()
	for instant in [2.6, 5.8, 7.9, 9.2, 16.5, 24.5, 30.0, 35.5, 43.0, 44.7, 46.0]:
		while game.lantern.running and game.lantern.elapsed < instant and not waiting:
			_orbit_for_capture()
			await RenderingServer.frame_post_draw
		if waiting or not game.lantern.running:
			break
		_shot(str(instant))
	quit()
