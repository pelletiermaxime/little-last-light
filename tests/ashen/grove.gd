extends Node2D

const GLOW := preload("res://art/glow.svg")
const FOREST := preload("res://tests/ashen/grove.png")
const SNAG := preload("res://tests/ashen/snag.svg")
var paint := ShaderMaterial.new()
var ground := Sprite2D.new()
var rumble := AudioStreamPlayer.new()
var clock := 0.0
var fall := 0.0
var next_fall := 9.0
var next_gust := 3.0
var side := 1.0
@onready var audio := get_node("/root/GameAudio")
@onready var display := get_node("/root/DisplaySettings")


func _ready() -> void:
	z_index = -9
	paint.shader = preload("res://tests/ashen/grove.gdshader")
	paint.set_shader_parameter("smoke", preload("res://art/canopy_noise.tres"))
	ground.centered = false
	ground.material = paint
	ground.texture = FOREST
	ground.show_behind_parent = true
	add_child(ground)
	rumble.stream = preload("res://audio/forest/thunder.ogg")
	rumble.pitch_scale = 0.72
	add_child(rumble)
	get_viewport().size_changed.connect(_refresh)
	display.changed.connect(_refresh)
	audio.settings_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	ground.scale = get_viewport_rect().size / FOREST.get_size()
	paint.set_shader_parameter("detail", not display.reduce_effects and display.quality > 0)
	rumble.volume_linear = audio.gain(&"ambience") * 0.29
	queue_redraw()


func _process(delta: float) -> void:
	if not get_parent().lantern.running:
		rumble.stop()
		return
	clock += delta
	paint.set_shader_parameter("seconds", clock)
	if clock >= next_gust:
		audio.play(&"gust", get_viewport_rect().get_center() * Vector2(1.0 + side * 0.72, 1), 0.79)
		next_gust += 10.5
	fall = maxf(0.0, fall - delta)
	if clock >= next_fall:
		side = -side
		next_fall += 22.0
		fall = 2.8
		audio.play(&"branch", _trunk(), 0.69)
		if AudioServer.get_driver_name() != "Dummy":
			rumble.play()
	if not display.reduce_effects and display.quality > 0:
		queue_redraw()


func _trunk() -> Vector2:
	return get_viewport_rect().size * (Vector2(0.036, 0.815) if side < 0 else Vector2(0.964, 0.196))


func _draw() -> void:
	if display.reduce_effects or display.quality == 0:
		return
	var size := get_viewport_rect().size
	var wind := clock * 21.0 + 27.0 * sin(clock * 0.83)
	for i: int in range(55 * display.quality):
		var coal := i % 3 == 0
		var phase := clock * (0.49 + 0.1 * (i % 6)) + i * 2.4
		var speed := 12.0 + i % 8 * 3.4
		var p := Vector2(fposmod(i * 713.4 + wind + 24 * sin(phase), size.x),
				fposmod(i * 137.13 + clock * speed * (-1.6 if coal else 1.0), size.y))
		var alpha := 0.54 + 0.43 * sin(phase * 1.7)
		if coal:
			draw_texture_rect(GLOW, Rect2(p - Vector2.ONE * 10, Vector2.ONE * 20), false, Color(1, 0.21, 0.05, alpha * 0.62))
		var tint := Color(1, 0.52, 0.21, alpha) if coal else Color(0.89, 0.82, 0.77, alpha * 0.43)
		draw_line(p, p + Vector2(2.3 * cos(phase), -2.4 if coal else 1.34), tint, 1.38, true)
	if fall > 0.0:
		_draw_woodfall(2.8 - fall)


func _draw_woodfall(t: float) -> void:
	var stump := _trunk()
	var lean := minf(1.0, t * t * 0.94)
	var fade := smoothstep(0.0, 0.44, t) * smoothstep(0.0, 1.35, fall)
	var angle := -side * lerpf(0.02, 1.52, lean)
	draw_set_transform(stump, angle, Vector2(0.84, 0.80 - lean * 0.21))
	draw_texture_rect(SNAG, Rect2(-85, -232, 176, 240), false, Color(1, 1, 1, fade * 0.84))
	draw_set_transform(Vector2.ZERO)
	if t < 1.03:
		return
	var age := t - 1.03
	var origin := stump + Vector2(-side * 78, 0)
	draw_texture_rect(GLOW, Rect2(origin - Vector2.ONE * 132, Vector2.ONE * 264), false, Color(1, 0.21, 0.04, exp(-age * 2.4)))
	for i in 48:
		var v := Vector2(103.0 * sin(i * 13.2), -38.0 - i % 9 * 19)
		var p := origin + v * age + Vector2(0, 47 * age * age)
		draw_line(p, p + v * 0.033, Color(1, 0.46 + 0.17 * (i % 3), 0.17, fade), 1.6, true)
