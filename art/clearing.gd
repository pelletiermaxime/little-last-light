extends Node2D

# The edge artwork is scenery. Arena bounds and enemy spawns still use the full viewport.
const FOREST := preload("res://art/clearing.png")
const HAZE := preload("res://art/glow.svg")
const SKY := preload("res://art/clearing.gdshader")
const NOISE := preload("res://art/canopy_noise.tres")
const SPARKS := preload("res://art/impact_parts.svg")
const SUNRISE_SECONDS := 3.6 # Resolve with the final note of dawn.ogg.

# Dusk, mist, Drencher, Rainkeeper, Snuffer, dawn. Each neighboring pair
# shares the same light direction so the forest changes without a cut.
const TINT := [
	Vector3(0.76, 0.90, 1.01), Vector3(0.61, 0.72, 0.88), Vector3(0.39, 0.97, 0.98),
	Vector3(0.54, 0.77, 1.03), Vector3(1.10, 0.34, 1.06), Vector3(1.08, 1.04, 1.02),
]
const GLINT := [
	Vector3(0.01, 0.05, 0.09), Vector3(0.06, 0.09, 0.16), Vector3(0.05, 0.19, 0.14),
	Vector3(0.12, 0.16, 0.24), Vector3(0.30, 0.07, 0.31), Vector3(0.20, 0.47, 0.18),
]
const SHAFTS := [
	Vector3(0.035, 0.08, 0.13), Vector3(0.02, 0.035, 0.07), Vector3(0.03, 0.10, 0.10),
	Vector3(0.024, 0.036, 0.047), Vector3(0.09, 0.02, 0.14), Vector3.ZERO,
]
const MIST := [
	Color(0.46, 0.74, 1.0, 0.022), Color(0.56, 0.72, 0.98, 0.13), Color(0.36, 0.86, 0.83, 0.14),
	Color(0.64, 0.75, 0.88, 0.17), Color(0.63, 0.28, 0.88, 0.12), Color(1.0, 0.76, 0.37, 0.15),
]
const DESATURATE := [0.0, 0.12, 0.34, 0.74, 0.13, 0.13]
const DAMP := [0.0, 0.0, 0.67, 0.46, 0.0, 0.0]
const SHADOW := [0.06, 0.33, 0.21, 0.47, 0.59, 0.27]
const FIREFLIES := [1.0, 0.65, 0.24, 0.0, 0.0, 0.0]
@onready var display := get_node("/root/DisplaySettings")
var time := 0.0
var banks: Array[Sprite2D] = []
var sky := ShaderMaterial.new()
var weather := preload("res://art/weather.gd").new()
var atmosphere := preload("res://art/boss_atmosphere.gd").new()
var insects := Node2D.new()
var pollen := Node2D.new()
var lights: Array[Vector2] = []
var firefly_strength := 0.0
var stage := -1.0
var sunrise: Tween
var drencher_end := INF
var rainkeeper_end := INF
var moonlight := Vector2.ZERO


func _ready() -> void:
	z_index = -10
	sky.shader = SKY
	sky.set_shader_parameter("canopy", NOISE)
	material = sky
	add_child(weather)
	for i in range(6):
		var bank := Sprite2D.new()
		bank.texture = HAZE
		bank.rotation = 0.09 * sin(i * 4.0)
		add_child(bank)
		banks.append(bank)
	# Local randomness keeps encounter spawns independent of the artwork.
	var rng := RandomNumberGenerator.new()
	rng.seed = 2002
	for i in 32:
		var x := rng.randf_range(0.035, 0.245)
		lights.append(Vector2(x if i % 2 == 0 else 1.0 - x, rng.randf_range(0.08, 0.94)))
	add_child(insects)
	var highlights := ShaderMaterial.new()
	highlights.shader = preload("res://art/highlights.gdshader")
	highlights.set_shader_parameter("strength", 0.35)
	insects.material = highlights
	insects.draw.connect(_draw_fireflies)
	add_child(atmosphere)
	add_child(pollen)
	pollen.material = highlights
	pollen.draw.connect(_draw_pollen)
	set_stage(0.0)
	get_viewport().size_changed.connect(_refresh)
	display.changed.connect(_refresh)
	display.hdr_changed.connect(_refresh_mist)
	_refresh()


