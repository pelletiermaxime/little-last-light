extends "res://ashen/grove_enemy.gd"

signal dive

const WINDUP := 0.6
const SHELL := preload("res://ashen/burrower.svg")
const CLAW := preload("res://ashen/claw.svg")
const RECOVERY := 0.65
var age := 0.0
var chase := 0.0
var digging := 0.0
@onready var display := get_node("/root/DisplaySettings")


func _ready() -> void:
	contact_source = "burrower"
	contact_attack = "Chase"
	rime_radius = 30.0
	max_health = 48.0
	speed = 106.0
	turn_speed = 3.2
	contact_damage_per_second = 12.0
	contact_distance = 27.0
	super._ready()


func _process(delta: float) -> void:
	if not frozen and freeze_left <= 0:
		age += delta
		if digging > 0.0 or (age >= RECOVERY + chase and get_tree().get_node_count_in_group("active_tunnels") < 2):
			if digging == 0.0:
				add_to_group("active_tunnels")
			digging += delta
			body.scale = Vector2.ONE * (1.0 - 0.78 * smoothstep(0.0, WINDUP, digging))
			if digging >= WINDUP:
				remove_from_group("active_tunnels")
				dive.emit()
				return
		if digging > 0.0 or not display.reduce_effects:
			body.queue_redraw()
	super._process(delta)


func _move(delta: float, factor: float) -> void:
	# Give the player time to clear the jaws after the initial hit.
	if age >= RECOVERY and digging == 0.0:
		super._move(delta, factor)


func _draw_body() -> void:
	var motion: bool = not display.reduce_effects
	var stride := sin(age * 15.0) if motion else 0.0
	var leap := sin(PI * minf(1.0, age / 0.46)) if motion else 0.0
	var size := 0.94 + leap * 0.22
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var foot := Vector2(-17 + 8 * i, side * 11)
			var knee := foot + Vector2(-3 + stride * side * (1 - i), side * 7)
			var tip := knee + Vector2(-7, side * 3)
			body.draw_polyline([foot, knee, tip], Color("#100d19"), 4, true)
			body.draw_line(knee, tip, Color("#e4ae77"), 1.7, true)
	body.draw_texture_rect(SHELL, Rect2(Vector2(-33, -24) * size, Vector2(60, 48) * size), false)
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector2(5 + stride * side * 1.8, -side * 12) * size
		body.draw_set_transform(shoulder, side * (0.14 - leap * 0.58 + stride * 0.12), Vector2(1, side) * size)
		body.draw_texture_rect(CLAW, Rect2(-7, -17, 34, 27), false)
	body.draw_set_transform(Vector2.ZERO)
	if digging > 0.0:
		var t := digging / WINDUP
		for i in 12:
			var ray := Vector2.from_angle(i * TAU / 12)
			var p := ray * (12 + 22 * t) / body.scale.x
			body.draw_circle(p, 5.0, Color("#754750"))
			body.draw_circle(p - Vector2(0, 2), 2.5, Color("#e3a171"))
