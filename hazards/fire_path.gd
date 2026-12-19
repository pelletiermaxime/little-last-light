extends Node2D

# A continuous ribbon left by the head. Even at a crossing it damages only once.
const GLOW := preload("res://art/glow.svg")
const SPACING := 13.0
const LIFE := 4.8
const DPS := 11.0
var points: Array[Vector2] = []
var born: Array[float] = []
var clock := 0.0
var lifetime := LIFE
var extinguished := false
var rage := false
var fire := ShaderMaterial.new()
var crackle: AudioStreamPlayer
@onready var lamp = get_parent().lantern
@onready var display := get_node("/root/DisplaySettings")
@onready var audio := get_node("/root/GameAudio")


func _ready() -> void:
	add_to_group("hazards")
	z_index = -2
	fire.shader = preload("res://art/smolder_fire.gdshader")
	fire.set_shader_parameter("smoke", preload("res://art/canopy_noise.tres"))
	material = fire
	if not ambient_crackle():
		return
	crackle = AudioStreamPlayer.new()
	crackle.stream = preload("res://audio/wick.ogg")
	crackle.pitch_scale = 0.81
	add_child(crackle)
	if AudioServer.get_driver_name() != "Dummy":
		crackle.play()


func ambient_crackle() -> bool:
	return true


func leave(at: Vector2) -> void:
	if points.is_empty():
		points.append(at)
		born.append(clock)
	while points.back().distance_to(at) >= SPACING:
		points.append(points.back().move_toward(at, SPACING))
		born.append(clock)


func radius(age: float) -> float:
	var spread := smoothstep(0.18, 1.85, age)
	return lerpf(9.0, 34.0 if rage else 27.0, spread) * (1 - smoothstep(LIFE - 1.1, LIFE, age))


func _process(delta: float) -> void:
	if not lamp.running or is_queued_for_deletion():
		return
	clock += delta * (6.0 if extinguished else 1.0)
	while not born.is_empty() and clock - born[0] >= lifetime:
		points.pop_front()
		born.pop_front()
	if extinguished and points.is_empty():
		queue_free()
		return
	var near := INF
	for i in points.size():
		var distance := points[i].distance_to(lamp.position)
		near = minf(near, distance - radius(clock - born[i]))
	if is_instance_valid(crackle):
		crackle.volume_linear = audio.gain(&"effects") * 0.32 * (1 - smoothstep(0.0, 270.0, near))
	if not extinguished:
		_burn(delta, near)
	queue_redraw()


func _burn(delta: float, near: float) -> void:
	if near <= 0:
		lamp.take_damage(DPS * delta, "smolder", "Fire trail")


func _draw() -> void:
	fire.set_shader_parameter("seconds", 0.0 if display.reduce_effects else clock)
	for i in points.size():
		var age := clock - born[i]
		var r := radius(age)
		if r < 0.5:
			continue
		var fade := 1.0 - smoothstep(lifetime - 1.4, lifetime, age)
		var rect := Rect2(points[i] - Vector2(1.8, 3.0) * r, Vector2(3.6, 4.8) * r)
		draw_texture_rect(GLOW, rect, false, Color(Color.WHITE, fade))
