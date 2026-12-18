extends Node2D

const GLOW := preload("res://art/glow.svg")
const INK := Color("#100b1c")
const BARK := Color("#402639")
const RIDGE := Color("#8e524c")
const COAL := Color("#ff5921")
const GOLD := Color(1.6, 0.94, 0.29)
const COUNT := 10
var head := Vector2.ZERO
var spine: Array[Vector2] = []
var facing := 1.22
var charge := 0.0
var leap := 0.0
var eyes := 0.0
var landing: Array[Vector2] = []
var approach := 0.0
var clock := 0.0
@onready var display := get_node("/root/DisplaySettings")


func _ready() -> void:
	rest()


func rest() -> void:
	charge = 0
	leap = 0
	eyes = 0
	landing.clear()
	spine.resize(COUNT)
	_curl()
	queue_redraw()


func _process(delta: float) -> void:
	if display.reduce_effects:
		return
	clock += delta
	queue_redraw()


func _curl() -> void:
	for i in COUNT:
		var angle := 1.25 - 0.56 * i
		var p := Vector2(cos(angle) * 16, sin(angle) * 15)
		if i == 0:
			p.y -= 5.5 * eyes
		if landing.is_empty():
			spine[i] = p
		else:
			# Tuck the head in first, then wrap the rest of the tail around the stump.
			var start := i * 0.009
			var t := smoothstep(start, start + 0.085, charge)
			spine[i] = landing[i].bezier_interpolate(landing[i] * 0.5, p.rotated(-1.1), p, t)
	head = spine[0]
	facing = lerp_angle(approach, 1.22, smoothstep(0, 0.09, charge)) if not landing.is_empty() else 1.22


func sleeping(amount: float) -> void:
	charge = amount
	eyes = smoothstep(0.76, 1.0, charge)
	if charge >= 0.17:
		landing.clear()
	leap = 0
	_curl()
	queue_redraw()


func wake(direction: Vector2, t: float) -> void:
	charge = 1
	eyes = 1
	facing = lerp_angle(1.22, direction.angle(), smoothstep(0, 1, t))
	head = Vector2(5, 9).lerp(Vector2.ZERO, t)
	spine[0] = head
	leap = t * 0.3
	queue_redraw()


func fly(point: Vector2, t: float) -> void:
	if head.distance_to(point) > 0.01:
		facing = head.direction_to(point).angle()
	head = point
	leap = 0.3 + 0.7 * smoothstep(0, 0.13, t) * (1 - smoothstep(0.87, 1.0, t))
	spine[0] = head
	for i in range(1, COUNT):
		var back := spine[i - 1].direction_to(spine[i])
		spine[i] = spine[i - 1] + back * (10 - 0.35 * i)
	if t >= 1:
		landing = spine.duplicate()
		approach = facing
	queue_redraw()


func _light(p: Vector2, r: float, color: Color) -> void:
	draw_texture_rect(GLOW, Rect2(p - Vector2.ONE * r, Vector2.ONE * r * 2), false, color)


func _plate(points: PackedVector2Array, fill: Color, stroke := 1.2) -> void:
	draw_colored_polygon(points, fill)
	if stroke > 0:
		points.append(points[0])
		draw_polyline(points, INK, stroke, true)


