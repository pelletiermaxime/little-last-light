extends "res://tests/playtest_grove.gd"

# godot --windowed --resolution 1280x720 --script tests/playtest_sunspire.gd
const SPIRE := preload("res://turrets/sunspire.gd")
var spires: Array[SPIRE] = []
var bell: Node2D
var trio := false
var upgraded := false
var frost := false
var camera := Camera2D.new()
var hint := Label.new()
var giants := 0
var hunter: Node2D
var meter := Label.new()


func _showcase_defense() -> void:
	get_first_node_in_group("turrets").free()
	game.damage_level = 5
	game.fire_rate_level = 1
	game.damage_taken_factor = 0.0
	game.unlocked_towers.append("sunspire")
	for level in game.slow_levels:
		game.slow_levels[level] = 3
	var center: Vector2 = game.get_arena_rect().get_center()
	for offset in [Vector2(30, 78), Vector2(-70, 41), Vector2(-58, -60)]:
		var spire: SPIRE = game.turret_scene("sunspire").instantiate()
		game.configure_turret(spire)
		spire.position = center + offset
		game.add_child(spire)
		spires.append(spire)
	bell = game.turret_scene("pulse").instantiate()
	bell.position = center + Vector2(66, -56)
	game.configure_turret(bell)
	game.add_child(bell)
	game.add_child(camera)
	camera.position = center


func _title_card(hud: CanvasLayer) -> void:
	super._title_card(hud)
	hud.earnings.hide()
	hud.health_group.hide()
	meter.position = Vector2(20, 24)
	meter.add_theme_font_size_override("font_size", 16)
	meter.add_theme_color_override("font_color", Color("#ffe3ae"))
	meter.add_theme_constant_override("outline_size", 5)
	hud.scroll.add_child(meter)
	root.title = "Little Last Light   ·   Sunspire   ·   F5 to restart"
	title.get_child(0).text = "S U N S P I R E"
	title.get_child(1).text = "Solar Lance   ·   Ashen Grove"
	title.get_child(2).text = "Stay close to concentrate the beam faster. Your lantern is safe."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 15)
	hint.add_theme_color_override("font_color", Color("#ffda9d"))
	hint.add_theme_color_override("font_outline_color", Color("#120d16"))
	hint.add_theme_constant_override("outline_size", 5)
	hud.add_child(hint)
	hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	hint.offset_top = 51


func _begin() -> void:
	super._begin()
	game.lantern.set_brightness(0)
	next_giant = 0.25
	next_pack = 12.5
	next_tunnel = 16
	giants = 0
	_update_defense()


func _start() -> void:
	super._start()
	heat.set_process(false)


func _update_defense() -> void:
	for spire in spires:
		spire.visible = trio or spire == spires.front()
		spire.set_process(spire.visible)
		if not spire.visible or waiting:
			spire.reset_attack()
	bell.visible = frost
	bell.set_process(frost)
	if not frost:
		bell.reset_attack()
	hint.text = "T  ·  %d Sunspire%s      U  ·  %s      F  ·  Frostbell %s      Z  ·  Zoom      F5  ·  Restart" % [
		3 if trio else 1, "s" if trio else "", "Max" if upgraded else "Base", "on" if frost else "off"]


func _input(event: InputEvent) -> void:
	if not paused and game.lantern.running and event.is_pressed() and not event.is_echo():
		var key := KEY_NONE
		if event is InputEventKey:
			key = event.keycode
		elif event is InputEventJoypadButton:
			key = {JOY_BUTTON_X: KEY_T, JOY_BUTTON_Y: KEY_F, JOY_BUTTON_LEFT_SHOULDER: KEY_U, JOY_BUTTON_RIGHT_SHOULDER: KEY_Z}.get(event.button_index, KEY_NONE)
		match key:
			KEY_T: trio = not trio
			KEY_U:
				upgraded = not upgraded
				for kind in game.sun_levels:
					game.sun_levels[kind] = 5 if upgraded else 0
				for spire in spires:
					game.configure_turret(spire)
					spire.retained = 0
			KEY_F: frost = not frost
			KEY_Z: camera.zoom = Vector2.ONE * (1.0 if camera.zoom.x > 1 else 2.0)
		if key in [KEY_T, KEY_U, KEY_F, KEY_Z]:
			_update_defense()
			root.set_input_as_handled()
			return
	super._input(event)


func _advance() -> void:
	if game.phase == game.Phase.PREPARATION:
		_begin()
	if not game.lantern.running:
		title.hide()
		hint.hide()
		for spire in spires:
			if spire.is_processing():
				spire.reset_attack()
				spire.set_process(false)
		return
	hint.show()
	var strongest := spires[0]
	for spire in spires:
		if spire.focus > strongest.focus:
			strongest = spire
	meter.text = "Solar Lance   ·   %d%%" % int(100 * strongest.focus)
	if strongest.boosted:
		meter.text += "\n×%.1f focus speed" % game.proximity_multiplier()
	if paused or waiting:
		return
	var t: float = game.lantern.elapsed
	var center: Vector2 = game.get_arena_rect().get_center()
	if t >= next_giant:
		var offset: Vector2 = [Vector2(213, -52), Vector2(-211, -30), Vector2(236, 56), Vector2(-146, -202)][giants % 4]
		if get_node_count_in_group("enemies") < 16:
			_giant(center + offset)
			giants += 1
		next_giant = t + (5.0 if trio else 9.0)
	if t >= next_pack:
		var dir := Vector2.from_angle(wave * 2.4 + 0.6)
		for i in 4:
			var point := center + dir * 325 + dir.orthogonal() * (i - 1.5) * 66
			_spawn(point, point.direction_to(game.lantern.position), false)
		next_pack = t + 4.5
		wave += 1
	if t >= next_tunnel:
		if not is_instance_valid(hunter):
			hunter = _dig(center + Vector2(330, -126))
		next_tunnel = t + 17
	# Let small enemies run through without piling up on an invulnerable lantern.
	for enemy in get_nodes_in_group("enemies"):
		if enemy is CINDER and enemy.position.distance_to(game.lantern.position) <= enemy.contact_distance + 1:
			enemy.queue_free()


func _capture() -> void:
	for frame in 8:
		await RenderingServer.frame_post_draw
	_shot("ready")
	_start()
	camera.zoom = Vector2.ONE * 2
	for moment in [1.6, 3.8, 6.2, 9.0, 12.9, 16.9, 20.5]:
		while game.lantern.elapsed < moment:
			await RenderingServer.frame_post_draw
		_shot(str(moment))
		print("Focus ", spires[0].focus, " target ", spires[0].lock)
		if moment == 9.0:
			trio = true
			frost = true
			_update_defense()
		if moment == 16.9:
			camera.zoom = Vector2.ONE
	quit()
