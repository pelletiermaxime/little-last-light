extends SceneTree

# godot --windowed --script tests/playtest_grove.gd
# Add -- --arrival to play the 10k opening after buying a new defense.
# Add -- --burrower to practice dodging a persistent hunter with one starter.
# Add -- --hammer to dodge each Living Hammer pattern in turn.
# F5 resets the encounter. The campaign and leaderboard are never used.
const CINDER := preload("res://tests/ashen/cinder.gd")
const TUNNEL := preload("res://tests/ashen/tunnel.gd")
const GIANT := preload("res://tests/ashen/giant.gd")
const DURATION := 90.0
var game
var grove
var heat
var title: VBoxContainer
var arrival := OS.get_cmdline_user_args().has("--arrival")
var hammer := OS.get_cmdline_user_args().has("--hammer")
var duelist: GIANT
var advance_armor := false
var practice := OS.get_cmdline_user_args().has("--burrower")
var waiting := true
var next_pack := 0.0
var next_tunnel := 0.0
var next_giant := 0.0
var burrows := 0
var wave := 0
var capture := OS.get_environment("LLL_GROVE_CAPTURE")
var disposable_files: Array[String] = []


func _initialize() -> void:
	_launch.call_deferred()


func _launch() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	root.title = "Little Last Light   ·   Ashen Grove   ·   F5 to restart"
	game = load("res://main.tscn").instantiate()
	game.save_path = "user://grove-demo-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
	root.add_child(game)
	disposable_files.assign([game.save_path, game.achievements.path])
	current_scene = game
	await process_frame
	game.get_node("Diagnostics").hide()
	game.get_node("AchievementToasts").hide()
	game.clearing.hide()
	game.clearing.process_mode = Node.PROCESS_MODE_DISABLED
	# Replace the Woods encounter clock and its autosave, keeping normal combat.
	game.set_process(false)
	game.forests.lifetime = game.forests.REGIONS.grove.gate
	game.forests.current = "grove"
	if hammer:
		game.health_level = 5
		game.configure_lantern()
		get_first_node_in_group("turrets").free()
	elif arrival or practice:
		_arrival_defense()
	else:
		_showcase_defense()
	grove = preload("res://tests/ashen/grove.gd").new()
	game.add_child(grove)
	heat = preload("res://tests/ashen/fissure.gd").new()
	game.add_child(heat)
	var hud := game.get_node("GameHUD") as CanvasLayer
	hud.schedule_text.hide()
	hud.threat.hide()
	_title_card(hud)
	root.window_input.connect(_input)
	process_frame.connect(_advance)
	_begin()
	if capture:
		_capture()


func _arrival_defense() -> void:
	# Veteran seed 71100 crossed 10k with 2,833 energy left after Woods investments.
	game.forests.lifetime = 11983
	game.health_level = 2
	game.damage_level = 3
	game.energy_level = 3
	game.proximity_level = 2
	game.fire_rate_level = 2
	game.splash_level = 3
	for key in game.slow_levels:
		game.slow_levels[key] = 3
	game.configure_lantern()
	game.configure_turret(get_first_node_in_group("turrets"))
	game.banked_energy = 2833
	if practice:
		return
	var build = game.get_node("BuildController")
	var points := preload("res://tests/balance_bot.gd").positions("rings", game.get_arena_rect().get_center(), 0)
	for i in 12:
		build.begin_placement(["damage", "ember", "sniper", "pulse"][i % 4])
		if not build.try_place(points[i]):
			push_error("Cannot place the arrival defense")
			quit(1)
			return


func _showcase_defense() -> void:
	game.health_level = 5
	game.damage_level = 2
	game.proximity_level = 2
	game.fire_rate_level = 1
	game.splash_level = 2
	game.configure_lantern()
	game.banked_energy = 10000
	var center: Vector2 = game.get_arena_rect().get_center()
	var starter = get_first_node_in_group("turrets")
	starter.position = center + Vector2(-83, 18)
	game.configure_turret(starter)
	var build = game.get_node("BuildController")
	var layout := {"ember": Vector2(81, 29), "sniper": Vector2(13, -85), "pulse": Vector2(-19, 84)}
	for kind in layout:
		build.begin_placement(kind)
		build.try_place(center + layout[kind])


