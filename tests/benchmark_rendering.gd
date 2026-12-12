extends Node

# Shared by desktop, CPU checks and the disposable Web export.
const SEED := 472
const QUALITIES := ["low", "medium", "high", "reduced"]
const MIXED := [
	{"name": "mixed_100", "enemies": 100, "bosses": false},
	{"name": "mixed_500", "enemies": 500, "bosses": false},
	{"name": "storm_500", "enemies": 500, "bosses": false},
	{"name": "mixed_1000_bosses", "enemies": 1000, "bosses": true},
]
const LIGHT := [
	{"name": "high_brightness_500", "enemies": 500, "bosses": false},
	{"name": "lantern_hits", "enemies": 0, "bosses": false},
]
const COMBAT := [
	{"name": "stillness_1000", "enemies": 1000, "bosses": false},
	{"name": "flare_500", "enemies": 500, "bosses": false},
]
var warmup := 120
var frames := 360
var range_redraws := 0
var resized := false
var scene: Node2D
var profile := "user://render-benchmark-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var args := OS.get_cmdline_user_args()
var requested := ""
@onready var display := get_node("/root/DisplaySettings")
@onready var audio := get_node("/root/GameAudio")


func _ready() -> void:
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	ProjectSettings.set_setting("leaderboard/api_url", "")
	# Window restoration is deferred. Redirect resize writes before it runs.
	display.settings_path = profile + ".cfg"
	audio.settings_path = profile + "-audio.cfg"
	for arg in args:
		if arg.begins_with("--quality="):
			requested = arg.trim_prefix("--quality=")
	if display.desktop_controls() and requested != "":
		display.display_mode = "Windowed"
		display.windowed_size = Vector2i(1280, 720)
		display.windowed_maximized = false
		display.vsync = false
	get_viewport().set_disable_input(true)
	call_deferred("_benchmark")


func _benchmark() -> void:
	if "--quick" in args:
		warmup = 12
		frames = 30
	var qualities := [requested]
	if requested == "all":
		qualities = QUALITIES.slice(0, 3)
	elif requested != "" and requested not in QUALITIES:
		_fail("Unknown quality " + requested)
		return
	if requested != "":
		# A controlled run must not inherit the player's preferences.
		audio.volume = 0.5
		audio.muted = "--muted" in args
		if DisplayServer.get_name() == "headless":
			# The dummy display is square. Use the same 16:9 arena as the exports.
			get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
		if display.get("show_turret_ranges") != null:
			display.show_turret_ranges = true
			display.strong_danger_cues = false
		if display.desktop_controls():
			get_window().size = Vector2i(1280, 720)
			# Drain startup geometry events from the desktop before timing.
			for frame in 12:
				await get_tree().process_frame
			if get_window().size != Vector2i(1280, 720):
				_fail("Expected a 1280×720 window, got " + str(get_window().size))
				return
	if display.get("quality") == null:
		qualities = ["legacy"]
	elif requested == "":
		qualities = ["reduced" if display.reduce_effects else QUALITIES[display.quality]]
	var scenarios := MIXED.duplicate()
	if "--living-light" in args:
		scenarios.append_array(LIGHT)
	if "--combat" in args:
		scenarios.append_array(COMBAT)
	await get_tree().process_frame
	var window_size := get_window().size
	get_window().size_changed.connect(func():
		if get_window().size != window_size:
			resized = true
	)
	var environment := {
		"revision": ProjectSettings.get_setting("benchmark/revision", "local"),
		"harness": ProjectSettings.get_setting("benchmark/harness", "local"),
		"mode": "web" if OS.has_feature("web") else ("cpu" if DisplayServer.get_name() == "headless" else "native"),
		"godot": Engine.get_version_info().string, "debug": OS.is_debug_build(),
		"os": OS.get_name(), "cpu": OS.get_processor_name(),
		"gpu": RenderingServer.get_video_adapter_name(), "display": DisplayServer.get_name(),
		"window": str(window_size), "viewport": str(get_viewport().get_visible_rect().size),
		"vsync": DisplayServer.window_get_vsync_mode() if display.desktop_controls() else null,
		"audio": AudioServer.get_driver_name(), "muted": audio.muted,
		"seed": SEED, "warmup": warmup, "frames": frames,
		"step_hz": roundi(1.0 / get_process_delta_time()),
		"qualities": qualities, "scenarios": scenarios.map(func(s): return s.name),
	}
	print("RENDER_ENVIRONMENT " + JSON.stringify(environment))
	for quality in qualities:
		if requested != "" and quality != "legacy":
			display.quality = 2 if quality == "reduced" else QUALITIES.find(quality)
			display.reduce_effects = quality == "reduced"
			display.changed.emit()
		for scenario in scenarios:
			print("RENDER_START " + quality + " " + scenario.name)
			_setup(scenario)
			var result := await _measure(scenario)
			if resized:
				_fail("Window resized during measurement")
				return
			# A quick check ends in the empty interval before the first refill.
			var expected: int = scenario.enemies
			if scenario.name == "flare_500" and (frames - 1) % 90 < 60:
				expected = 0
			if result.enemies != expected or result.bosses != (2 if scenario.bosses else 0):
				_fail("Unexpected population " + JSON.stringify(result))
				return
			if scenario.name == "flare_500" and result.flare_kills != scenario.enemies * result.activation_ms.size():
				_fail("Flare did not clear every group " + JSON.stringify(result))
				return
			result.quality = quality
			print("RENDER_BENCHMARK " + JSON.stringify(result))
			audio.stop_combat()
			var ambience := scene.get_node_or_null("Lantern/Ambience")
			if ambience:
				ambience.wind.stop()
				ambience.fire.stop()
			if OS.has_feature("web") and quality == qualities.back() and scenario == scenarios.back():
				scene.process_mode = Node.PROCESS_MODE_DISABLED
			else:
				scene.free()
			DirAccess.remove_absolute(profile + ".json")
			await get_tree().process_frame
	# Let the audio thread release its final Ogg playbacks before shutdown.
	for player in audio.players.values():
		player.stop()
	if not OS.has_feature("web") and AudioServer.get_driver_name() != "Dummy":
		OS.delay_msec(100)
	print("RENDER_BENCHMARK_COMPLETE")
	if not OS.has_feature("web"):
		get_tree().quit()


