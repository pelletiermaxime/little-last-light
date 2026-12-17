extends SceneTree

const BOSS = preload("res://bosses/rainkeeper.gd")
var rain_cues: Array[StringName] = []


func _initialize() -> void:
	call_deferred("check")


func check_dodges(scene, fps: int) -> void:
	# Walk a rectangle rather than doubling back through a lingering pool.
	var route := [Vector2.RIGHT, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.LEFT, Vector2.UP]
	var lamp = scene.lantern
	lamp.position = Vector2(80, 80)
	var hp: float = lamp.health
	var rain := BOSS.new()
	rain.target = lamp
	scene.add_child(rain)
	rain._process(3.0)
	var step := 1.0 / fps
	for strike in 9:
		if strike == 4:
			assert(rain.attack == BOSS.Attack.RECOVERY)
			rain.take_damage(rain.max_health / 2)
			assert(rain.remaining == 2.0, "Enrage caps an ongoing recovery")
			rain._process(rain.remaining)
		assert(rain.attack == BOSS.Attack.WARNING and rain.mark == lamp.position)
		# React after 300 ms, then use normal movement until the next mark.
		for frame in roundi((BOSS.POOL_WARNING + BOSS.RAIN_STRIKE_INTERVAL) * fps):
			lamp.touch_direction = Vector2.ZERO if frame < roundi(0.3 * fps) else route[strike % route.size()]
			lamp._physics_process(step)
			rain._process(step)
			assert(lamp.health == hp, "Dodge strike %d at %d Hz without damage" % [strike + 1, fps])
	assert(rain.attack == BOSS.Attack.RECOVERY and rain.rain_strikes == 5)
	lamp.touch_direction = Vector2.ZERO
	rain.free()