func _title_card(hud: CanvasLayer) -> void:
	title = VBoxContainer.new()
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(title)
	title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 85
	title.add_theme_constant_override("separation", 4)
	var encounter := "First arrival" if arrival else "The Charred Giant"
	var hint := "Boost the Watchlight to crack its armor."
	if practice:
		encounter = "The Burrower"
		hint = "Watch the soil. Change direction when the claws lock."
	if hammer:
		encounter = "The Living Hammer"
		hint = "Dodge the molten edge. The cooling rock is safe."
	for line in [["A S H E N   G R O V E", 28, "ffdfaa"], [encounter + "   ·   Survive 90 seconds", 15, "ffac76"],
			[hint, 15, "f4e6db"], ["Press Space or Ⓐ to begin", 15, "ffce88"]]:
		var label := Label.new()
		label.text = line[0]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", line[1])
		label.add_theme_color_override("font_color", Color(line[2]))
		label.add_theme_color_override("font_outline_color", Color("140c15cd"))
		label.add_theme_constant_override("outline_size", 5)
		title.add_child(label)


func _begin() -> void:
	game.start_run()
	game.lantern.set_brightness(2)
	game.lantern.get_node("Ambience").forest.wait = INF
	game.lantern.get_node("Ambience/Wind").pitch_scale = 0.73
	game.pickups.next_spawn = INF
	game.lantern.set_process(false)
	game.lantern.set_process_unhandled_input(false)
	game.lantern.set_physics_process(false)
	heat.set_process(false)
	heat.charge = 0.0
	heat.cooling = 0.0
	heat.hide()
	waiting = true
	title.show()
	if hammer:
		game.lantern.position += Vector2(150, 0)
		duelist = null
		advance_armor = false
	next_giant = INF if practice else 0.25
	next_pack = INF if practice else 12.0
	next_tunnel = 0.5 if practice else 16.0
	burrows = 0
	wave = 0


func _start() -> void:
	waiting = false
	title.hide()
	game.lantern.set_process(true)
	# Don't let the key that dismisses the card also cycle High back to Low.
	game.lantern.set_process_unhandled_input.call_deferred(true)
	game.lantern.set_physics_process(true)
	heat.set_process(not hammer)


func _input(event: InputEvent) -> void:
	if paused or event.is_echo():
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_F5:
		if game.phase == game.Phase.RUNNING:
			game.end_run(true)
		if game.phase == game.Phase.RESULTS:
			game.continue_to_preparation()
		_begin()
	elif waiting and game.lantern.running and event.is_action_pressed("cycle_brightness"):
		root.set_input_as_handled()
		_start()


func _advance() -> void:
	if game.phase == game.Phase.PREPARATION:
		_begin()
	if not game.lantern.running:
		title.hide()
	if paused or waiting or game.phase != game.Phase.RUNNING:
		return
	var time: float = game.lantern.elapsed
	if time >= DURATION:
		game.end_run(true)
		return
	if hammer:
		_duel(time)
		return
	if time >= next_giant:
		var arena: Rect2 = game.get_arena_rect()
		var side := 1 if int(next_giant / 32) % 2 == 0 else -1
		var offset := Vector2(side * minf(430, arena.size.x * 0.42), -68)
		_giant(arena.get_center() + offset)
		next_giant += 32.0
	if time >= next_tunnel and get_node_count_in_group("active_tunnels") < 2:
		var rect: Rect2 = game.get_arena_rect()
		var ray := Vector2.from_angle(2.74 + burrows * 2.4)
		var start := rect.get_center() + ray * minf(530, rect.size.x * 0.46)
		if start.distance_to(game.lantern.position) < 300:
			start = rect.get_center() * 2 - start
		_dig(start.clamp(rect.position, rect.end))
		burrows += 1
		next_tunnel = time + (12.0 if time < 45.0 else 9.0)
		if practice:
			next_tunnel = time + 24.0
	if time < next_pack:
		return
	var size: Vector2 = game.get_arena_rect().size
	var strength := int(time / 30.0)
	var count := 2 + strength + (wave % 3)
	var azimuth := wave * 2.4 - 0.25
	for i in count:
		var angle := azimuth + (i - (count - 1) * 0.5) * 0.17
		if wave % 3 == 0 and i % 2 == 1:
			angle += PI
		var ray := Vector2.from_angle(angle)
		var edge := ray * 0.5 / maxf(absf(ray.x / size.x), absf(ray.y / size.y))
		var point := size * 0.5 + edge + ray * (18.0 + i * 14.0)
		_spawn(point, point.direction_to(game.lantern.position), false)
	wave += 1
	# Keep the opening readable, then tighten Cinder packs against a full defense.
	var intervals := [4.1, 1.9, 1.25] if arrival else [4.1, 3.55, 3.15]
	next_pack += intervals[strength]