func _refresh() -> void:
	var count: int = 0 if display.reduce_effects else [0, 3, 6][display.quality]
	sky.set_shader_parameter("detail", count > 0)
	insects.visible = count > 0 and firefly_strength > 0.0
	pollen.visible = count > 0 and stage > 4.0
	for i in banks.size():
		banks[i].visible = i < count
		banks[i].scale = get_viewport_rect().size * Vector2(0.84, 0.16 + 0.05 * cos(i)) / HAZE.get_size()
	set_process(count > 0)
	_process(0)
	queue_redraw()


func drencher_defeated(seconds: float) -> void:
	if seconds >= 600.0:
		return
	drencher_end = seconds
	if seconds < 590.0:
		get_node("/root/GameAudio").play(&"moonlight")


func rainkeeper_defeated(seconds: float) -> void:
	if seconds >= 870.0:
		return
	rainkeeper_end = seconds
	weather.last_strike()


func set_night(seconds: float, scale_factor := 1.0) -> void:
	# Twice as fast on short nights via the game's existing encounter clock.
	var index := seconds / 150.0 if seconds < 300.0 else 2.0 + (seconds - 300.0) / 300.0
	# Keep the fades in real seconds. A late win yields to the next arrival.
	var rest := 0.0
	var hush := 0.0
	var cold := 0.0
	if seconds >= drencher_end and seconds < 600.0:
		var age := (seconds - drencher_end) * scale_factor
		rest = smoothstep(0.0, 3.8, age) * (1.0 - smoothstep(40.0, 76.0, age))
		rest *= 1.0 - smoothstep(548.0, 600.0, seconds)
	if seconds >= rainkeeper_end:
		var age := (seconds - rainkeeper_end) * scale_factor
		hush = smoothstep(0.0, 6.0, age)
		cold = hush * (1.0 - smoothstep(11.0, 39.0, age)) * (1.0 - smoothstep(820.0, 870.0, seconds))
	set_stage(minf(index, 4.0), Vector2(rest, cold), hush)


func set_stage(value: float, light := Vector2.ZERO, hush := 0.0) -> void:
	# Changing light over several minutes needs far fewer updates than motion.
	var unchanged := stage == value or (absf(stage - value) < 0.001 and value != floorf(value))
	if unchanged and moonlight == light and weather.hush == hush:
		return
	stage = value
	moonlight = light
	weather.set_stage(value, light.x, hush)
	var night = get_parent().night
	var illumination := light
	if night.sky == night.Skies.MOON:
		illumination.y = maxf(light.y, 0.43 * (1.0 - smoothstep(1.2, 2.0, stage)))
	sky.set_shader_parameter("moonlight", illumination)
	var i := mini(floori(value), 4)
	var blend := smoothstep(0.0, 1.0, value - i)
	sky.set_shader_parameter("tint", TINT[i].lerp(TINT[i + 1], blend))
	sky.set_shader_parameter("glint", GLINT[i].lerp(GLINT[i + 1], blend))
	sky.set_shader_parameter("sunlight", SHAFTS[i].lerp(SHAFTS[i + 1], blend))
	sky.set_shader_parameter("damp", lerpf(DAMP[i], DAMP[i + 1], blend))
	sky.set_shader_parameter("desaturate", lerpf(DESATURATE[i], DESATURATE[i + 1], blend))
	sky.set_shader_parameter("shadow", lerpf(SHADOW[i], SHADOW[i + 1], blend))
	sky.set_shader_parameter("dusk", 1.0 - smoothstep(1.0, 2.0, stage))
	sky.set_shader_parameter("dawn", maxf(0.0, stage - 4.0))
	_refresh_mist()
	firefly_strength = lerpf(lerpf(FIREFLIES[i], FIREFLIES[i + 1], blend), 0.86, light.x)
	if night.sky == night.Skies.FIREFLIES:
		firefly_strength += 0.55 * (1.0 - smoothstep(3.5, 3.9, stage))
	insects.visible = banks[0].visible and firefly_strength > 0.0
	pollen.visible = banks[0].visible and stage > 4.0


func _refresh_mist() -> void:
	var i := mini(floori(stage), 4)
	var blend := smoothstep(0.0, 1.0, stage - i)
	var fog: Color = MIST[i].lerp(MIST[i + 1], blend)
	fog.a *= 1.0 - 0.72 * (moonlight.x + moonlight.y)
	sky.set_shader_parameter("veil", Vector3(fog.r, fog.g, fog.b) * fog.a * 0.56)
	# Linear blending makes pale fog much brighter over dark trees. Ease
	# the correction at sunrise as the ground approaches the fog's color.
	if display.hdr_peak > 0.0:
		fog.a *= lerpf(0.28, 0.56, smoothstep(4.0, 5.0, stage))
	for bank in banks:
		bank.modulate = fog


