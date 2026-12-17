extends SceneTree

const K := preload("res://game/run_pickups.gd").Kind
var game
var lamp
var pickups


func _initialize() -> void:
	check.call_deferred()


func collect() -> void:
	pickups.kind = K.FIREFLIES
	pickups.pickup_position = lamp.position
	pickups.active = true
	pickups._collect()


func check() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	game = load("res://main.tscn").instantiate()
	game.save_path = "user://fireflies-%d.json" % OS.get_process_id()
	root.add_child(game)
	current_scene = game
	game.start_run()
	lamp = game.lantern
	pickups = game.pickups
	pickups.next_spawn = INF
	var director = game.encounters
	var targets := [director.ENEMY_SCENE.instantiate(), director.CHARGER_SCENE.instantiate(),
		director.BOSS_SCRIPT.new(), director.RAINKEEPER_SCRIPT.new(), director.FINAL_BOSS_SCRIPT.new()]
	for enemy in targets:
		enemy.target = lamp
		game.add_child(enemy)
		if enemy.is_in_group("bosses"):
			enemy.arrival_remaining = 0.0
	for boss in [targets[3], targets[4]]:
		boss.attack = boss.Attack.RECOVERY

	# One enemy at each of the five independent contact points.
	for level in 6:
		game.damage_level = level
		collect()
		for i in targets.size():
			targets[i].health = 100.0
			targets[i].position = lamp.position + Vector2.from_angle(0.3 + i * TAU / 5) * 96
		pickups._process(0.1)
		for enemy in targets:
			assert(enemy.health == 100.0 - (3.0 + level * 1.5))

	# The boss exception is specific to Fireflies. Other persistent effects
	# must not hit a boss, even while the lights are active.
	var boss = targets[4]
	boss.position = lamp.position
	pickups.bonuses[K.WILDFIRE] = 12.0
	pickups.bonuses[K.BLACK_HOLE] = 10.0
	pickups.vortex.position = lamp.position
	var hp: float = boss.health
	pickups._process(0.2)
	assert(boss.health == hp and boss.position == lamp.position)
	for enemy in targets:
		enemy.free()

	var enemy = director.ENEMY_SCENE.instantiate()
	game.add_child(enemy)
	for motion in ["stationary", "lantern", "enemy"]:
		var expected := replay(enemy, 30, motion)
		assert(expected == (577.5 if motion == "stationary" else 157.5))
		for fps in [60, 100, 144, 7]:
			assert(replay(enemy, fps, motion) == expected, "Frame rate changed Fireflies damage at %d FPS" % fps)
		print("Fireflies at 7/30/60/100/144 FPS, ", motion, ", damage=", expected)
	# At Charger speed a target can cross the light and leave again in one frame.
	lamp.elapsed = 0.0
	var crossing: Vector2 = pickups._orbit(0, lamp.elapsed + 0.1)
	enemy.position = crossing - Vector2(38, 0)
	enemy.health = 100
	collect()
	enemy.position = crossing + Vector2(57, 0)
	pickups._process(0.25)
	assert(enemy.health == 89.5, "The first of two overdue checks hits the moving enemy")
	pickups.reset()
	enemy.free()

	# A lethal tick clears the run synchronously, even during catch-up.
	lamp.elapsed = game.night_duration()
	director.update_final_encounter()
	boss = get_first_node_in_group("final_bosses")
	boss.position = pickups._orbit(0, lamp.elapsed + 0.1)
	collect()
	pickups._process(0.1)
	assert(boss.health == boss.max_health, "Respect the Snuffer's arrival immunity")
	boss._process(3.0)
	boss.position = pickups._orbit(0, lamp.elapsed + 0.2)
	boss.health = 1
	pickups.next_spawn = 0
	pickups._process(0.5)
	assert(game.phase == game.Phase.RESULTS and game.last_run.victory)
	assert(pickups.bonuses.is_empty() and not pickups.active and not pickups.timers.visible)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.save_path))
	game.free()
	print("PASS: Fireflies orbit, damage scaling, bosses, frame timing and victory")
	quit()


func replay(enemy, fps: int, motion: String) -> float:
	pickups.reset()
	pickups.next_spawn = INF
	lamp.elapsed = 0.0
	lamp.position = Vector2(300, 300)
	enemy.position = lamp.position + Vector2(96, 0)
	enemy.health = 2000.0
	collect()
	paused = true
	pickups._process(0.5)
	assert(pickups.bonuses[K.FIREFLIES] == 12.0 and enemy.health == 2000.0)
	paused = false
	for frame in 12 * fps:
		lamp.elapsed = float(frame + 1) / fps
		if motion == "lantern":
			lamp.position.x = 300.0 + 20.0 * lamp.elapsed
		elif motion == "enemy":
			enemy.position.x = 396.0 - 20.0 * lamp.elapsed
		pickups._process(1.0 / fps)
	assert(pickups.firefly_tick == 120 and not pickups.bonuses.has(K.FIREFLIES))
	return 2000.0 - enemy.health
