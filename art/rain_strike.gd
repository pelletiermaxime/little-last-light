extends Node2D

# The water sits under the swarm. The Rainkeeper draws the precise danger
# boundaries above it. All motion uses the attack clocks, including on pause.
const NOISE := preload("res://art/canopy_noise.tres")
const SPLASH := preload("res://art/splash.svg")
const DOWNPOUR := preload("res://art/downpour.svg")
const FOAM := Color("#ddffff")
const SURF := Color("#62e4fa")
const DEEP := Color("#176fa9")
@onready var boss := get_parent()
@onready var display := get_node("/root/DisplaySettings")
var pools: Array[Sprite2D] = []
var reduced := false


func _ready() -> void:
	z_index = -4
	for i in boss.ENRAGED_STRIKES:
		var pool := Sprite2D.new()
		pool.texture = NOISE
		pool.scale = Vector2.ONE * (2.0 * boss.POOL_RADIUS / NOISE.get_width())
		pool.show_behind_parent = true
		var surface := ShaderMaterial.new()
		surface.shader = preload("res://art/rain_pool.gdshader")
		surface.set_shader_parameter("canopy", NOISE)
		pool.material = surface
		add_child(pool)
		pools.append(pool)
	display.changed.connect(_settings)
	_settings()


func _settings() -> void:
	reduced = display.reduce_effects or display.quality == display.Quality.LOW
	for pool in pools:
		pool.material.set_shader_parameter("reduced", reduced)
	refresh()


func refresh() -> void:
	for i in pools.size():
		var pool := pools[i]
		pool.visible = i < boss.rain_pools.size()
		if pool.visible:
			var data: Dictionary = boss.rain_pools[i]
			pool.global_position = data.point
			pool.self_modulate.a = minf(1.0, data.remaining / 0.5)
			pool.material.set_shader_parameter("age", boss.POOL_DURATION - data.remaining)
	queue_redraw()


func _draw() -> void:
	if reduced:
		return
	for pool in boss.rain_pools:
		var age: float = boss.POOL_DURATION - pool.remaining
		if age < 0.76:
			_splash(to_local(pool.point), age)
	if boss.attack == boss.Attack.WARNING:
		_fall(to_local(boss.mark), 1.0 - boss.remaining / boss.POOL_WARNING)


func _fall(point: Vector2, t: float) -> void:
	draw_circle(point, boss.POOL_RADIUS, Color(DEEP, 0.1 + t * 0.24))
	var head := point + Vector2.UP * (146.0 * (1.0 - t * t * t))
	var width := 7.0 + 16.0 * t
	var length := 57.0 + 167.0 * t * t
	for i in 11:
		var offset := Vector2((i - 5) * width * 0.29, -fmod(i * 37.0 + t * 205.0, 98.0))
		draw_line(head + offset, head + offset + Vector2.UP * (6 + i * 2), Color(SURF, 0.65), 1.5, true)
	var size := Vector2(width * 3.0, length)
	draw_texture_rect(DOWNPOUR, Rect2(head - size * Vector2(0.5, 0.92), size), false)


func _splash(point: Vector2, age: float) -> void:
	# The tall back jets erupt first. Shorter jets break across the front
	# as the wave spreads, then the last beads fall back into the pool.
	for i in 13:
		var front := i >= 7
		var t := (age - (0.055 if front else 0.0)) / (0.47 + 0.095 * cos(i * 3.7))
		if t <= 0.0 or t >= 1.0:
			continue
		var lift := 4.0 * t * (1.0 - t)
		var x := (i - 9.5) / 2.5 if front else (i - 3.0) / 3.0
		var depth := (59.0 if front else -9.0) * (1.0 - x * x)
		var foot := point + Vector2(x * 74.0, depth) * (1.0 - pow(1.0 - t, 2.0))
		var height := (56.0 if front else 91.0) * (1.0 + 0.22 * sin(i * 5.0)) * lift
		var lean := x * (0.51 + t * 0.61) + 0.16 * cos(i * 2.3)
		draw_set_transform(foot, lean, Vector2(-1 if x > 0 else 1, 1))
		draw_texture_rect(SPLASH, Rect2(-32, -height, 64, height), false, Color(Color.WHITE, minf(1.0, lift * 1.5)))
	draw_set_transform(Vector2.ZERO)
	var count := 44 if display.quality == display.Quality.HIGH else 24
	for i in count:
		var t := age / (0.53 + 0.23 * sin(i * 1.41))
		if t >= 1.0:
			continue
		var direction := Vector2.from_angle(i * 2.4)
		var travel := direction * Vector2(127.0, 76.0) * (1.0 - pow(1.0 - t, 2.0))
		var height := 4.0 * t * (1.0 - t) * (72.0 + 49.0 * sin(i * 5.27))
		var tip := point + travel + Vector2.UP * height
		var size := (2.8 + 2.0 * cos(i * 1.15)) * (1.0 - t * t)
		draw_circle(tip, size, SURF, true, -1.0, true)
		draw_circle(tip - Vector2.ONE * size * 0.28, size * 0.62, FOAM)
