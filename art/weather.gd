extends MultiMeshInstance2D

# All the rain shares one mesh. The shader advances each streak and its
# landing from this pausable clock, independent of encounter randomness.
const DROPS := [0, 420, 1050]
const LIGHT_LIMIT := 12
@onready var display := get_node("/root/DisplaySettings")
@onready var audio := get_node("/root/GameAudio")
@onready var lantern := get_node("../../Lantern")
@onready var sky: ShaderMaterial = get_parent().sky
var rain := ShaderMaterial.new()
var rainfall := AudioStreamPlayer.new()
var thunder := AudioStreamPlayer.new()
var rng := RandomNumberGenerator.new()
var intensity := 0.0
var wet := 0.0
var wind_gain := 1.0
var drift_speed := 1.0
var clock := 0.0
var gust := 0.0
var storm := 0.0
var rest := 0.0
var hush := 0.0
var ending_storm := false
var rain_clock := 0.0
var next_drip := 1.2
var next_flash := 3.5
var flash_age := INF
var flash_side := 0.0
var distance := 0.0
var thunder_delay := -1.0
var burst := Vector4.ZERO
var animated := false


func _ready() -> void:
	rain.shader = preload("res://art/rain.gdshader")
	rain.set_shader_parameter("canopy", preload("res://art/canopy_noise.tres"))
	material = rain
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = DROPS.back()
	for i in multimesh.instance_count:
		multimesh.set_instance_transform_2d(i, Transform2D.IDENTITY)
	rainfall.stream = preload("res://audio/forest/rainfall.ogg")
	thunder.stream = preload("res://audio/forest/thunder.ogg")
	add_child(rainfall)
	add_child(thunder)
	get_node("../../CombatEffects").ember_burst.connect(_reflect_burst)
	get_viewport().size_changed.connect(_resize)
	display.changed.connect(_refresh)
	audio.settings_changed.connect(_mix)
	_resize()
	_refresh()


func _resize() -> void:
	var arena := get_viewport_rect().size
	multimesh.custom_aabb = AABB(Vector3.ZERO, Vector3(arena.x, arena.y, 1.0))
	rain.set_shader_parameter("arena", arena)
	sky.set_shader_parameter("arena", arena)
	if wet > 0.0:
		_cache_lights.call_deferred()


func _cache_lights() -> void:
	# Defenses stay put throughout a run. Upload the layout only when
	# puddles first form or the window changes size.
	var points := PackedVector2Array()
	for tower in get_tree().get_nodes_in_group("turrets"):
		if tower.get_parent() == lantern.get_parent():
			points.append(tower.position + Vector2(0, 24))
			if points.size() == LIGHT_LIMIT:
				break
	sky.set_shader_parameter("light_count", points.size())
	points.resize(LIGHT_LIMIT)
	sky.set_shader_parameter("lights", points)


func _reflect_burst(point: Vector2, radius: float) -> void:
	if animated and wet > 0.0:
		burst = Vector4(point.x, point.y, radius, 1.0)


func finish() -> void:
	# Leave the wet ground under the ending, without another flash or sound.
	intensity = 0.0
	storm = 0.0
	ending_storm = false
	thunder_delay = -1.0
	flash_age = INF
	burst = Vector4.ZERO
	sky.set_shader_parameter("burst", burst)
	sky.set_shader_parameter("lightning", Vector2.ZERO)
	_update_density()
	_mix()
	set_process(false)


func _refresh() -> void:
	animated = not display.reduce_effects and display.quality > display.Quality.LOW
	if not animated:
		burst = Vector4.ZERO
		flash_age = INF
		sky.set_shader_parameter("burst", burst)
		sky.set_shader_parameter("lightning", Vector2.ZERO)
	_update_density()


func _update_density() -> void:
	var count := roundi(intensity * DROPS[display.quality]) if animated else 0
	multimesh.visible_instance_count = count
	visible = count > 0


