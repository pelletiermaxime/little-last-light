extends Node2D

const GLOW := preload("res://art/glow.svg")
const INK := Color("#130f20")
const HOT := Color(1.45, 0.32, 0.04)
const GOLD := Color(1.5, 0.8, 0.19)
const SUN := Color(1.8, 1.46, 0.83)
var beam := Sprite2D.new()
var paint := ShaderMaterial.new()
var time := 0.0
var tip := Vector2.ZERO
var core := Vector2.ZERO
var heat := 0.0
var bloom := 0.0
var motion := false
var power := 1.0


func _ready() -> void:
	z_index = 2
	paint.shader = preload("res://art/furnace.gdshader")
	paint.set_shader_parameter("lance", true)
	paint.set_shader_parameter("smoke", preload("res://art/canopy_noise.tres"))
	beam.texture = GLOW
	beam.material = paint
	beam.show_behind_parent = true
	beam.hide()
	add_child(beam)


func refresh() -> void:
	var tower := get_parent()
	motion = tower.visual.motion
	power = tower.peak / 2.8
	var point := Vector2.INF
	if is_instance_valid(tower.lock):
		point = to_local(tower.lock.global_position)
	pose(tower.visual.clock, maxf(tower.focus, tower.retained), tower.opening, point)


func pose(clock: float, focus: float, opened: float, endpoint := Vector2.INF) -> void:
	time = clock
	heat = focus
	bloom = opened
	core = Vector2(0, -4.5 * bloom + sin(time * 3) * 0.7)
	beam.visible = endpoint.is_finite()
	if beam.visible:
		tip = endpoint
		var axis := tip - core
		beam.rotation = axis.angle()
		beam.position = core + axis * 0.5
		beam.scale = Vector2(axis.length(), 66) / GLOW.get_size()
		paint.set_shader_parameter("seconds", time * 1.5)
		paint.set_shader_parameter("radius", 4.5 + 15 * heat * power)
		paint.set_shader_parameter("opacity", minf(1, bloom * 2))
	queue_redraw()


func _glow(point: Vector2, radius: float, color: Color) -> void:
	draw_texture_rect(GLOW, Rect2(point - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, color)


func _draw() -> void:
	if beam.visible:
		_impact()
	_glow(Vector2(0, 7), 34, INK)
	_glow(core, 35 + heat * 39, Color(HOT, 0.33 + heat * 0.43))
	draw_circle(Vector2.ZERO, 13, INK, true, -1, true)
	draw_arc(Vector2.ZERO, 12, 0, TAU, 48, Color("#b26436"), 1.6, true)
	for i in 3:
		var angle := TAU * i / 3 - PI / 2 + 0.3 * bloom
		draw_set_transform(Vector2.from_angle(angle) * (bloom * 3 + heat), angle)
		_petal()
	draw_set_transform(Vector2.ZERO)
	var radius := 3.8 + bloom * 1.4 + heat * 1.65 + 0.4 * sin(time * 4.3)
	_glow(core, radius * 3, Color(HOT, 0.86))
	for i in 3:
		var a := time * (1 + 1.6 * heat) + TAU * i / 3
		draw_arc(core, radius + 2, a, a + 1.36, 12, GOLD, 1.25, true)
	draw_circle(core, radius + 0.85, HOT, true, -1, true)
	draw_circle(core, radius, GOLD.lerp(SUN, bloom), true, -1, true)
	_glow(core, radius * 1.7, Color(SUN, 0.35 + 0.6 * heat))
	if beam.visible:
		draw_line(core, core.lerp(tip, 0.17), SUN, 1.3 + heat * 1.8, true)
	if motion:
		for i in 8:
			var t := fposmod(time * 0.63 + i * 0.31, 1)
			var p := Vector2.from_angle(i * 2.4 + t) * (10 + t * 12) - Vector2(0, t * t * 19)
			draw_circle(p, 0.9, Color(GOLD, sin(t * PI) * (0.35 + bloom * 0.6)))


func _petal() -> void:
	var curl := 1 - bloom
	var point := Vector2(16 + curl * 0.6, -6 + curl * 4)
	var lip := Vector2(10, -5 + curl * 3)
	var tip_edge := Vector2(14, 2 + curl * 2)
	var base := Vector2(1, 9)
	var elbow := Vector2(8, 7)
	var shape := PackedVector2Array([base, Vector2(4, 1), lip, point, tip_edge, elbow])
	draw_colored_polygon(shape, Color("#302031"))
	draw_polyline(shape + PackedVector2Array([base]), INK, 2, true)
	draw_colored_polygon([base, elbow, tip_edge, Vector2(8, 4)], Color("#74404a"))
	draw_colored_polygon([Vector2(4, 1), lip, point, Vector2(9, 1)], Color("#975243"))
	draw_polyline([base, Vector2(4, 1), lip, point], HOT.lerp(GOLD, bloom), 1.3, true)
	draw_polyline([Vector2(5, 6), Vector2(10, 3), Vector2(12, 0)], HOT.lerp(SUN, heat), 1.1, true)
	draw_line(tip_edge, point, Color("#e29b6c"), 0.85, true)


func _impact() -> void:
	var axis := tip - core
	var side := axis.normalized().orthogonal()
	_glow(tip, 22 + 29 * heat, Color(HOT, 0.55 + heat * 0.32))
	_glow(tip, 9 + 11 * heat, GOLD)
	draw_circle(tip, 1.8 + 3.8 * heat, SUN, true, -1, true)
	if not motion:
		return
	# Gold filaments converge, then the molten chips arc away under gravity.
	for i in 10:
		var t := fposmod(time * 1.9 + i * 0.137, 1)
		var spread := (1 + 6 * heat) * sin(PI * t) * sin(i * 23.7 + time * 7)
		var p := core + t * axis + side * spread
		draw_line(p, p + axis * 0.044, Color(SUN, sin(t * PI)), 1.3, true)
	for i in 20:
		var t := fposmod(time * (1.32 + (i % 4) * 0.17) + i * 0.273, 1)
		var flight := Vector2.from_angle(i * 2.4) * (15 + (i % 6) * 7) - Vector2(0, 29)
		var p := tip + (0.42 + heat * 0.58) * (t * flight + Vector2(0, 65 * t * t))
		var tail := (flight + Vector2(0, t * 130)).normalized() * (1.2 + 4 * heat)
		draw_line(p - tail, p, Color(GOLD.lerp(HOT, t), (1 - t) * bloom), 1.6, true)
