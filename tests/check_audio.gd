extends SceneTree

var failures := 0
var heard: Array[StringName] = []

func _initialize() -> void:
	call_deferred("check")

func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + message)

func check() -> void:
	var audio = root.get_node("GameAudio")
	audio.settings_path = "/tmp/lll-audio-%d.cfg" % OS.get_process_id()
	audio.load_settings()
	expect(audio.mix[&"ambience"] == 1.0, "New profiles show 100% ambience")
	expect(is_equal_approx(audio.gain(&"ambience"), 0.5 * 0.85), "Ambience trim applies after master volume")
	expect(is_equal_approx(audio.gain(&"effects"), 0.5), "Effects keep their original gain")
	audio.set_mix(&"ambience", 0.75)
	audio.mix[&"ambience"] = 1.0
	audio.load_settings()
	expect(audio.mix[&"ambience"] == 0.75 and is_equal_approx(audio.gain(&"ambience"), 0.5 * 0.75 * 0.85), "Saved ambience setting is preserved with one trim")
	audio.set_muted(false)
	audio.set_volume(0.5)
	audio.cue_played.connect(func(cue): heard.append(cue))
	expect(audio.players.size() == audio.SOUNDS.size(), "All menu, night and forest sounds loaded")
	expect(&"stormglass" in audio.LOCAL and audio.players.has(&"stormglass"), "Stormglass uses a local combat sound")
	expect(&"tide" in audio.LOCAL and audio.players.has(&"tide"), "Tidecaller plays a local combat sound")
	expect(audio.play(&"tide"), "The first wave plays")
	var wave = audio.players[&"tide"]
	expect(is_equal_approx(wave.pitch_scale, 1.0), "Tidecaller keeps a steady pitch")
	audio._process(wave.stream.get_length() - 0.01)
	expect(not audio.play(&"tide"), "A second tower cannot cut the wave short")
	audio._process(0.1)
	expect(audio.play(&"tide"), "A new wave can play after the wash fades")
	audio.stop_combat()
	for player in audio.players.values():
		expect(player.stream.get_length() > 0 and not player.stream.loop, "Cue is a finite one-shot")
	var rain_stream = audio.players[&"rain"].stream
	expect(not rain_stream.loop and rain_stream.get_length() <= 0.5, "Rain impact is a short, non-looping sound")
	expect(audio.play(&"shot"), "First shot plays")
	for index in range(100):
		expect(not audio.play(&"shot"), "Simultaneous turret shots are throttled")
	expect(audio.players[&"shot"].max_polyphony == 1, "Each shot type has one bounded voice")
	audio._process(0.12)
	expect(audio.play(&"shot"), "Shot becomes available after shared cooldown")
	paused = true
	audio.stop_combat()
	audio._process(1.0)
	expect(not audio.play(&"shot") and audio.play(&"back"), "Pause silences combat but allows menu audio")
	expect(not audio.play(&"rain"), "Pause suppresses rain impacts")
	paused = false
	audio.set_muted(true)
	expect(not audio.play(&"confirm"), "Mute suppresses sounds")
	expect(not audio.play(&"rain"), "Mute suppresses rain impacts")
	audio.set_volume(0.75)
	audio.muted = false
	audio.volume = 0.1
	audio.load_settings()
	expect(audio.muted and audio.volume == 0.75, "Volume and mute persist separately from progress")
	audio.set_muted(false)
	audio.set_volume(0.0)
	expect(not audio.play(&"confirm"), "Zero volume is silent")
	audio.set_volume(0.5)
	audio.stop_combat()
	audio._process(5.0)
	for cue in audio.LOCAL:
		if audio.active.size() == audio.MAX_VOICES:
			audio.stop_combat()
		expect(audio.play(cue, Vector2(40, 60)), "Distinct local cue %s" % cue)
		expect(audio.players[cue].position == Vector2(40, 60), "Panning follows the sound source")
	audio.stop_combat()
	for cue in audio.LOCAL.slice(0, audio.MAX_VOICES):
		audio.play(cue)
	var loud: float = audio.players[&"watchlight"].volume_db
	expect(audio.active.size() == audio.MAX_VOICES, "Saturated mix reaches voice limit")
	expect(not audio.play(&"owl"), "Forest sounds never displace combat")
	for cue in audio.WARNINGS:
		expect(audio.play(cue), "Warnings take priority over a full swarm")
		expect(audio.active.size() == audio.MAX_VOICES, "Warnings replace less important voices")
	for cue in audio.WARNINGS:
		expect(audio.active.has(cue), "Every warning survives saturation")
	expect(audio.players[&"watchlight"].volume_db < loud, "Combat is quieter under warnings")
	audio.stop_combat()
	audio.set_mix(&"effects", 0.0)
	audio.set_mix(&"music", 0.25)
	audio.set_mix(&"ambience", 0.5)
	audio.set_mix(&"interface", 0.75)
	audio.mix[&"effects"] = 1.0
	audio.load_settings()
	expect(audio.mix.values() == [0.0, 0.25, 0.5, 0.75], "Four independent submixes persist")
	expect(not audio.play(&"shot") and audio.play(&"confirm") and audio.play(&"dawn"), "Effects can be muted independently")
	audio.set_mix(&"music", 0.0)
	expect(not audio.active.has(&"dawn"), "Muting a group stops current voices immediately")
	for group in audio.mix:
		audio.set_mix(group, 1.0)
	var scene = load("res://main.tscn").instantiate()
	scene.save_path = "/tmp/lll-audio-%d.json" % OS.get_process_id()
	root.add_child(scene)
	await process_frame
	heard.clear()
	scene.banked_energy = 0
	expect(not scene.buy_upgrade("damage") and not heard.has(&"upgrade"), "Failed upgrade is silent")
	scene.banked_energy = 1000
	expect(scene.buy_upgrade("damage") and heard.count(&"upgrade") == 1, "Successful upgrade plays once")
	var build = scene.get_node("BuildController")
	build.begin_placement()
	heard.clear()
	expect(not build.try_place(Vector2(-100, -100)) and heard.is_empty(), "Invalid placement is silent")
	expect(build.try_place(Vector2(100, 100)), "Valid placement succeeds")
	expect(heard.count(&"place") == 1 and not heard.has(&"back"), "Successful placement does not play cancel")
	scene.start_run()
	await check_forest(scene, audio)
	heard.clear()
	scene.lantern.set_brightness(0)
	scene.lantern.take_damage(0)
	expect(heard.is_empty(), "Unchanged brightness and zero damage are silent")
	scene.lantern.set_brightness(1)
	scene.lantern.take_damage(1)
	expect(heard.count(&"brightness") == 1 and heard.count(&"damage") == 1, "Brightness and damage play on actual changes")
	var charger = scene.encounters.CHARGER_SCENE.instantiate()
	charger.target = scene.lantern
	charger.position = scene.lantern.position + Vector2.RIGHT * 100
	scene.add_child(charger)
	heard.clear()
	charger._process(0.49)
	expect(heard == [&"track"], "The Charger opens its wings once while tracking")
	heard.clear()
	charger._process(0.02)
	charger._process(0.08)
	expect(heard.is_empty(), "Locking aim is silent")
	var rain = scene.encounters.RAINKEEPER_SCRIPT.new()
	rain.target = scene.lantern
	scene.add_child(rain)
	rain._process(3.84)
	expect(heard.has(&"rain_warning") and not heard.has(&"rain"), "Mark precedes the splash by 0.85 seconds")
	rain._process(0.02)
	expect(heard.count(&"rain") == 1, "Splash is timed to impact")
	scene.lantern.take_damage(1000)
	expect(audio.active.has(&"extinguish") and not audio.active.has(&"rain"), "Death clears combat and leaves wind")
	scene.continue_to_preparation()
	expect(not audio.active.has(&"extinguish"), "Restart clears ending audio")
	scene.start_run()
	for time in [300.0, 600.0, 900.0]:
		scene.lantern.elapsed = time
		scene.encounters.update(0.0)
	for cue in [&"drencher", &"rainkeeper", &"snuffer"]:
		expect(heard.count(cue) == 1, "Boss arrival plays once for %s" % cue)
	scene.end_run(false, true)
	expect(heard.has(&"collapse") and heard.has(&"dawn"), "Victory resolves after the final collapse")
	expect(heard.count(&"morning") == 1 and audio.active.has(&"morning"), "Only victory brings back the birds")
	audio.set_mix(&"music", 0.0)
	expect(audio.active.has(&"morning") and not audio.active.has(&"dawn"), "Birds still call with music off")
	scene.continue_to_preparation()
	expect(not audio.active.has(&"morning"), "Continue stops birds immediately")
	audio.set_mix(&"music", 1.0)
	audio.set_mix(&"ambience", 0.0)
	audio.play_dawn()
	expect(audio.active.has(&"dawn") and not audio.active.has(&"morning"), "Ambience mute leaves the victory melody")
	var path: String = scene.save_path
	DirAccess.remove_absolute(scene.achievements.path)
	scene.free()
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(audio.settings_path)
	if failures == 0:
		print("PASS: voice limits, forest timing and panning, warning priority, pause, mute, saved mix, actions, bosses and endings")
	quit(1 if failures else 0)