func check() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	var audio = root.get_node("GameAudio")
	audio.muted = false
	audio.volume = 0.5
	audio.cue_played.connect(func(cue):
		if cue == &"rain": rain_cues.append(cue)
	)
	var scene = load("res://main.tscn").instantiate()
	var display = root.get_node("DisplaySettings")
	display.quality = display.Quality.HIGH
	display.reduce_effects = false
	var path := "/tmp/lll-rainkeeper-check-%d.json" % OS.get_process_id()
	scene.save_path = path
	root.add_child(scene)
	current_scene = scene
	scene.start_run()
	scene.set_process(false)
	scene.lantern.set_process(false)
	scene._set_turrets_active(false)
	scene.lantern.health = 1000.0
	var hud = scene.get_node("GameHUD")
	hud.set_process(false)
	scene.lantern.elapsed = scene.encounters.RAINKEEPER_TIME - 0.01
	scene._process(0.001)
	assert(get_nodes_in_group("rainkeepers").is_empty(), "No early arrival")
	# Retain coexistence coverage when temporarily playtesting an earlier Rainkeeper.
	scene.encounters._spawn_boss()
	var drencher = get_nodes_in_group("bosses")[0]
	drencher.set_process(false)
	drencher.trail.set_process(false)
	drencher.trail.leave_puddle(Vector2(20, 20))
	scene.lantern.elapsed = scene.encounters.RAINKEEPER_TIME
	scene._process(0.001)
	scene._process(0.001)
	assert(get_nodes_in_group("rainkeepers").size() == 1, "Exactly one Rainkeeper spawns at the configured time")
	assert(not drencher.is_queued_for_deletion() and not drencher.trail.puddles.is_empty())
	var rain = get_nodes_in_group("rainkeepers")[0]
	rain.set_process(false)
	hud.refresh()
	assert(hud.boss_warning.text == "THE RAINKEEPER", "Only the new boss name appears over a surviving Drencher")
	rain.take_damage(100)
	assert(rain.health == 1100)
	rain._process(3.0)
	hud.refresh()
	assert(hud.boss_text.text == "THE RAINKEEPER" and hud.boss_bar.is_visible_in_tree())
	assert(hud.boss_status.size.y <= 54 and hud.boss_hp.text == "1100 / 1100")
	assert(hud.boss_bar.tint == hud.boss_bar.RAINKEEPER and hud.boss_bar.trail == 1.0)
	assert(rain_cues.is_empty(), "No splash before impact")
	var locked: Vector2 = rain.mark
	var hp: float = scene.lantern.health
	assert(rain.keeper.lift == 0.0 and rain.body == rain.keeper)
	scene.lantern.position += Vector2(150, 0)
	rain._process(BOSS.POOL_WARNING * 0.8)
	assert(rain.keeper.lift > 0.9 and rain_cues.is_empty(), "Sleeves rise before impact")
	assert(rain.keeper.gaze.is_equal_approx(rain.global_position.direction_to(locked)), "Eyes stay on the mark after a dodge")
	scene.lantern.position = locked
	rain._process(rain.remaining)
	assert(is_equal_approx(rain.keeper.lift, 1.0))
	hud.refresh()
	var water = rain.water
	assert(water.pools[0].visible and water.pools[0].global_position.is_equal_approx(locked))
	assert(water.pools[0].material.get_shader_parameter("age") == 0.0)
	assert(hud.boss_text.text == "THE RAINKEEPER")
	assert(rain_cues == [&"rain"], "First impact plays exactly at the warning boundary")
	assert(scene.lantern.health == hp, "Warning boundary is harmless")
	rain._process(0.5)
	assert(is_equal_approx(scene.lantern.health, hp - 6.0))
	scene.lantern.position = locked + Vector2(150, 0)
	assert(rain.rain_pools[0].point == locked)
	rain._process(rain.remaining)
	assert(rain.rain_pools.size() == 2)
	assert(water.pools[1].visible and not water.pools[2].visible)
	assert(water.pools[0].material.get_shader_parameter("age") > 1.0, "Later strikes do not restart earlier splashes")
	assert(rain_cues == [&"rain", &"rain"], "Second pool plays the same short impact once")
	assert(is_equal_approx(scene.lantern.health, hp - 6.0))
	scene.lantern.position = locked
	rain._process(0.1)
	assert(is_equal_approx(scene.lantern.health, hp - 7.2), "Overlapping pools do not multiply damage")
	scene.lantern.position = locked + Vector2(150, 0)
	rain._process(rain.remaining)
	assert(rain.mark == scene.lantern.position, "Every strike locks a new position")
	scene.lantern.position += Vector2(150, 0)
	rain._process(rain.remaining)
	assert(rain.rain_pools.size() == 3)
	rain._process(rain.remaining)
	assert(rain.attack == BOSS.Attack.WARNING)
	rain._process(rain.remaining)
	assert(rain_cues.size() == 4 and water.pools[3].visible, "Four impacts with distinct visible pools")
	rain._process(rain.remaining)
	assert(rain.attack == BOSS.Attack.RECOVERY)
	assert(rain.keeper.lift == 0.0, "Sleeves settle after the final splash")
	hud.refresh()
	assert(hud.boss_text.text == "THE RAINKEEPER")
	assert(is_equal_approx(rain.remaining, 3.0), "Four strikes end with three seconds of recovery")
	assert(BOSS.POOL_RADIUS / scene.lantern.move_speed < BOSS.POOL_WARNING - 0.3)
	rain.position = Vector2(60, 60)
	var before: Vector2 = rain.position
	rain.apply_slow(0.5, 10.0)
	rain._process(1.0)
	assert(is_equal_approx(rain.position.distance_to(before), 58.5))
	assert(water.pools[0].global_position.is_equal_approx(locked), "The water stays on the ground as the boss drifts")
	assert(not water.pools[3].visible, "An expired pool releases its visual slot")
	rain._process(rain.remaining - 0.01)
	assert(rain.attack == BOSS.Attack.RECOVERY and rain_cues.size() == 4, "No new strikes or sounds during recovery")
	assert(rain.rain_pools.size() == 1 and water.pools[0].visible, "Last pool lingers into the next warning")
	rain._process(rain.remaining)
	assert(rain.attack == BOSS.Attack.WARNING)
	# Pool expiry remains exact on long frames, including recovery.
	var before_expiry: float = scene.lantern.health
	var edge: Vector2 = rain.rain_pools[0].point + Vector2.LEFT * BOSS.POOL_RADIUS
	scene.lantern.position = edge + Vector2.LEFT
	rain._tick_rain(0.1)
	assert(scene.lantern.health == before_expiry, "One pixel outside the visible circle is safe")
	scene.lantern.position = edge
	rain._tick_rain(BOSS.POOL_DURATION)
	assert(rain.rain_pools.is_empty())
	assert(is_equal_approx(scene.lantern.health, before_expiry - 0.55 * BOSS.POOL_DPS))
	rain.set_process(true)
	paused = true
	var clock: float = rain.remaining
	var cloak_time: float = rain.keeper.clock
	await process_frame
	await process_frame
	assert(rain.remaining == clock and rain.keeper.clock == cloak_time)
	paused = false
	rain.set_process(false)
	display.reduce_effects = true
	display.changed.emit()
	rain._process(0.5)
	assert(rain.keeper.clock == 0.0 and rain.keeper.lift == 0.0 and rain.attack == BOSS.Attack.WARNING)
	display.reduce_effects = false
	display.changed.emit()
	assert(rain.keeper.lift > 0.5, "Restoring effects resumes the current warning pose")
	rain.take_damage(549.0)
	assert(not rain.enraged)
	clock = rain.remaining
	locked = rain.mark
	rain.take_damage(1.0)
	assert(rain.enraged and rain.remaining == clock and rain.mark == locked, "Half health preserves the current warning")
	hud.refresh()
	assert(hud.boss_bar.tint == hud.boss_bar.RAINKEEPER_ENRAGED)
	audio._process(1.0)
	rain._process(rain.remaining + BOSS.RAIN_STRIKE_INTERVAL)
	assert(is_equal_approx(audio.players[&"rain_warning"].pitch_scale, 1.2))
	assert(is_equal_approx(rain.remaining, BOSS.POOL_WARNING))
	for i in 4:
		rain._process(BOSS.POOL_WARNING + BOSS.RAIN_STRIKE_INTERVAL)
	assert(rain_cues.size() == 9 and rain.attack == BOSS.Attack.RECOVERY)
	assert(is_equal_approx(rain.remaining, 2.0), "Five strikes end with two seconds of recovery")
	# Isolate targeting and the Rainkeeper defeat message from earlier enemies.
	for enemy in get_nodes_in_group("enemies"):
		if enemy != rain:
			enemy.remove_from_group("enemies")
			enemy.queue_free()
	var turret = scene.get_node("Turret")
	turret.position = rain.position + Vector2(60, 0)
	turret._process(0.01)
	assert(rain.health < 550)
	rain.take_damage(10000)
	assert(rain.rain_pools.is_empty())
	hud.refresh()
	assert(hud.boss_text.text == "THE RAINKEEPER DEFEATED")
	assert(scene.phase == scene.Phase.RUNNING, "Rainkeeper defeat does not win the run")
	await process_frame
	for fps in [30, 60, 120]:
		check_dodges(scene, fps)
	scene.encounters.update_rainkeeper_encounter()
	assert(get_nodes_in_group("rainkeepers").is_empty(), "No respawn after defeat")
	scene.end_run(true)
	scene.continue_to_preparation()
	scene.start_run()
	assert(not scene.encounters.rainkeeper_spawned)
	scene._set_turrets_active(false)
	scene.lantern.elapsed = scene.encounters.RAINKEEPER_TIME
	scene.encounters.update_rainkeeper_encounter()
	assert(get_nodes_in_group("rainkeepers").size() == 1, "Restart resets arrival")
	assert(not get_first_node_in_group("rainkeepers").enraged)
	scene.lantern.elapsed = 900.0
	scene.encounters.update_final_encounter()
	hud.refresh()
	assert(hud.boss_warning.text.begins_with("THE SNUFFER"))
	assert(get_nodes_in_group("rainkeepers").size() == 1)
	scene._on_final_boss_defeated()
	assert(scene.phase == scene.Phase.RESULTS and scene.last_run.victory)
	assert(get_nodes_in_group("rainkeepers").is_empty())
	assert(get_nodes_in_group("hazards").is_empty())
	scene.free()
	DirAccess.remove_absolute(path)
	print("PASS: Rainkeeper arrival, HUD, four/five strikes, enrage, dodges at 30/60/120 Hz, expiry/overlap, slow, pause, targeting, defeat, restart and victory")
	quit()
