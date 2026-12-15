extends RefCounted

const KEEPER = preload("res://art/rainkeeper.gd")
const GLOW = preload("res://art/glow.svg")
const BLUE := Color("#789dff")
const LIGHT := Color("#defaff")


# The same silver crown and glass chamber appear in the clearing and the Codex.
static func draw_glass(canvas: CanvasItem, clock: float, lift: float, flash: float) -> void:
	var p := Vector2(0, 2)
	canvas.draw_texture_rect(GLOW, Rect2(-33, -32, 66, 66), false, Color(BLUE, 0.52 + flash * 0.4))
	canvas.draw_circle(p, 15, Color("#081537"), true, -1, true)
	canvas.draw_circle(p, 14, Color("#314d96"), true, -1, true)
	canvas.draw_circle(p + Vector2(-1, 1), 12.5, Color("#152956"), true, -1, true)
	for i in 3:
		var phase := clock * 2 + i * 2.1
		canvas.draw_arc(p, 9 + i, phase, phase + 1.8, 14, Color(BLUE, 0.74), 1.6, true)
	canvas.draw_texture_rect(GLOW, Rect2(-14, -12, 28, 28), false, Color(BLUE, 0.18 + lift * 0.82))
	canvas.draw_arc(p, 14, 2.25, 4.2, 18, LIGHT, 1.6, true)
	canvas.draw_arc(p, 14, -0.87, 1.23, 18, BLUE, 1.6, true)
	var crown := Vector2(0, -6 - 11 * lift)
	canvas.draw_texture_rect_region(KEEPER.ATLAS, Rect2(crown - Vector2.ONE * 31, Vector2.ONE * 62), KEEPER.CROWN, Color.WHITE * (1 + flash * 0.6))


static func arc(canvas: CanvasItem, a: Vector2, b: Vector2, seed: int, alpha: float) -> void:
	var points := PackedVector2Array([a])
	var side := a.direction_to(b).orthogonal() * minf(9, a.distance_to(b) * 0.1)
	for i in range(1, 8):
		points.append(a.lerp(b, i / 8.0) + side * sin(seed * 12.4 + i * 8.67))
	points.append(b)
	canvas.draw_polyline(points, Color(BLUE, 0.36 * alpha), 6, true)
	canvas.draw_polyline(points, Color(LIGHT, alpha), 1.7, true)


static func crystal(canvas: CanvasItem) -> void:
	canvas.draw_texture_rect(GLOW, Rect2(-23, -23, 46, 46), false, Color("#4f9bff"))
	var shape := PackedVector2Array([Vector2(0,-10), Vector2(6,0), Vector2(0,10), Vector2(-6,0)])
	canvas.draw_colored_polygon(shape, Color("#4481fa"))
	canvas.draw_colored_polygon(PackedVector2Array([shape[0], shape[1], shape[2]]), Color("#b8fcff"))
	shape.append(shape[0])
	canvas.draw_polyline(shape, Color.WHITE, 1.35, true)
	canvas.draw_line(Vector2(0, -5), Vector2(0, 6), Color.WHITE, 2, true)
