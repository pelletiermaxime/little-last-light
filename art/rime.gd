extends Node2D

const GLOW := preload("res://art/glow.svg")
const SPARK := preload("res://art/rime_spark.svg")
const SKY := Color("#84eeff")
const PALE := Color("#e2ffff")
static var coatings := {}

var sprite: Node2D
var radius: float
var locked := false
var back := Node2D.new()
var sparks := Node2D.new()
var clock := 0.0
var until_draw := 0.0
@onready var display := get_node("/root/DisplaySettings")


func setup(actor: Node2D, size: float) -> void:
	sprite = actor
	radius = size
	show_behind_parent = sprite.show_behind_parent
	back.z_index = -1
	back.draw.connect(_backdrop)
	add_child(back)
	sparks.draw.connect(_glints)
	add_child(sparks)
	clock = get_instance_id() % 97 / 61.0
	display.changed.connect(_settings)


func set_status(active: bool, frozen: bool) -> void:
	visible = active
	locked = frozen
	_settings()
	var cold := (1.0 if frozen else 0.85) if active else 0.0
	if sprite.has_method("set_rime"):
		sprite.set_rime(cold)
	else:
		sprite.material = _coating(cold) if active else null
	if active:
		back.queue_redraw()
		queue_redraw()
		sparks.queue_redraw()


func _settings() -> void:
	set_process(visible and not display.reduce_effects and display.quality != display.Quality.LOW)


func _coating(cold: float) -> ShaderMaterial:
	# Share the four material variants across the entire swarm.
	var thickness := 6.0 if radius > 35 else 4.5
	var key := Vector2(thickness, cold)
	if not coatings.has(key):
		var coat := ShaderMaterial.new()
		coat.shader = preload("res://art/rime.gdshader")
		coat.set_shader_parameter("thickness", thickness)
		coat.set_shader_parameter("cold", cold)
		coatings[key] = coat
	return coatings[key]


func _process(delta: float) -> void:
	clock += delta
	until_draw -= delta
	if until_draw <= 0:
		until_draw = 1.0 / 24.0
		sparks.queue_redraw()


func _glints() -> void:
	var size := Vector2.ONE * maxf(12.0, radius * 0.42)
	for i in (12 if radius > 35 else 5):
		var t := fposmod(0.43 * i + clock * 0.63, 1.0)
		var p := Vector2.from_angle(i * 2.4) * radius * (0.73 + t * 0.40)
		p.y += radius * (t * t - 0.35)
		sparks.draw_texture_rect(SPARK, Rect2(p - size / 2, size), false, Color(Color.WHITE, sin(t * PI)))


func _shell() -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 10:
		points.append(Vector2.from_angle(i * TAU / 10.0) * radius * (1.14 if i % 2 else 1.09))
	return points


func _backdrop() -> void:
	var size := Vector2.ONE * radius * (3.42 if locked else 2.8)
	var tint := Color("#4eacff", 0.85) if locked else Color("#66c8ff", 0.48)
	back.draw_texture_rect(GLOW, Rect2(-size / 2, size), false, tint)
	if locked:
		back.draw_colored_polygon(_shell(), Color("#285ea0"))


func _draw() -> void:
	if not locked:
		return
	var points := _shell()
	draw_colored_polygon(points, Color("#7ccaff", 0.16))
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		var inner := a * (0.66 if i % 2 == 0 else 0.85)
		draw_colored_polygon([a, b, inner], Color(SKY if i % 3 else PALE, 0.33 + 0.10 * (i % 3)))
		draw_line(a, b, PALE if i % 2 else SKY, maxf(1.1, radius * 0.041), true)
		if i > 0 and i < 5:
			var base := a * 0.89
			var side := Vector2.RIGHT * radius * 0.055
			var tip := base + Vector2.DOWN * radius * (0.17 + i % 3 * 0.11)
			draw_colored_polygon([base - side, base, tip], PALE)
			draw_colored_polygon([base + side, base, tip], SKY)
