extends "res://tests/playtest_grove.gd"

# godot --windowed --script tests/playtest_furnace.gd
const FURNACE := preload("res://ashen/furnace.gd")
var boss: FURNACE
var end_at := INF


func _title_card(hud: CanvasLayer) -> void:
	super._title_card(hud)
	root.title = "Little Last Light   ·   The Furnace   ·   F5 to restart"
	_speed_label()
	title.get_child(2).text = "Slip through the gaps. Dodge when the beam locks."


func _speed_label() -> void:
	title.get_child(1).text = "The Furnace   ·   ‹  Fleetfoot %d/5  ›   ·   %d px/s" % [game.fleetfoot_level, game.lantern.move_speed]


func _input(event: InputEvent) -> void:
	if waiting and not paused and event.is_pressed() and not event.is_echo():
		var step := int(event.is_action_pressed("ui_right")) - int(event.is_action_pressed("ui_left"))
		if step and not event is InputEventJoypadMotion:
			game.fleetfoot_level = clampi(game.fleetfoot_level + step, 0, game.MAX_UPGRADE_LEVEL)
			game.configure_lantern()
			_speed_label()
			root.set_input_as_handled()
			return
	super._input(event)


func _showcase_defense() -> void:
	super._showcase_defense()
	game.damage_level = 4
	game.fire_rate_level = 3
	for turret in get_nodes_in_group("turrets"):
		game.configure_turret(turret)


func _begin() -> void:
	super._begin()
	game.lantern.set_brightness(0)
	end_at = INF
	boss = null


func _advance() -> void:
	if game.phase == game.Phase.PREPARATION:
		_begin()
	if paused or waiting or game.phase != game.Phase.RUNNING:
		return
	if game.lantern.elapsed >= end_at:
		game.end_run(true)
		game.continue_to_preparation()
		return
	if not is_instance_valid(boss) and end_at == INF:
		var arena: Rect2 = game.get_arena_rect()
		boss = FURNACE.new()
		boss.position = arena.get_center() + Vector2(168, -65)
		boss.target = game.lantern
		boss.defeated.connect(_defeated)
		game.add_child(boss)
		game.get_node("GameHUD").refresh()


func _defeated() -> void:
	heat.set_process(false)
	heat.hide()
	end_at = game.lantern.elapsed + 3.1


func _capture() -> void:
	for i in 6:
		await RenderingServer.frame_post_draw
	_start()
	for instant in [2.8, 4.5, 5.6, 8.4, 10.9, 13.8, 16.9, 17.6, 18.6, 23.4]:
		while game.lantern.elapsed < instant and game.lantern.running and not waiting:
			if game.lantern.elapsed > 8.4:
				game.lantern.touch_direction = Vector2.from_angle(game.lantern.elapsed * 1.9)
			await RenderingServer.frame_post_draw
		_shot(str(instant))
		if instant == 10.9:
			boss.take_damage(maxf(0.0, boss.health - boss.max_health * 0.45))
	quit()
