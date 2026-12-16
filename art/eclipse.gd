extends Sprite2D

const SNUFFER := preload("res://art/snuffer.gd")
const TOWER_SCALE := 0.85
const VIOLET := Color("#b38aff")
const PEARL := Color("#f6e6ff")
const FADE := 0.32


func _init() -> void:
	texture = SNUFFER.GLOW
	var disk := ShaderMaterial.new()
	disk.shader = preload("res://art/eclipse.gdshader")
	material = disk
	hide()


func pose(radius: float, age: float, duration: float, beat: float, reduced: bool) -> void:
	visible = age >= 0.0 and age < duration + FADE
	if not visible:
		return
	scale = Vector2.ONE * (radius * 2.3 / texture.get_width())
	material.set_shader_parameter("age", 0.75 if reduced else age)
	material.set_shader_parameter("beat", 0.5 if reduced else beat)
	material.set_shader_parameter("closing", smoothstep(duration, duration + FADE, age))


static func _part(canvas: CanvasItem, center: Vector2, zoom: float, region: Rect2, point: Vector2, size: Vector2, tint := Color.WHITE, angle := 0.0) -> void:
	canvas.draw_set_transform(center + point * zoom, angle, size * zoom)
	canvas.draw_texture_rect_region(SNUFFER.ATLAS, Rect2(-48, -48, 96, 96), region, tint)


static func draw_eye(canvas: CanvasItem, center: Vector2, zoom: float, clock: float,
		open: float, charge: float, pulse: float, gaze: Vector2) -> void:
	zoom *= TOWER_SCALE
	var heat := VIOLET.lerp(PEARL, pulse * 0.7)
	var eye := eye_offset(clock, open)
	for i in 6:
		var angle := i * TAU / 6.0 + clock * 0.22
		_part(canvas, center, zoom, SNUFFER.ARC, Vector2.ZERO, Vector2.ONE * (0.6 + 0.06 * pulse),
				Color(heat, 0.15 + 0.85 * maxf(open, charge)), angle)
	_part(canvas, center, zoom, SNUFFER.CORE, eye, Vector2.ONE * 0.55)
	for side in [-1.0, 1.0]:
		_part(canvas, center, zoom, SNUFFER.SHELL, eye + Vector2(side * open * 3, 0),
				Vector2(-side, 1) * 0.53, Color.WHITE, side * open * 0.14)
	var height := 0.13 + 0.6 * open + 0.23 * charge + 0.09 * pulse
	_part(canvas, center, zoom, SNUFFER.EYE, eye + gaze, Vector2(0.65, height), heat.lerp(PEARL, 0.55))
	_part(canvas, center, zoom, SNUFFER.PUPIL, eye + gaze * 3.2, Vector2(0.68, height * 0.9))


static func eye_offset(clock: float, open: float) -> Vector2:
	return Vector2(0, -3.0 - 3.0 * open + 1.5 * sin(clock * 2.6))
