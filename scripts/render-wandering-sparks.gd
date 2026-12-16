extends SceneTree
## Regenerate with godot --windowed --script scripts/render-wandering-sparks.gd
## The transparent viewport stores premultiplied colors. Keep them through import.

const GLOW := preload("res://art/glow.svg")
const GOLD := Color("#ffbf5d")
const LIGHT := Color("#fff4bc")
const AMBER := Color("#ffb339")
const SIZE := 0.92
const RADIUS := 7.0 * SIZE * 1.25
const GAIN := 1.30
const EDGES := [0, 22, 55, 99, 153]
const CELL := Vector2i(153, 24)
const GRID := Vector2i(8, 30)
const SCALE := 3
var canvas := Node2D.new()


func _initialize() -> void:
	_render.call_deferred()


func _render() -> void:
	var view := SubViewport.new()
	view.size = GRID * CELL * SCALE
	view.transparent_bg = true
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	root.add_child(view)
	view.add_child(canvas)
	canvas.draw.connect(_paint)
	await RenderingServer.frame_post_draw
	await process_frame
	var image := view.get_texture().get_image()
	assert(not image.is_invisible())
	var error := image.save_png("res://art/wandering_sparks.png")
	quit(error)


func _paint() -> void:
	# Whole cycles over eight seconds keep the drifting lights seamless at the loop.
	for frame in GRID.x * GRID.y:
		var phase := TAU * frame / (GRID.x * GRID.y)
		var cell := Vector2(Vector2i(frame % GRID.x, frame / GRID.x) * CELL)
		for tier in range(1, 5):
			var center := cell + Vector2((EDGES[tier - 1] + EDGES[tier]) * 0.5, CELL.y * 0.5)
			canvas.draw_set_transform(center * SCALE, 0, Vector2.ONE * SCALE)
			for j in tier:
				var a := phase * 2 + j * 2.6
				var x := (j - (tier - 1) * 0.5) * 10.5 + 1.6 * sin(a)
				var point := Vector2(x, 2.4 * sin(phase * 3 + j * 3.77))
				for q in range(1, 4):
					var tail := point + Vector2(-q * cos(a), q * 0.94)
					canvas.draw_circle(tail, 1.04 - q * 0.2, Color(GOLD, 1 - q * 0.21), true, -1, true)
				_firefly(point, phase, j)


func _firefly(p: Vector2, phase: float, index: int) -> void:
	var flap := sin(phase * 14 + index * 23.1) * 0.85
	var intensity := (0.68 + sin(phase * 4 + index * 5.88) * 0.19) * GAIN
	var bounds := Rect2(p - Vector2.ONE * RADIUS, Vector2.ONE * RADIUS * 2)
	canvas.draw_texture_rect(GLOW, bounds, false, Color(AMBER, intensity))
	for side in [-1, 1]:
		var tip := p + Vector2(side, -0.75 + 0.24 * flap) * SIZE * 2.8
		canvas.draw_line(p, tip, Color(AMBER.lightened(0.41), 0.88), SIZE * 1.25, true)
		canvas.draw_circle(tip, 0.78 * SIZE, AMBER.lightened(0.4), true, -1, true)
	canvas.draw_circle(p, 2.15 * SIZE, AMBER, true, -1, true)
	canvas.draw_circle(p, 1.16 * SIZE, LIGHT, true, -1, true)