func _fail(message: String) -> void:
	printerr("RENDER_FAILED " + message)
	get_tree().quit(1)


func _exit_tree() -> void:
	for suffix in [".json", ".cfg", "-audio.cfg"]:
		DirAccess.remove_absolute(profile + suffix)


func _setup(scenario: Dictionary) -> void:
	seed(SEED)
	audio.cooldowns.clear()
	scene = preload("res://main.tscn").instantiate()
	scene.save_path = profile + ".json"
	add_child(scene)
	scene.start_run()
	scene.set_process(false)
	# Pickups have an independent randomized clock and would spawn at 610 s.
	scene.pickups.set_process(false)
	scene.lantern.set_process(scenario.name == "lantern_hits")
	scene.lantern.set_physics_process(false)
	scene.lantern.max_health = 1000000000.0
	scene.lantern.health = scene.lantern.max_health
	scene.lantern.elapsed = 610.0
	if scenario.name in ["high_brightness_500", "lantern_hits"]:
		scene.lantern.set_brightness(2)
	# The baseline exporter can run this harness against the pre-refactor game.
	var encounters: Node = scene.get("encounters") if scene.get("encounters") != null else scene
	for index in range(0 if scenario.name == "lantern_hits" else 24):
		var turret: Node2D = scene.turret_scene(["damage", "pulse", "sniper", "ember"][index % 4]).instantiate()
		turret.position = scene.get_arena_rect().get_center() + Vector2.from_angle(index * TAU / 24.0) * (80.0 + 60.0 * (index % 3))
		scene.configure_turret(turret)
		scene.add_child(turret)
		var ring := turret.get_node_or_null("RangeIndicator") as CanvasItem
		if ring == null:
			ring = turret
		ring.draw.connect(func(): range_redraws += 1)
	var forest := scene.get_node_or_null("Clearing")
	if (scenario.name == "storm_500" or scenario.bosses) and forest and forest.has_method("set_night"):
		forest.set_night(scene.lantern.elapsed)
	for index in range(scenario.enemies):
		encounters._spawn_enemy()
		var enemy: Node2D = scene.get_child(scene.get_child_count() - 1)
		enemy.position = scene.lantern.position + Vector2.from_angle(index * 2.39996) * (120.0 + index % 220)
		enemy.max_health = 1000000.0
		enemy.health = enemy.max_health
		enemy.contact_damage_per_second = 0.0
	if scenario.bosses:
		encounters._spawn_boss()
		encounters.update_rainkeeper_encounter()
	if scenario.name in ["stillness_1000", "flare_500"]:
		scene.pickups.next_spawn = INF
		scene.pickups.set_process(true)
		if scenario.name == "stillness_1000":
			_collect(scene.pickups.Kind.STILLNESS)
		else:
			# Isolate the cost of a mass kill from wave creation and targeting.
			scene._set_turrets_active(false)
			_prepare_flare(get_tree().get_nodes_in_group("enemies"))


