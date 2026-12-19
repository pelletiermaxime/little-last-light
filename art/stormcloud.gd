extends Node2D
## Shared by the battlefield and the workshop. The caller owns the clock.
const ART := preload("res://art/stormglass.gd")
const FLIGHT := 0.48
const HOP := 0.085
const RAIN_SPEED := 3.7
const LANDING := 0.88
const BLUE := Color("#78bdff")
var origin: Vector2
var sky: Vector2
var age: float
var radius: float
var duration: float
var path: PackedVector2Array
var bolt_age: float
var motion: bool
var cloud := Sprite2D.new()
var core := Node2D.new()
@onready var display := get_node("/root/DisplaySettings")


func _ready() -> void:
	z_index = 2
	var mist := ShaderMaterial.new()
	mist.shader = preload("res://art/stormcloud.gdshader")
	mist.set_shader_parameter("mist", preload("res://art/canopy_noise.tres"))
	cloud.texture = ART.GLOW
	cloud.material = mist
	add_child(cloud)
	add_child(core)
	core.draw.connect(ART.crystal.bind(core))


func pose(source: Vector2, elapsed: float, reach: float, life: float, hits: PackedVector2Array, since_bolt: float) -> void:
	origin = source
	age = elapsed
	radius = reach
	duration = life
	path = hits
	bolt_age = since_bolt
	motion = not display.reduce_effects and display.quality != display.Quality.LOW
	var lift := minf(radius + 2, 87.0)
	# The attack stays centered on the target, even at the top edge.
	sky = Vector2.UP * minf(lift, maxf(0, global_position.y - 42.0) / maxf(global_scale.y, 0.01))
	cloud.visible = age >= 0
	queue_redraw()
	if age < 0:
		modulate.a = 1.0
		core.scale = Vector2.ONE
		core.position = _flight(1.0 + age / FLIGHT)
		return
	var flash := maxf(0, 1.0 - bolt_age * 4.8) if motion else 0.0
	var swell := smoothstep(0, 0.22, age) if motion else 1.0
	modulate.a = 1.0 - smoothstep(duration - 0.36, duration, age)
	core.position = sky + Vector2(0, 2.5 * sin(age * 5) if motion else 0.0)
	core.scale = Vector2.ONE * (0.88 + flash * 0.52)
	cloud.position = core.position - Vector2(0, 10)
	cloud.scale = Vector2(144, 72) / cloud.texture.get_size() * (0.12 + 0.88 * swell) * (1.0 + 0.07 * flash)
	cloud.material.set_shader_parameter("age", age + global_position.x * 0.025 if motion else 0.0)
	cloud.material.set_shader_parameter("flash", flash)


func _flight(t: float) -> Vector2:
	return origin.lerp(sky, t) + Vector2.UP * 54 * sin(PI * t)


func drop_count() -> int:
	return 46 if display.quality == display.Quality.HIGH else 20


func drop_cycle(i: int) -> float:
	return age * RAIN_SPEED + i * 0.617


func landing_point(i: int) -> Vector2:
	return Vector2.from_angle(i * 2.4) * sqrt(float(i) / drop_count()) * radius


func _draw() -> void:
	if age < 0:
		var t := 1.0 + age / FLIGHT
		if not motion:
			draw_line(origin, core.position, BLUE, 1, true)
			return
		draw_arc(origin, 16 + 28 * t, 0, TAU, 40, Color(BLUE, 0.9 * (1 - t)), 2.4, true)
		for i in 20:
			var p := _flight(t * i / 20.0)
			var q := _flight(t * (i + 1) / 20.0)
			var a := (0.25 + i * 0.037) * (1.0 - smoothstep(0.78, 1, t))
			draw_line(p, q, Color(BLUE, a * 0.3), 9, true)
			draw_line(p, q, Color(ART.LIGHT, a), 2.5, true)
			draw_circle(p + Vector2(0, sin(14 * i) * (20 - i) * t), 1.4, Color(BLUE, a))
		return
	var fade := smoothstep(0, 0.25, age)
	var extent := Vector2.ONE * radius
	draw_texture_rect(ART.GLOW, Rect2(-extent, extent * 2), false, Color(BLUE, fade * 0.3))
	draw_arc(Vector2.ZERO, radius, -PI/2, -PI/2 + TAU * (1.0 - age / duration), 64, Color(BLUE, 0.52 * fade), 1.4, true)
	if motion:
		for i in drop_count():
			var t := fmod(drop_cycle(i), 1.0)
			var ground := landing_point(i)
			var p := Vector2(ground.x * 0.72 + 7, sky.y + 3).lerp(ground, t)
			if t < LANDING:
				draw_line(p, p + Vector2(-1, 7), Color(BLUE, 0.62 * fade), 1.2, true)
			else:
				draw_line(ground - Vector2(2, 0), ground + Vector2(2, 0), Color(ART.LIGHT, 0.45 * fade), 1, true)
	var start := core.position
	for i in path.size():
		var delay := mini(i, 2) * HOP + maxi(0, i - 2) * 0.022
		var alpha := clampf(1.0 - (bolt_age - delay) / 0.21, 0, 1)
		if motion and bolt_age >= delay and alpha > 0:
			ART.arc(self, start, path[i], int(age * 27) + i, alpha)
			draw_circle(path[i], 4.2 * alpha, ART.LIGHT, true, -1, true)
		elif not motion and bolt_age < 0.24:
			draw_line(start, path[i], Color(ART.LIGHT, 0.75), 1.3, true)
		start = path[i]