func check_forest(scene, audio) -> void:
	var forest = scene.lantern.get_node("Ambience").forest
	var center := root.get_visible_rect().get_center().x
	forest.rng.seed = 201
	forest.reset()
	expect(forest.wait >= 2.0 and forest.wait <= 4.5, "Leave space at the start")
	var opening: float = forest.wait
	scene.lantern.set_brightness(1)
	scene.lantern.set_brightness(0)
	expect(forest.wait == opening, "Changing brightness leaves forest timing alone")
	audio.stop_combat()
	expect(forest.play_event(&"gust", -0.9), "Gust starts")
	expect(not forest.play_event(&"twig", 0.4), "Only one forest sound at a time")
	var gust = audio.players[&"gust"]
	expect(gust.position.x < center, "Gust starts on the left")
	forest.advance(forest.gust_duration * 0.8)
	expect(gust.position.x > center, "Gust crosses the clearing")
	var gain: float = gust.volume_db
	audio.play(&"track")
	expect(is_equal_approx(gust.volume_db, gain), "Active forest sound stays steady under warnings")
	audio.set_mix(&"ambience", 0.0)
	expect(not audio.active.has(&"gust") and not forest.play_event(&"owl", 0.7), "Ambience mute stops and blocks forest sounds")
	audio.set_mix(&"ambience", 1.0)
	audio.stop_combat()
	forest.answer = true
	forest.side = -0.7
	forest.advance(6.0)
	expect(audio.active.has(&"reply") and audio.players[&"reply"].position.x > center, "A distant response comes from the other side")
	var pause_menu = scene.get_node("PauseScreen")
	pause_menu.pause()
	var before: float = forest.wait
	await process_frame
	await process_frame
	expect(not audio.active.has(&"reply") and forest.wait == before, "Pause silences calls and freezes the schedule")
	pause_menu.resume()
	audio.stop_combat()
	scene.lantern.elapsed = 21.0
	forest.advance(30.0)
	expect(forest.last == &"reply" and not audio.active.has(&"reply"), "No new calls during pressure")
	scene.lantern.elapsed = 0.0
	audio.play(&"drencher")
	forest.advance(10.0)
	expect(forest.last == &"reply", "Leave space for a boss arrival")
	audio.stop_combat()
	scene.assists.short_night = true
	scene.lantern.elapsed = 300.0
	for i in 30:
		forest.advance(30.0)
		expect(forest.last in forest.CANOPY and audio.active.has(forest.last), "Only the canopy remains by Rainkeeper time on short nights")
		audio.stop_combat()
	scene.lantern.elapsed = 444.0
	forest.advance(30.0)
	expect(is_inf(forest.wait), "The forest goes quiet before the Snuffer")
	scene.assists.short_night = false
	scene.lantern.elapsed = 0.0
	forest.reset()
