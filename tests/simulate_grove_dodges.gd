extends "res://tests/simulate_grove.gd"

# godot --headless --fixed-fps 30 --script tests/simulate_grove_dodges.gd -- 30
# Match each approach with the same Veteran ignoring only the boss warnings.
const FURNACE := preload("res://ashen/furnace.gd")
const SMOLDER := preload("res://ashen/smolder.gd")
const SECONDS := 50.0


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or int(args[0]) not in [30, 60]:
		printerr("Specify 30 or 60 after -- and use the same --fixed-fps.")
		quit(1)
		return
	Engine.physics_ticks_per_second = int(args[0])
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	root.size = Vector2i(1152, 648)
	root.content_scale_size = root.size
	root.get_node("GameAudio").muted = true
	root.get_node("DisplaySettings").reduce_effects = true
	for kind in [SMOLDER, FURNACE]:
		for side in 3:
			var control := await _bout(kind, side, false)
			var dodge := await _bout(kind, side, true)
			# Permit imperfect dodges. Running away from the towers is not a pass.
			if dodge.loss >= control.loss * 0.5 or dodge.boost < control.boost * 0.5:
				push_error("Veteran failed to dodge while supporting its defense")
				quit(1)
				return
	quit()


func _bout(kind: Script, side: int, enabled: bool) -> Dictionary:
	agent = GroveVeteran.new()
	agent.watch_bosses = enabled
	game = load("res://main.tscn").instantiate()
	game.save_path = "user://boss-dodge-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
	root.add_child(game)
	current_scene = game
	disposable_files.append_array([game.save_path, game.achievements.path])
	Engine.max_fps = 0
	for path in ["Clearing", "CombatEffects", "MajorEffects", "Lantern/Ambience", "GameHUD"]:
		game.get_node(path).process_mode = Node.PROCESS_MODE_DISABLED
	await process_frame
	# Isolate the boss. Keep four active towers, with enough HP on both sides
	# to see several full attack cycles before and after the phase change.
	game.set_process(false)
	game.forests.current = "grove"
	_showcase_defense()
	seed(5429 + side)
	game.start_run()
	game.pickups.next_spawn = INF
	var lamp = game.lantern
	lamp.max_health = 1000
	lamp.health = lamp.max_health
	agent.begin(game, {"motion": "veteran"})
	physics_frame.connect(agent.steer)
	var boss = kind.new()
	var offset := Vector2(168, -65) if kind == FURNACE else Vector2(355, -80)
	boss.position = game.get_arena_rect().get_center() + offset.rotated(side * PI)
	if side == 2:
		boss.position.y += 150
	boss.target = lamp
	game.add_child(boss)
	boss.max_health = 100000
	boss.health = boss.max_health
	var row := {"boss": boss.boss_title(), "side": side, "dodge": enabled, "boost": 0.0, "direct": 0.0, "waves": 0}
	boss.lamp_hit.connect(func(hp):
		row.direct += hp
		if kind == FURNACE and hp > 5:
			row.waves += 1)
	while lamp.elapsed < SECONDS:
		if lamp.elapsed > 12 and not boss.rage:
			boss.take_damage(55000)
		row.boost += float(get_node_count_in_group("boosted_turrets")) / Engine.physics_ticks_per_second
		await process_frame
	row.loss = lamp.max_health - lamp.health
	print("DRILL ", JSON.stringify(row))
	physics_frame.disconnect(agent.steer)
	if enabled and kind == SMOLDER:
		# A Stillness pickup does not freeze the already burning ground.
		boss.frozen = true
		var fire: Vector2 = boss.trail.points.back()
		agent.boss_dodge.observe(self, fire, agent.delay)
		assert(agent.boss_dodge.risk(fire, Vector2.ZERO) > 0.0)
	if enabled and kind == FURNACE:
		_check_lance_delay(boss)
	agent.game = null
	game.free()
	await process_frame
	return row


func _check_lance_delay(boss: FURNACE) -> void:
	var reader := GroveVeteran.new().boss_dodge
	var here := boss.position + Vector2.RIGHT * 180
	boss.wave_age = INF
	boss.aim = Vector2.RIGHT
	boss.phase = FURNACE.Phase.AIM
	boss.age = FURNACE.TRACK - 0.01
	reader.observe(self, here, agent.delay)
	boss.phase = FURNACE.Phase.LOCKED
	boss.age = 0
	boss.clock += 0.01
	reader.observe(self, here, agent.delay)
	boss.clock += 0.099
	reader.observe(self, here, agent.delay)
	assert(reader.risk(here, Vector2.ZERO) == 0.0)
	boss.clock += 0.001
	reader.observe(self, here, agent.delay)
	assert(reader.risk(here, Vector2.ZERO) > 0.0)
	# A newly visible direction must not replace the remembered ray instantly.
	boss.phase = FURNACE.Phase.LANCE
	boss.aim = Vector2.UP
	boss.clock += 0.01
	reader.observe(self, here, agent.delay)
	assert(reader.seen.ray == Vector2.RIGHT)
	boss.clock += 0.1
	reader.observe(self, here, agent.delay)
	assert(reader.seen.ray == Vector2.UP)
