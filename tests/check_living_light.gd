extends SceneTree

var failures := 0


func _initialize() -> void:
	call_deferred("check")


func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + message)


func check() -> void:
	var icon := load(ProjectSettings.get_setting("application/config/icon")) as Texture2D
	expect(icon != null and icon.get_width() == icon.get_height(), "Wayland needs a square window icon")
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	var path := "user://light-test-%d" % OS.get_process_id()
	var display = root.get_node("DisplaySettings")
	display.settings_path = path + ".cfg"
	display.quality = display.Quality.HIGH
	display.reduce_effects = false
	var audio = root.get_node("GameAudio")
	audio.settings_path = path + "-audio.cfg"
	audio.set_muted(false)
	audio.set_volume(0.5)
	var scene = load("res://main.tscn").instantiate()
	scene.save_path = path + ".json"
	root.add_child(scene)
	current_scene = scene
	await process_frame
	var lantern = scene.lantern
	var light = lantern.get_node("Light")
	var mist = scene.get_node("Clearing")
	var original_peak: float = display.hdr_peak
	display.hdr_peak = 0.0
	mist.set_stage(1.0)
	var sdr_fog: Color = mist.banks[0].modulate
	display.hdr_peak = 1.2
	display.hdr_changed.emit()
	expect(mist.banks[0].modulate.a < sdr_fog.a, "HDR softens mist even when the stage is still")
	mist.set_stage(5.0)
	expect(mist.banks[0].modulate.a > mist.MIST[5].a * 0.5, "Dawn retains more mist over bright ground")
	display.hdr_peak = 0.0
	display.hdr_changed.emit()
	expect(mist.banks[0].modulate.is_equal_approx(mist.MIST[5]), "Switching HDR off restores the original mist")
	display.hdr_peak = original_peak
	mist.reset()
	var ambience = lantern.get_node("Ambience")
	var shade = scene.get_node("GameHUD").damage_shade
	var can_play := AudioServer.get_driver_name() != "Dummy"
	expect(ambience.wind.stream.loop and ambience.fire.stream.loop, "Both ambience clips loop")
	expect(not ambience.wind.playing and not ambience.fire.playing, "Preparation is quiet")
	scene.start_run()
	expect(light.GLASS_RADIUS == 8.0 and light.RIM_RADIUS == 10.0, "Glass and rim stay aligned with hit zones")
	lantern.take_damage(0)
	expect(lantern.hit_remaining == 0, "No hit cue for zero damage")
	lantern.take_damage(1)
	lantern._process(0.06)
	var first_flash: float = lantern.hit_flash
	for i in 20:
		lantern.take_damage(0.01)
	expect(first_flash > 0 and lantern.hit_flash == first_flash, "Crowd damage never restarts an active flash")
	lantern._process(0.21)
	lantern.take_damage(1)
	expect(lantern.hit_remaining == lantern.CONTACT_HOLD, "Continuous damage holds a softer warning")
	lantern._process(lantern.HIT_DURATION)
	expect(lantern.hit_flash == 0.0, "Hit cue fades on leaving danger")
	expect(ambience.wind.playing == can_play and ambience.fire.playing == can_play, "Start ambience with a real driver")
	var low: float = ambience.fire.volume_db
	var wind: float = ambience.wind.volume_db
	lantern.set_brightness(1)
	var medium: float = ambience.fire.volume_db
	lantern.set_brightness(2)
	expect(low < medium and medium < ambience.fire.volume_db and ambience.wind.volume_db == wind, "Brightness raises only fire")
	var health: float = lantern.health
	var elapsed: float = lantern.elapsed
	var position: Vector2 = lantern.position
	var high_wait: float = ambience.next_crackle
	lantern.set_brightness(1)
	var medium_wait: float = ambience.next_crackle
	lantern.set_brightness(0)
	expect(high_wait < medium_wait and medium_wait < ambience.next_crackle, "Brighter wicks crackle more often")
	expect(ambience.fire.volume_linear == 0.0, "Only wind between Low crackles")
	ambience._physics_process(ambience.next_crackle + 0.01)
	expect(ambience.fire.volume_linear > 0.0 and ambience.next_crackle >= 2.0, "A short crackle followed by a long gap")
	ambience._physics_process(0.25)
	expect(ambience.fire.volume_linear == 0.0, "Low crackle fades to silence")
	lantern.position.x += lantern.move_speed * 0.1
	ambience._physics_process(0.1)
	expect(ambience.fire.volume_linear > 0.0, "Starting to move flutters the wick")
	for i in 5:
		lantern.position.x += lantern.move_speed * 0.1
		ambience._physics_process(0.1)
	expect(ambience.fire.volume_linear == 0.0, "Steady movement lets the flame settle")
	lantern.position.x -= lantern.move_speed * 0.1
	ambience._physics_process(0.1)
	expect(ambience.fire.volume_linear > 0.0, "Turning sharply catches another draft")
	lantern.health = lantern.max_health * 0.25
	lantern.elapsed = PI / 24.0
	ambience._physics_process(0.4)
	expect(ambience.fire.volume_linear == 0.0, "Critical dip goes quiet")
	lantern.elapsed = PI / 12.0
	ambience._physics_process(0.1)
	expect(ambience.fire.volume_linear > 0.0 and ambience.wind.volume_db == wind, "Wick sputters as flame recovers, wind stays steady")
	lantern.position = position
	lantern.elapsed = elapsed
	lantern.health = health
	lantern.set_brightness(2)
	display.hdr_peak = 2.0
	expect(light._high_settle(2) == 0.0, "High opens at full brightness")
	for i in 50:
		lantern.position.x += 1
		light._process(0.07)
	expect(light.lean < 0 and light.sparks.size() == 22, "Flame leans against motion and sparks stay bounded")
	expect(light._high_settle(2) > 0.0 and light._high_settle(2) < 1.0, "The HDR lantern eases gradually")
	light._process(6.0)
	expect(light._high_settle(2) == 1.0 and light.strength == 1.0, "Sustained High settles without extinguishing")
	expect(light._high_settle(1) == 0.0 and light._high_settle(0) == 0.0, "Other levels stay unchanged")
	display.hdr_peak = 0.0
	expect(light._high_settle(2) == 0.0, "SDR never softens")
	display.hdr_peak = original_peak
	lantern.set_brightness(0)
	lantern.set_brightness(2)
	expect(light.high_seconds == 0.0, "Returning to High starts fresh")
	var pause = scene.get_node("PauseScreen")
	lantern.take_damage(1)
	await process_frame
	await process_frame
	expect(shade.visible and shade.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Damage edges leave controls usable")
	pause.pause()
	var remaining: float = lantern.hit_remaining
	var frozen := [light.time, mist.time, light.sparks.duplicate(), light.high_seconds]
	await process_frame
	await process_frame
	expect(frozen == [light.time, mist.time, light.sparks, light.high_seconds], "Visuals freeze during pause")
	expect(remaining == lantern.hit_remaining, "Pause freezes the damage cue")
	audio.set_muted(true)
	expect(not ambience.wind.playing and not ambience.fire.playing, "Mute stops both loops")
	expect(not ambience.is_physics_processing(), "Mute stops wick modulation")
	audio.set_muted(false)
	if can_play:
		expect(ambience.wind.stream_paused and ambience.fire.stream_paused, "Unmuting during pause stays quiet")
	var settings = scene.get_node("SettingsScreen")
	settings.open(null)
	settings._show_visual(true)
	var quality = settings.visual_page.get_node("Quality")
	quality.pressed.emit()
	expect(display.quality == display.Quality.LOW and not mist.is_processing() and not light.is_processing(), "Low caches static artwork")
	quality.pressed.emit()
	expect(display.quality == display.Quality.MEDIUM and mist.banks[2].visible and not mist.banks[3].visible, "Medium uses three banks")
	display.quality = display.Quality.LOW
	display.load_settings()
	expect(display.quality == display.Quality.MEDIUM, "Graphics quality survives restart")
	quality.pressed.emit()
	display.set_visual_option("reduce_effects", true)
	expect(not shade.visible and lantern.hit_flash == 0 and lantern.hit_remaining > 0, "Reduced effects keeps only static marks, even mid-hit")
	expect(not light.is_processing() and light.sparks.is_empty() and not mist.is_processing(), "Reduce Effects overrides High")
	expect(light.high_seconds == light.HIGH_SETTLED, "Static High uses the settled glow immediately")
	expect(scene.leaderboard_eligible(), "Graphics options preserve eligibility")
	settings.close()
	settings.close()
	pause.resume()
	if can_play:
		expect(ambience.wind.playing and not ambience.wind.stream_paused, "Resume restarts muted-then-unmuted wind")
	lantern.take_damage(1000)
	expect(lantern.hit_remaining == 0 and not shade.visible, "Damage indicators clear on defeat")
	expect(light.extinguished and light.strength == 0 and not ambience.wind.playing, "Reduced defeat is immediate")
	scene.continue_to_preparation()
	display.set_visual_option("reduce_effects", false)
	scene.start_run()
	lantern.take_damage(1000)
	expect(scene.phase == scene.Phase.RESULTS and light.extinguished, "Defeat banks immediately")
	light._process(light.OUT_TIME / 2)
	expect(is_equal_approx(light.strength, 0.5), "Dying light fades")
	scene.continue_to_preparation()
	scene.start_run()
	expect(light.strength == 1 and light.sparks.is_empty() and not light.extinguished, "Early Continue relights without old effects")
	await check_weather(scene, display, audio, can_play)
	check_boss_weather(scene, audio)
	scene.end_run(true)
	expect(not light.extinguished and not ambience.fire.playing, "Voluntary exit stops fire without death")
	expect(not ambience.is_physics_processing() and ambience.flutter_left == 0.0 and ambience.crackle_left == 0.0, "End of run resets wick sounds")
	scene.continue_to_preparation()
	expect(mist.stage == 0.0 and mist.insects.visible, "Preparation returns to dusk")
	for short_night in [false, true]:
		scene.assists.short_night = short_night
		scene.start_run()
		var times := [0.0, 150.0, 300.0, 600.0, 900.0, 925.0]
		for i in times.size():
			lantern.elapsed = times[i] * scene.night_scale()
			scene._process(0.0)
			expect(mist.stage == mini(i, 4), "Forest follows encounter clock at %s" % times[i])
			expect(mist.insects.visible == (i < 3), "Fireflies fade out by the Rainkeeper")
		if short_night:
			display.set_visual_option("reduce_effects", true)
		scene.end_run(false, true)
		var results = scene.get_node("ResultsScreen")
		expect(results.overlay.color.a == 0.0 and results.card.get_theme_stylebox("panel").bg_color.a == 0.0 and results.forest.art.get_shader_parameter("dawn"), "Sunrise shows through the victory backdrop")
		expect(not mist.weather.visible and mist.weather.thunder_delay < 0.0 and not mist.weather.rainfall.playing, "No rain or late thunder at dawn")
		if short_night:
			expect(mist.stage == 5.0 and not mist.is_processing() and not mist.pollen.visible, "Reduced victory shows a still dawn")
			expect(results.overlay.modulate.a == 1.0, "Reduced victory shows the summary immediately")
		else:
			results.dawn_tween.custom_step(mist.SUNRISE_SECONDS)
			expect(results.overlay.modulate.a == 0.0 and results.continue_button.has_focus(), "Leave the first light clear with Continue ready")
			mist.sunrise.custom_step(0.8)
			expect(mist.stage > 4.0 and mist.stage < 5.0, "Dawn fades in after victory")
			mist.sunrise.custom_step(mist.SUNRISE_SECONDS)
			expect(mist.stage == 5.0 and mist.pollen.visible, "Pollen rises in full sunlight")
			results.dawn_tween.custom_step(3.3)
			expect(results.overlay.modulate.a == 0.0, "Keep full sunlight visible after the music resolves")
			results.dawn_tween.custom_step(0.7)
			expect(results.overlay.modulate.a > 0.0 and results.overlay.modulate.a < 1.0, "Results fade in after seven seconds")
			results.dawn_tween.custom_step(0.7)
			expect(results.overlay.modulate.a == 1.0, "The summary appears automatically")
		scene.continue_to_preparation()
		await process_frame
		expect(mist.stage == 0.0 and not mist.sunrise and not mist.pollen.visible, "Continue clears the sunrise")
		expect(not results.card.has_theme_stylebox_override("panel"), "Victory card styling resets")
	var achievements_path: String = scene.achievements.path
	scene.free()
	if can_play:
		for player in audio.players.values():
			player.stop()
		OS.delay_msec(100)
	for file in [path + ".cfg", path + "-audio.cfg", path + ".json", achievements_path]:
		DirAccess.remove_absolute(file)
	print("Living Light checks: %d failures" % failures)
	quit(1 if failures else 0)


func check_weather(scene, display, audio, can_play: bool) -> void:
	var forest = scene.clearing
	var weather = forest.weather
	expect(not weather.visible and not weather.is_processing(), "Dry dusk has no weather updates")
	expect(weather.rainfall.stream.loop and not weather.thunder.stream.loop, "Only the rain bed loops")
	forest.set_night(300.0)
	var drizzle: int = weather.multimesh.visible_instance_count
	expect(drizzle > 0 and weather.wet > 0.0, "Drizzle gathers into puddles")
	forest.set_night(600.0)
	expect(weather.multimesh.visible_instance_count > drizzle and weather.wet == 1.0, "Rainkeeper brings the full storm")
	expect(weather.rainfall.playing == can_play, "Rain follows the ambience mix")
	# Hold the gust fixed so only the combat mix changes.
	audio.stop_combat()
	var rain_level: float = weather.rainfall.volume_linear
	var thunder_level: float = weather.thunder.volume_linear
	for cue in audio.LOCAL.slice(0, audio.MAX_VOICES):
		audio.play(cue)
	for cue in audio.WARNINGS:
		expect(audio.play(cue), "Warning plays over a full mix")
		weather._mix()
		expect(is_equal_approx(weather.rainfall.volume_linear, rain_level), "Rain stays steady during %s" % cue)
		expect(is_equal_approx(weather.thunder.volume_linear, thunder_level), "Thunder stays steady during %s" % cue)
	audio.stop_combat()
	weather.strike()
	var delay: float = weather.thunder_delay
	expect(delay > 0.6 and not weather.thunder.playing, "Lightning precedes thunder")
	weather._process(0.16)
	expect(forest.sky.get_shader_parameter("lightning").y > 0.0, "Lightning catches the forest")
	scene.get_node("CombatEffects").explode(Vector2(125, 91), 80)
	expect(weather.burst.w == 1.0, "Ember explosions reflect in the water")
	var clock: float = weather.clock
	paused = true
	await process_frame
	await process_frame
	expect(weather.clock == clock and weather.thunder_delay > 0.0, "Pause freezes rain and thunder")
	paused = false
	weather._process(delay)
	expect(weather.thunder_delay < 0.0 and weather.thunder.playing == can_play, "Thunder rolls in once")
	audio.set_mix(&"ambience", 0.0)
	expect(not weather.rainfall.playing and not weather.thunder.playing, "Ambience mute stops both weather tracks")
	audio.set_mix(&"ambience", 1.0)
	display.quality = display.Quality.MEDIUM
	display.changed.emit()
	expect(weather.multimesh.visible_instance_count == weather.DROPS[1], "Medium caps rain density")
	display.reduce_effects = true
	display.changed.emit()
	expect(not weather.visible and forest.sky.get_shader_parameter("lightning").y == 0.0, "Reduced effects suppresses streaks and flashes")
	display.quality = display.Quality.HIGH
	display.reduce_effects = false
	display.changed.emit()
	forest.set_night(870.0)
	expect(not weather.visible and not weather.rainfall.playing and weather.wind_gain == 0.0, "Calm before the Snuffer")
	forest.set_stage(5.0)
	expect(weather.wet > 0.0 and weather.intensity == 0.0, "Dawn reflects in the last puddles")
	forest.reset()
	scene.get_node("CombatEffects").reset()
	expect(weather.wet == 0.0 and not weather.is_processing(), "Next run starts dry")


func check_boss_weather(scene, audio) -> void:
	var forest = scene.clearing
	var weather = forest.weather
	var lantern = scene.lantern
	lantern.elapsed = 335.0
	forest.set_night(lantern.elapsed)
	var rain: float = weather.intensity
	scene.encounters._spawn_boss()
	get_first_node_in_group("bosses").take_damage(2000)
	expect(audio.active.has(&"moonlight"), "Drencher collapse gives way to the glass resonance")
	forest.set_night(337.0)
	expect(weather.intensity > 0.0 and weather.intensity < rain, "Rain eases over several seconds")
	forest.set_night(370.0)
	expect(weather.intensity == 0.0 and weather.wet > 0.0 and weather.wind_gain < 0.3, "Wet and calm after the Drencher")
	expect(forest.moonlight.x == 1.0 and forest.firefly_strength > 0.8, "Warm light and fireflies return")
	audio.stop_combat()
	weather.next_drip = 0.01
	weather._process(0.1)
	expect(audio.active.has(&"drip"), "Drops still fall from the trees")
	forest.set_night(436.0)
	expect(weather.intensity > rain and forest.moonlight == Vector2.ZERO, "The next storm builds again")
	lantern.elapsed = 630.0
	forest.set_night(lantern.elapsed)
	scene.encounters.update_rainkeeper_encounter()
	var keeper = get_first_node_in_group("rainkeepers")
	keeper._process(3.1)
	weather._process(4.0)
	keeper.take_damage(2000)
	expect(weather.ending_storm and weather.thunder_delay > 0, "One last flash at the Rainkeeper's defeat")
	weather._process(0.16)
	expect(forest.sky.get_shader_parameter("lightning").y > 0.0, "Final flash illuminates the canopy")
	weather._process(4.0)
	forest.set_night(638.0)
	expect(weather.intensity == 0.0 and weather.wet == 1.0 and forest.moonlight.y == 1.0, "Cold moonlight on wet ground")
	var still: float = weather.clock
	weather._process(2.0)
	expect(weather.clock == still and weather.thunder_delay < 0.0, "Still water and no further strikes")
	forest.set_night(715.0)
	expect(forest.moonlight == Vector2.ZERO and weather.wind_gain == 0.0 and weather.intensity == 0.0, "The light recedes without more rain")
	forest.reset()
	forest.set_night(600.0)
	expect(not weather.ending_storm and weather.intensity == 1.0, "Reset restores the full storm")
	forest.drencher_defeated(581.0)
	forest.set_night(600.0)
	expect(weather.intensity == 1.0, "A late Drencher cannot steal the Rainkeeper's arrival")
	forest.reset()
	forest.drencher_defeated(320.0)
	forest.set_night(390.0, 0.5)
	expect(weather.rest == 1.0, "Short nights keep the full real-time break")
	forest.set_night(870.0, 0.5)
	forest.rainkeeper_defeated(872.0)
	forest.set_night(889.0, 0.5)
	expect(forest.moonlight == Vector2.ZERO and weather.thunder_delay < 0.0, "Late defeats respect the Snuffer's silence")
	forest.reset()