func set_stage(stage: float, break_strength := 0.0, silence := 0.0) -> void:
	# Stage 2 is the Drencher, 3 the Rainkeeper, 3.9 the last half-minute.
	var before := wet
	rest = break_strength
	hush = silence
	if stage < 3.0 or stage >= 3.9:
		ending_storm = false
	intensity = (0.04 * smoothstep(0.85, 1.45, stage) + 0.22 * smoothstep(1.45, 2.1, stage)
		+ 0.74 * smoothstep(2.05, 3.0, stage)) * (1.0 - smoothstep(3.24, 3.9, stage))
	var night = lantern.get_parent().night
	if night.sky == night.Skies.STORM:
		intensity = maxf(intensity, 0.26 * (1.0 - smoothstep(1.6, 2.1, stage)))
	intensity *= 1.0 - maxf(rest, hush)
	storm = smoothstep(2.28, 2.98, stage) * (1.0 - smoothstep(3.26, 3.72, stage))
	storm *= 1.0 - maxf(rest, hush)
	wind_gain = (1.0 - smoothstep(3.72, 3.9, stage)) * (1.0 - 0.78 * rest) * (1.0 - hush)
	# The forest holds still before the last arrival. Let dawn stir it again.
	drift_speed = wind_gain + smoothstep(4.0, 4.8, stage)
	wet = smoothstep(1.48, 2.72, stage) * (1.0 - 0.32 * smoothstep(3.42, 4.0, stage))
	if before == 0.0 and wet > 0.0:
		_cache_lights()
	if storm == 0.0 and not ending_storm:
		flash_age = INF
		next_flash = 3.5
		thunder_delay = -1.0
		thunder.stop()
		sky.set_shader_parameter("lightning", Vector2.ZERO)
	if stage == 0.0:
		clock = 0.0
		rain_clock = 0.0
		gust = 0.0
		next_drip = 1.2
		burst = Vector4.ZERO
		sky.set_shader_parameter("burst", burst)
	sky.set_shader_parameter("wet", wet)
	rain.set_shader_parameter("wet", wet)
	_update_density()
	set_process(wet > 0.0 or intensity > 0.0)
	_mix()


func _mix() -> void:
	var gain: float = audio.gain(&"ambience") if lantern.running else 0.0
	if gain == 0.0:
		rainfall.stop()
		thunder.stop()
		return
	var level := gain * (0.5 if audio.duck_left > 0.0 else 1.0)
	thunder.volume_linear = level * lerpf(0.82, 0.42, distance)
	if intensity == 0.0:
		rainfall.stop()
		return
	rainfall.volume_linear = level * sqrt(intensity) * (0.22 + absf(gust) * 0.14)
	if not rainfall.playing and AudioServer.get_driver_name() != "Dummy":
		rainfall.play()
		rainfall.stream_paused = get_tree().paused


func last_strike() -> void:
	# Reuse an overlapping flash and its delayed thunder instead of doubling it.
	if storm > 0.0 and not ending_storm:
		strike()
		ending_storm = true


func strike(source_x := -1.0) -> void:
	if ending_storm or storm <= 0.0 or flash_age < 3.0 or thunder_delay >= 0.0:
		return
	distance = clampf(rng.randf_range(0.08, 0.83) + 1.0 - storm, 0.0, 1.0)
	flash_side = rng.randf_range(0.06, 0.94) if source_x < 0.0 else clampf(source_x, 0.06, 0.94)
	flash_age = 0.0
	thunder_delay = lerpf(0.7, 3.2, distance)
	next_flash = rng.randf_range(11.0, 23.0) / maxf(0.42, storm)


func _advance_storm(delta: float) -> void:
	if not ending_storm:
		next_flash -= delta
		if next_flash <= 0.0 and audio.duck_left <= 0.0:
			strike()
	flash_age += delta
	if thunder_delay >= 0.0:
		thunder_delay -= delta
		if thunder_delay <= 0.0:
			thunder_delay = -1.0
			if audio.gain(&"ambience") > 0 and AudioServer.get_driver_name() != "Dummy":
				thunder.pitch_scale = rng.randf_range(0.86, 1.06)
				thunder.play()
	if animated:
		var glow := smoothstep(0.0, 0.13, flash_age) * (1.0 - smoothstep(0.13, 0.96, flash_age))
		if distance < 0.4:
			glow += 0.24 * smoothstep(0.43, 0.59, flash_age) * (1.0 - smoothstep(0.59, 1.16, flash_age))
		sky.set_shader_parameter("lightning", Vector2(flash_side, glow * (1.0 - 0.65 * distance)))


func _process(delta: float) -> void:
	clock += delta * drift_speed
	# Falling rain keeps its speed as the water below settles.
	rain_clock += delta
	gust = (sin(rain_clock * 0.63) * 0.29 + sin(rain_clock * 1.07) * 0.16 - 0.14) * intensity
	if storm > 0.0 or thunder_delay >= 0.0:
		_advance_storm(delta)
	if intensity > 0.0 or thunder.playing:
		_mix()
	if intensity > 0.0 or rest > 0.0:
		next_drip -= delta
		if next_drip <= 0.0:
			next_drip = rng.randf_range(1.2, 4.7)
			if audio.duck_left <= 0.0 and wind_gain > 0.15:
				audio.play(&"drip", Vector2(rng.randf(), rng.randf()) * get_viewport_rect().size, rng.randf_range(0.78, 1.18))
	if not animated:
		return
	var light := Vector3(lantern.position.x, lantern.position.y, 0.68 + lantern.brightness * 0.16)
	if visible:
		rain.set_shader_parameter("seconds", rain_clock)
		rain.set_shader_parameter("gust", gust)
		rain.set_shader_parameter("wick", light)
	if wet > 0.0:
		sky.set_shader_parameter("water_time", clock)
		sky.set_shader_parameter("wick", light)
		if burst.w > 0.0:
			burst.w = maxf(0.0, burst.w - delta * 3.0)
			sky.set_shader_parameter("burst", burst)
