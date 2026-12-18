extends Node2D

const GLOW := preload("res://art/glow.svg")
const INK := Color("#100b19")
const BARK := Color("#30202b")
const RIDGE := Color("#62404a")
const EDGE := Color("#ba7555")
const COAL := Color("#ff5723")
const HEART := Color(1.7, 1.09, 0.28)
const COUNT := 7
var spine: Array[Vector2] = []
var clock := 0.0
var beat := 0.0
var hot := 0.0
var motion := true
var portrait := false
@onready var boss = get_parent()


func _ready() -> void:
	if portrait:
		return
	var back: Vector2 = boss.target.position.direction_to(boss.position)
	for i in COUNT:
		spine.append(boss.position + back * i * 24)


func advance(delta: float) -> void:
	motion = not boss.display.reduce_effects
	clock += delta
	beat = sin(clock * 4) if motion else 0.0
	hot = maxf(0.42 if boss.rage else 0.0, boss.charge)
	spine[0] = boss.position
	for i in range(1, COUNT):
		var axis := spine[i - 1].direction_to(spine[i])
		if axis.is_zero_approx():
			axis = -boss.heading
		spine[i] = spine[i - 1] + axis * (24 - 0.9 * i)
	queue_redraw()


func _glow(point: Vector2, radius: float, tint: Color) -> void:
	draw_texture_rect(GLOW, Rect2(point - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, tint)


func _plate(coords: Array, color: Color, rim := INK, width := 2.0) -> void:
	var outline := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		outline.append(Vector2(coords[i], coords[i + 1]))
	draw_colored_polygon(outline, color)
	if width > 0:
		outline.append(outline[0])
		draw_polyline(outline, rim, width, true)


func _draw() -> void:
	if portrait:
		draw_set_transform(Vector2.ZERO, PI / 2)
		_mask(Vector2.ZERO, PI / 2, 1, 0)
		return
	if not is_node_ready() or spine.is_empty():
		return
	var root: Vector2 = boss.position
	var reveal := smoothstep(0.0, 0.83, boss.ARRIVAL - boss.arrival_remaining)
	var ash: float = boss.ash / boss.BURNOUT
	var axis: Vector2 = boss.heading
	var sway := sin(clock * 6.5) if motion else 0.0
	_glow(Vector2.ZERO, 103 + hot * 14, Color(1.35, 0.18, 0.02, (0.48 + hot * 0.42) * (1 - ash)))
	for i in range(COUNT - 1, -1, -1):
		var point := spine[i] - root
		var facing := axis if i == 0 else spine[i].direction_to(spine[i - 1])
		var size := 1.0 if i == 0 else 0.94 - i * 0.105
		var loss := smoothstep((COUNT - i - 1) * 0.091, 0.91 - i * 0.085, ash)
		if loss >= 1:
			continue
		point += facing.orthogonal() * (i * 0.6 * sin(clock * 4.0 - i) if motion else 0.0)
		var scale_now := size * (0.3 + 0.7 * reveal) * (1.0 - loss)
		var angle := facing.angle() + 1.6 * loss
		_glow(point + Vector2(0, 10), 86 * scale_now, Color(0.03, 0.005, 0.035, 0.93))
		draw_set_transform(point, angle, Vector2.ONE * scale_now)
		if i > 0:
			_segment(i, point, angle, scale_now)
		else:
			_mask(point, angle, scale_now, sway)
		draw_set_transform(Vector2.ZERO)
		if motion:
			_sparks(point, i, ash)


func _segment(index: int, point: Vector2, angle: float, size: float) -> void:
	var flare := maxf(hot, 0.45 + beat * 0.2)
	_glow(Vector2.ZERO, 68, Color(1.3, 0.23, 0.03, flare))
	draw_circle(Vector2.ZERO, 26, COAL)
	draw_circle(Vector2.ZERO, 17, HEART)
	for side in [-1, 1]:
		var step := sin(clock * 10 - index * 1.7 + side) if motion else 0.0
		draw_set_transform(point, angle, Vector2(size, size * side))
		# Split limbs rake the ground in a wave down the spine.
		var reach := -31 + 9 * step
		_plate([4,16, -8,39, reach,52, reach-11,47, reach-1,45, -17,34, -14,13], BARK)
		draw_polyline([Vector2(1,20), Vector2(-11,37), Vector2(reach,48)], EDGE, 2, true)
		_plate([13,3, 20,17, 9,31, -19,41, -13,30, -23,32, -15,12, 2,2], BARK)
		_plate([11,7, 15,17, 5,28, -13,36, 2,23], RIDGE, INK, 0)
		draw_polyline([Vector2(14,9), Vector2(9,22), Vector2(-7,31)], EDGE, 1.9, true)
		_plate([0,7, -3,18, -13,25, -6,15], COAL, INK, 0)
	draw_set_transform(point, angle, Vector2.ONE * size)
	_plate([15,0, 0,11, -24,6, -34,0, -18,-8, 1,-11], INK)
	_plate([10,0, -3,4, -22,0, -3,-4], HEART if boss.rage else COAL, INK, 0)


func _mask(point: Vector2, angle: float, size: float, sway: float) -> void:
	# Hollow tree rings frame the furnace. Two hinged roots close like mandibles.
	var open := 0.08 * sway + 0.32 * hot
	var gold := COAL.lerp(HEART, hot)
	draw_circle(Vector2(-6,0), 46, INK)
	draw_circle(Vector2(-6,0), 39 + 1.5 * beat, COAL)
	draw_circle(Vector2(-6,0), 29, Color("#7b1923"))
	draw_circle(Vector2(-6,0), 22, HEART)
	_glow(Vector2(-4,0), 80, Color(1.2, 0.35, 0.024, 0.6 + 0.34 * hot))
	for side in [-1, 1]:
		draw_set_transform(point, angle, Vector2(size, size * side))
		_plate([-9,22, -34,32, -60,53, -49,36, -76,41, -54,24, -64,19, -26,9], BARK)
		_plate([-14,22, -37,30, -63,36, -44,26, -53,22, -28,19], RIDGE, INK, 0)
		draw_polyline([Vector2(-24,18), Vector2(-40,23), Vector2(-61,34)], gold, 2, true)
		_plate([-6,31, -15,52, -36,67, -29,50, -48,57, -33,38, -37,30], BARK)
		_plate([-12,34, -17,48, -31,60, -23,43], EDGE, INK, 0)
		var pivot := point + Vector2(6, side * 27).rotated(angle) * size
		draw_set_transform(pivot, angle + open * side, Vector2(size, size * side))
		_plate([-9,-9, 10,-15, 31,-12, 49,-20, 42,-4, 29,7, 7,15, -11,8], BARK, INK, 3)
		_plate([0,4, 19,1, 42,-13, 32,-1, 17,8, 3,11], RIDGE, INK, 0)
		_plate([8,-10, 28,-8, 43,-16, 31,-5, 23,-5, 17,-1], gold, INK, 0)
		draw_polyline([Vector2(10,11), Vector2(30,3), Vector2(43,-11)], EDGE, 1.7, true)
		draw_set_transform(point, angle, Vector2(size, size * side))
		_plate([-42,3, -27,13, -30,23, -9,39, 15,33, 29,18, 12,5, -8,14, -18,1], BARK, INK, 3)
		_plate([-27,17, -8,33, 13,29, 21,21, 1,25], RIDGE, INK, 0)
		draw_polyline([Vector2(-21,26), Vector2(-7,36), Vector2(10,32)], EDGE, 2, true)
		_plate([-18,18, -2,19, 13,14, 1,24, -9,24], gold, INK, 0)
		_plate([-15,1, 5,4, 31,11, 18,26, 7,26, 0,12], INK)
		_plate([9,20, 14,8, 24,5, 19,17, 14,21], COAL, INK, 0)
		_plate([12,19, 16,9, 22,7, 18,15], Color(2.2, 1.85, 0.76), INK, 0)
		_glow(Vector2(16,14), 17, Color(1.4, 0.36, 0.04, 0.74))
	draw_set_transform(point, angle, Vector2.ONE * size)
	_plate([-41,0, -19,-11, -5,-7, 4,0, -5,7, -19,11], BARK)
	_plate([-28,0, -16,-4, -7,0, -16,4], HEART, INK, 0)
	_plate([17,0, 28,-8, 41,-3, 44,0, 41,3, 28,8], BARK)
	draw_line(Vector2(23,0), Vector2(37,0), gold, 2.4, true)


func _sparks(point: Vector2, index: int, ash: float) -> void:
	for j in 6:
		var seed_angle := index * 2.5 + j * 1.15
		var t := fposmod(clock * 0.94 + j * 0.49 + index * 0.12, 1.0)
		var ember := point + Vector2.from_angle(seed_angle) * (28 + 33 * t + 80 * ash) - Vector2(0, t * 32)
		draw_line(ember, ember + Vector2(-2, 4), Color(1.4, 0.57 + 0.28 * t, 0.05, 1.0 - t), 1.8, true)