func _prepare_flare(enemies: Array) -> void:
	var i := 0
	for enemy in enemies:
		enemy.position = scene.get_arena_rect().get_center() + Vector2.from_angle(i * 2.39996) * (60 + i % 170)
		enemy.speed = 0
		enemy.max_health = 1.0
		enemy.health = 1.0
		enemy.queue_redraw()
		i += 1


func _collect(kind: int) -> void:
	scene.pickups.kind = kind
	scene.pickups.active = true
	scene.pickups.pickup_position = scene.get_arena_rect().get_center()
	scene.pickups._collect()


func _measure(scenario: Dictionary) -> Dictionary:
	await get_tree().process_frame
	Engine.max_fps = 0
	var hits: bool = scenario.name == "lantern_hits"
	for frame in warmup:
		_move_lantern(frame, hits)
		await get_tree().process_frame
	range_redraws = 0
	var samples: Array[float] = []
	var draw_calls: Array[float] = []
	var over_budget := 0
	var activation_ms: Array[float] = []
	var flare_kills := 0
	for frame in frames:
		var started := Time.get_ticks_usec()
		_move_lantern(frame + warmup, hits)
		var activation := false
		if scenario.name == "stillness_1000" and frame == 150:
			_collect(scene.pickups.Kind.STILLNESS)
			activation = true
		elif scenario.name == "flare_500":
			if frame % 90 == 0:
				flare_kills += get_tree().get_node_count_in_group("enemies")
				_collect(scene.pickups.Kind.FLARE)
				activation = true
			elif frame % 90 == 60:
				for i in scenario.enemies:
					scene.encounters._spawn_enemy()
				_prepare_flare(get_tree().get_nodes_in_group("enemies"))
		await get_tree().process_frame
		var frame_ms := (Time.get_ticks_usec() - started) / 1000.0
		if activation:
			activation_ms.append(frame_ms)
			if scenario.name == "flare_500":
				flare_kills -= get_tree().get_node_count_in_group("enemies")
		samples.append(frame_ms)
		draw_calls.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		if frame_ms > 18.0:
			over_budget += 1
	samples.sort()
	draw_calls.sort()
	var light := scene.get_node_or_null("Lantern/Light")
	var clearing := scene.get_node_or_null("Clearing")
	var memory := Performance.get_monitor(Performance.MEMORY_STATIC)
	var video := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	var drawn := DisplayServer.get_name() != "headless"
	var mid := frames >> 1
	return {
		"scenario": scenario.name,
		"activation_ms": activation_ms,
		"flare_kills": flare_kills,
		"max_ms": samples.back(),
		"median_ms": snappedf(samples[mid], 0.001),
		"p95_ms": snappedf(samples[int(frames * 0.95)], 0.001),
		"p99_ms": snappedf(samples[int(frames * 0.99)], 0.001),
		"frames_over_18ms": over_budget, "frames": frames,
		"range_redraws": range_redraws, "median_draw_calls": draw_calls[mid] if drawn else null,
		"renderer": DisplayServer.get_name(), "viewport": str(scene.get_viewport_rect().size),
		"static_mib": snappedf(memory / 1048576.0, 0.01) if memory > 0 else null,
		"video_mib": snappedf(video / 1048576.0, 0.01) if video > 0 else null,
		"enemies": get_tree().get_node_count_in_group("enemies") - get_tree().get_node_count_in_group("bosses"),
		"turrets": get_tree().get_node_count_in_group("turrets"),
		"bosses": get_tree().get_node_count_in_group("bosses"),
		"enemy_projectiles": get_tree().get_node_count_in_group("enemy_projectiles"),
		"sparks": light.sparks.size() if light else 0,
		"mist_banks": clearing.banks.filter(func(bank): return bank.visible).size() if clearing else 0,
	}


func _move_lantern(frame: int, hits: bool) -> void:
	scene.lantern.position = scene.get_arena_rect().get_center() + Vector2.from_angle(frame * 0.02) * 70.0
	if hits and frame % 60 == 0:
		scene.lantern.take_damage(1.0)