# Accelerate only the showcase. Peel one armor layer between consecutive slams.
func _duel(time: float) -> void:
	if not is_instance_valid(duelist):
		if time < next_giant:
			return
		var center: Vector2 = game.get_arena_rect().get_center()
		var sign_x := -1 if game.lantern.position.x >= center.x else 1
		duelist = _giant(center + Vector2(255 * sign_x, -24))
		duelist.cooldown = 1.45
		duelist.interval = 3.8
		advance_armor = false
	# Leave enough space for the whole fan to be visible when watching hands-off.
	duelist.speed = 38.0 if duelist.position.distance_to(game.lantern.position) > 285.0 else 0.0
	if duelist.recoil > 0:
		advance_armor = true
	elif advance_armor and duelist.cooldown < 1.8:
		advance_armor = false
		var damage := duelist.max_health * 0.25
		duelist.take_damage(damage + (GIANT.ARMOR if duelist.stage < 2 else 0.0))
		next_giant = time + 1.5


func _giant(point: Vector2) -> Node2D:
	var giant := GIANT.new()
	giant.position = point
	giant.target = game.lantern
	giant.heading = point.direction_to(game.lantern.position)
	game.add_child(giant)
	return giant


func _dig(point: Vector2) -> Node2D:
	var tunnel := TUNNEL.new()
	tunnel.position = point
	game.add_child(tunnel)
	return tunnel


func _spawn(point: Vector2, direction: Vector2, fragment: bool) -> void:
	var enemy := CINDER.new()
	enemy.target = game.lantern
	enemy.position = point
	enemy.heading = direction
	enemy.fragment = fragment
	enemy.max_health = 1.5 if fragment else 6.0
	if not fragment:
		enemy.split.connect(_split)
	game.add_child(enemy)


func _split(point: Vector2, direction: Vector2) -> void:
	for sign in [-1, 1]:
		var scatter := direction.rotated(sign * 1.48)
		_spawn(point + scatter * 10, scatter, true)


func _capture() -> void:
	for i in 8:
		await RenderingServer.frame_post_draw
	_shot("start")
	_start()
	game.lantern.set_brightness(0)
	var moments := [1.0, 4.5, 6.5, 8.0, 10.0, 12.5]
	if hammer:
		moments = [1.1, 2.75, 3.26, 3.72, 9.4, 14.8, 18.5, 20.1]
	for instant in moments:
		while game.lantern.running and game.lantern.elapsed < instant:
			await RenderingServer.frame_post_draw
		_shot(str(instant))
	await process_frame
	quit()


func _shot(label: String) -> void:
	print(label, " HP ", game.lantern.health, " towers ", get_node_count_in_group("turrets"), " enemies ", get_node_count_in_group("enemies"))
	var frame := root.get_texture().get_image()
	if root.use_hdr_2d:
		frame.convert(Image.FORMAT_RGB8)
		frame.linear_to_srgb()
	frame.resize(1200, roundi(1200.0 * frame.get_height() / frame.get_width()), Image.INTERPOLATE_LANCZOS)
	frame.save_png(capture.path_join(label + ".png"))


func _finalize() -> void:
	for path in disposable_files:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