func show_dawn() -> void:
	if display.reduce_effects:
		set_stage(5.0)
		return
	sunrise = create_tween()
	sunrise.tween_method(set_stage, 4.0, 5.0, SUNRISE_SECONDS)


func reset() -> void:
	atmosphere.reset()
	drencher_end = INF
	rainkeeper_end = INF
	if sunrise:
		sunrise.kill()
		sunrise = null
	set_stage(0.0)


func _process(delta: float) -> void:
	time += delta * weather.drift_speed
	sky.set_shader_parameter("drift", time * 0.005)
	if insects.visible:
		insects.queue_redraw()
	if pollen.visible:
		pollen.queue_redraw()
	var size := get_viewport_rect().size
	for i in banks.size():
		if banks[i].visible:
			var drift := sin(time * 0.072 + i * 2.3)
			var height := fmod(i * 0.38 + 0.12, 1.0)
			banks[i].position = size * Vector2(0.5 + 0.44 * drift, height + 0.03 * sin(time * 0.13 + i))


func _draw_fireflies() -> void:
	var size := get_viewport_rect().size
	var count := 32 if display.quality == display.Quality.HIGH else 16
	for i in count:
		var t := time * (0.58 + 0.09 * (i % 6)) + 17.3 * i
		var amount := smoothstep(-0.18, 1.0, sin(t * 1.73)) * firefly_strength
		if amount < 0.03:
			continue
		var point := lights[i] * size + Vector2(12 * cos(t), 7 * sin(1.4 * t))
		var glow := Color(0.79, 1.0, 0.42).lerp(Color("#ffad38"), moonlight.x)
		glow.a = amount * 0.53
		insects.draw_texture_rect(HAZE, Rect2(point - Vector2.ONE * 15, Vector2.ONE * 30), false, glow)
		insects.draw_circle(point, 1.22 + 0.38 * moonlight.x, Color(1.0, 1.0 - 0.12 * moonlight.x, 0.68 - 0.29 * moonlight.x, amount))


func _draw_pollen() -> void:
	# Staggered loops let the flecks keep rising behind the victory card.
	var size := get_viewport_rect().size
	var count := 108 if display.quality == display.Quality.HIGH else 48
	var strength := smoothstep(4.18, 4.92, stage)
	var tile := SPARKS.get_height()
	for i in count:
		var phase := i * 2.39996
		var age := fposmod(time * (0.014 + 0.004 * (i % 5)) + i * 0.61803, 1.0)
		var x := fposmod(i * 0.41421, 1.0)
		var point := Vector2(x, 1.0 - age) * size
		point += Vector2(18.0 * sin(phase + time * 0.48) + 42.0 * age, 8.0 * sin(time + phase))
		var shimmer := 0.5 + 0.5 * sin(phase + time * (0.9 + 0.19 * (i % 7)))
		var alpha := strength * smoothstep(0.0, 0.14, minf(age, 1.0 - age))
		var radius := (0.8 + (i % 4) * 0.39) * (0.5 + shimmer * 0.5)
		var glow := Vector2.ONE * radius * 7.0
		pollen.draw_texture_rect(HAZE, Rect2(point - glow, glow * 2.0), false, Color(1, 0.55, 0.15, alpha * 0.38))
		pollen.draw_circle(point, radius, Color(1, 0.94, 0.58, alpha * (0.4 + 0.6 * shimmer)), true, -1, true)
		if i % 5 == 0 and shimmer > 0.72:
			var star := Vector2(11, 15) * smoothstep(0.72, 1.0, shimmer)
			pollen.draw_texture_rect_region(SPARKS, Rect2(point - star, star * 2.0),
				Rect2(tile * 3, 0, tile, tile), Color(1, 0.96, 0.76, alpha))


func _draw() -> void:
	var size := get_viewport_rect().size
	# Turn the clearing on portrait displays to preserve the framing around the playfield.
	if size.y > size.x:
		draw_set_transform(Vector2(size.x, 0), PI / 2)
		size = Vector2(size.y, size.x)
	# Cover the edges during the two-pixel impact kick.
	draw_texture_rect(FOREST, Rect2(Vector2.ZERO, size).grow(3), false)