func _draw() -> void:
	if spine.is_empty():
		return
	# A split, charred stump stays behind when the creature leaps away.
	var breath := sin(clock * 3.2)
	_light(Vector2(0, 5), 38, Color(0.04, 0.02, 0.07, 0.94))
	for i in 7:
		draw_set_transform(Vector2.ZERO, i * TAU / 7)
		_plate([Vector2(5,-7), Vector2(13,-5), Vector2(18,2), Vector2(8,4)], BARK)
		draw_line(Vector2(9,-4), Vector2(15,0), RIDGE, 1.4, true)
	draw_set_transform(Vector2.ZERO)
	draw_circle(Vector2.ZERO, 12, INK, true, -1, true)
	draw_arc(Vector2.ZERO, 10, 0.2, 5.96, 24, RIDGE, 2, true)
	draw_arc(Vector2.ZERO, 7, 2.7, 8.2, 19, COAL, 1.5, true)
	_light(Vector2.ZERO, 21, Color(1.0, 0.23, 0.05, 0.65 + breath * 0.16))
	_plate([Vector2(0,-6), Vector2(3,0), Vector2(0,4), Vector2(-3,0)], GOLD, 0)
	for i in range(COUNT - 1, 0, -1):
		var axis := spine[i].direction_to(spine[i - 1])
		var p := spine[i] + axis.orthogonal() * sin(clock * 5 - i * 0.48) * (0.55 + leap)
		var size := (1.0 - i * 0.047) * (1.0 + leap * 0.43)
		var fire := smoothstep(0.0, 1.0, charge * COUNT - (COUNT - 1 - i))
		var glow := COAL.lerp(GOLD, fire)
		_light(p, 13 * size, Color(1.2, 0.27, 0.02, fire * 0.89))
		draw_set_transform(p, axis.angle(), Vector2.ONE * size)
		for side in [-1, 1]:
			var foot := Vector2(-6 + 1.5 * sin(clock * 10 - i), side * 8)
			draw_line(Vector2(1, 2 * side), foot, INK, 2.6, true)
			draw_line(Vector2(0, 3 * side), foot, RIDGE, 1, true)
		draw_circle(Vector2.ZERO, 6.2, INK, true, -1, true)
		draw_circle(Vector2.ZERO, 5, BARK.lerp(COAL, fire), true, -1, true)
		_plate([Vector2(3,0), Vector2(0,6), Vector2(-6,7), Vector2(-4,0), Vector2(-6,-7), Vector2(0,-6)], BARK)
		draw_polyline([Vector2(-4,-5), Vector2(1,0), Vector2(-4,5)], RIDGE.lerp(glow, fire), 1.65, true)
		draw_set_transform(Vector2.ZERO)
	var scale_now := 1.0 + leap * 0.38 + 0.035 * breath
	var p := head + Vector2(0, (1.0 - leap) * breath)
	_light(p, 25 * scale_now, Color(1.35, 0.28, 0.025, 0.36 + eyes * 0.58))
	draw_set_transform(p, facing, Vector2.ONE * scale_now)
	draw_circle(Vector2.ZERO, 10.6, INK, true, -1, true)
	draw_circle(Vector2.ZERO, 9.1, BARK, true, -1, true)
	var blink := 1.0 - smoothstep(0.986, 1, cos(clock * 3.5)) * (1 - leap) if not display.reduce_effects else 1.0
	for side in [-1, 1]:
		draw_set_transform(p, facing, Vector2(scale_now, side * scale_now))
		_plate([Vector2(-2,8),Vector2(-9,12),Vector2(-7,9),Vector2(-13,8),Vector2(-6,3)], BARK)
		draw_line(Vector2(-4,7), Vector2(-10,8), COAL, 1.6, true)
		var jaw := Vector2(11, 2 + 3 * leap)
		_plate([Vector2(4,8),Vector2(8,9),jaw,Vector2(7,5)], RIDGE)
		draw_line(Vector2(8,7), jaw, GOLD, 1.2, true)
		_plate([Vector2(-7,0),Vector2(-6,6),Vector2(-1,10),Vector2(3,8),Vector2(0,3)], RIDGE)
		draw_polyline([Vector2(-5,2),Vector2(-3,6),Vector2(0,8)], COAL, 1.5, true)
		draw_circle(Vector2(4,4.2), 3.85, INK, true, -1, true)
		var open := blink * eyes
		if open < 0.15:
			draw_polyline([Vector2(3,2),Vector2(4,4.2),Vector2(3,6.4)], GOLD, 1.3, true)
		else:
			draw_circle(Vector2(4.1,4.2), 2.66 * open, GOLD, true, -1, true)
			draw_circle(Vector2(5,4.2), 1.42 * open, INK, true, -1, true)
			draw_circle(Vector2(4,4.9), 0.78 * open, Color.WHITE)
	draw_set_transform(p, facing, Vector2.ONE * scale_now)
	_plate([Vector2(-8,0), Vector2(-4,-2.5), Vector2(0,0), Vector2(-4,2.5)], COAL.lerp(GOLD, eyes))
	draw_line(Vector2(7,0), Vector2(9,0), COAL, 1.8, true)
