extends Node2D

const LIFETIME: float = 8.0
const WARNING_TIME: float = 0.6
const RADIUS: float = 25.0
const DAMAGE_PER_SECOND: float = 8.0
const MAX_PUDDLES: int = 64
const WATER = preload("res://art/drencher.gd")
@onready var display := get_node("/root/DisplaySettings")

var target: Node2D
var puddles: Array[Dictionary] = []


func _ready() -> void:
	add_to_group("hazards")
	display.changed.connect(queue_redraw)
	z_index = -1


func leave_puddle(point: Vector2) -> void:
	if puddles.size() >= MAX_PUDDLES:
		puddles.pop_front()
	puddles.append({"point": point, "age": 0.0})
	queue_redraw()


func _process(delta: float) -> void:
	if delta <= 0.0 or is_queued_for_deletion():
		return
	# Overlapping puddles are one hazard, not multiplied damage.
	var exposure := 0.0
	for puddle in puddles:
		var before: float = puddle.age
		puddle.age += delta
		if is_instance_valid(target) and target.global_position.distance_squared_to(puddle.point) <= pow(RADIUS + 10.0, 2):
			exposure = maxf(exposure, maxf(0.0, minf(puddle.age, LIFETIME) - maxf(before, WARNING_TIME)))
	puddles = puddles.filter(func(puddle: Dictionary): return puddle.age < LIFETIME)
	if is_instance_valid(target) and exposure > 0.0:
		target.take_damage(DAMAGE_PER_SECOND * exposure, "drencher", "Water trail")
	queue_redraw()


func _draw() -> void:
	var animated: bool = not display.reduce_effects and display.quality != display.Quality.LOW
	for i in puddles.size():
		var puddle := puddles[i]
		var point := to_local(puddle.point)
		var warning: bool = puddle.age < WARNING_TIME
		var fade := minf(1.0, (LIFETIME - puddle.age) / 2.0)
		var spin: float = puddle.age * 0.68 if animated else 0.0
		draw_set_transform(point, spin)
		draw_texture_rect_region(WATER.ATLAS, Rect2(-Vector2.ONE * RADIUS, Vector2.ONE * RADIUS * 2.0), WATER.region(WATER.Tile.POOL),
			Color(1, 1, 1, (0.22 if warning else 0.87) * fade))
		draw_set_transform(Vector2.ZERO)
		if display.strong_danger_cues:
			draw_arc(point, RADIUS, 0, TAU, 24, Color("#080d13"), 5.0, true)
			draw_arc(point, RADIUS, 0, TAU, 24, Color(1, 1, 1, fade), 2.0, true)
			if not warning:
				draw_line(point - Vector2(6, 6), point + Vector2(6, 6), Color.WHITE, 2.0, true)
				draw_line(point - Vector2(6, -6), point + Vector2(6, -6), Color.WHITE, 2.0, true)
		elif warning:
			draw_arc(point, RADIUS, 0, TAU, 32, Color(0.4, 0.94, 1.0, 0.52), 1.5, true)
		else:
			_draw_bank(i, point, Color(0.4, 0.94, 1.0, fade * 0.87))
		if animated and warning:
			_fall(point, puddle.age / WARNING_TIME)
		elif animated and puddle.age < WARNING_TIME + 0.32:
			var t: float = (puddle.age - WARNING_TIME) / 0.32
			draw_arc(point, 3.0 + 21.0 * t, 0, TAU, 32, Color(0.85, 1, 1, 1.0 - t), 2.0, true)


func _draw_bank(index: int, point: Vector2, color: Color) -> void:
	# Omit the part of each rim submerged in the previous or next active pool.
	# Only immediate neighbors can overlap along a normal stretch of trail.
	var start := 0.0
	var stop := TAU
	for adjacent in range(index - 1, index + 2, 2):
		if adjacent < 0 or adjacent >= puddles.size():
			continue
		var other := puddles[adjacent]
		if other.age < WARNING_TIME:
			continue
		var offset: Vector2 = other.point - puddles[index].point
		var distance := offset.length()
		if distance <= 0.0 or distance >= 2.0 * RADIUS:
			continue
		var cut := acos(distance / (2.0 * RADIUS))
		if stop == TAU and start == 0.0:
			start = offset.angle() + cut
			stop = start + TAU - 2.0 * cut
		else:
			var mid := start + fposmod(offset.angle() - start, TAU)
			if mid - cut > start:
				draw_arc(point, RADIUS, start, minf(stop, mid - cut), 14, color, 1.5, true)
			start = mid + cut
	if stop > start:
		draw_arc(point, RADIUS, start, stop, 26, color, 1.5, true)


func _fall(point: Vector2, t: float) -> void:
	# Peel off both shoulders and meet at the exact pool center as it activates.
	var axis := point.normalized()
	for side in [-1, 1]:
		var drift: Vector2 = axis.orthogonal() * side * (26 + 16 * sin(PI * t)) * (1.0 - t * t)
		var drop := axis * 16.0 * (1.0 - t) + point * t + drift
		var size := Vector2(10, 16) * (0.6 + 0.4 * sin(PI * t))
		draw_set_transform(drop, (point - drop).angle() - PI / 2.0)
		draw_texture_rect_region(WATER.ATLAS, Rect2(-size / 2, size), WATER.region(WATER.Tile.DROP))
	draw_set_transform(Vector2.ZERO)
