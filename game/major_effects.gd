extends Node2D
## Large events have a fixed budget independent of the number of enemies hit.
## All positions are snapshots. No gameplay objects survive to animate a defeat.

const PARTS := preload("res://art/impact_parts.svg")
const GLOW := preload("res://art/glow.svg")
const END_SHADER := preload("res://art/night_end.gdshader")
const WATER = preload("res://art/drencher.gd")
const KEEPER = preload("res://art/rainkeeper.gd")
const ECLIPSE = preload("res://art/snuffer.gd")
const SPLASH := preload("res://art/splash.svg")
const FLARE_TIME := 0.57
const COLLAPSE_TIME := 0.9
const DAWN_TIME := 2.8
const DARK_TIME := 0.76
const KICK_TIME := 0.16
enum Tile { FIRE, WATER, SHELL, STAR, SPARK }
enum Boss { DRENCHER, RAINKEEPER, SNUFFER }

class Collapse:
	var point: Vector2
	var age := 0.0
	var kind := Boss.DRENCHER
	var tint: Color

@onready var display := get_node("/root/DisplaySettings")
@onready var forest: Node2D = $"../Clearing"
var collapses: Array[Collapse] = []
var flare_left := 0.0
var flare_origin := Vector2.ZERO
var flare_radius := 0.0
var kick_left := 0.0
var kick_size := 0.0
var sky := ColorRect.new()
var sky_material := ShaderMaterial.new()
var ending_left := 0.0
var ending_time := 0.0
var dawn := false
var wick := Vector2.ZERO


func _ready() -> void:
	# Draw beneath enemies, shots and the lantern. Only scenery moves.
	z_index = -1
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.show_behind_parent = true
	sky_material.shader = END_SHADER
	sky.material = sky_material
	add_child(sky)
	get_viewport().size_changed.connect(_resize)
	display.changed.connect(_settings_changed)
	_resize()
	reset()


func _resize() -> void:
	sky.size = get_viewport_rect().size
	sky_material.set_shader_parameter("arena", sky.size)


func _settings_changed() -> void:
	if display.reduce_effects:
		reset()
		return
	if display.quality != display.Quality.HIGH:
		kick_left = 0.0
		forest.position = Vector2.ZERO
	sky.visible = ending_left > 0 and display.quality != display.Quality.LOW
	queue_redraw()


func reset() -> void:
	collapses.clear()
	flare_left = 0.0
	ending_left = 0.0
	kick_left = 0.0
	forest.position = Vector2.ZERO
	dawn = false
	sky.hide()
	set_process(false)
	queue_redraw()


func _kick(strength: float) -> void:
	if display.quality == display.Quality.HIGH:
		kick_size = strength
		kick_left = KICK_TIME


func flare(at: Vector2, radius: float) -> void:
	flare_origin = to_local(at)
	flare_radius = radius
	flare_left = FLARE_TIME
	if not display.reduce_effects:
		_kick(1.5)
	set_process(true)
	queue_redraw()


func collapse(boss: Node2D) -> void:
	if display.reduce_effects or get_parent().phase != get_parent().Phase.RUNNING:
		return
	var burst := Collapse.new()
	burst.point = to_local(boss.global_position)
	if boss.is_in_group("final_bosses"):
		burst.kind = Boss.SNUFFER
	elif boss.is_in_group("rainkeepers"):
		burst.kind = Boss.RAINKEEPER
	burst.tint = Color("#c9a3ff") if burst.kind == Boss.SNUFFER else Color("#85efff")
	if collapses.size() == 3:
		collapses.pop_front()
	collapses.append(burst)
	set_process(true)
	queue_redraw()


func finish(victory: bool, voluntary: bool, at: Vector2) -> void:
	if voluntary or display.reduce_effects:
		reset()
		return
	flare_left = 0.0
	kick_left = 0.0
	forest.position = Vector2.ZERO
	# Keep the final shell breaking apart after banking and cleanup.
	collapses = collapses.filter(func(b: Collapse): return victory and b.kind == Boss.SNUFFER)
	dawn = victory
	ending_time = DAWN_TIME if victory else DARK_TIME
	ending_left = ending_time
	wick = to_local(at)
	sky_material.set_shader_parameter("origin", wick)
	sky_material.set_shader_parameter("dawn", dawn)
	sky_material.set_shader_parameter("progress", 0.0)
	sky.visible = display.quality != display.Quality.LOW
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	if flare_left > 0:
		flare_left = maxf(0.0, flare_left - delta)
		queue_redraw()
	if not collapses.is_empty():
		queue_redraw()
	for i in range(collapses.size() - 1, -1, -1):
		var b := collapses[i]
		if b.age < 0.16 and b.age + delta >= 0.16:
			_kick(2.0)
		b.age += delta
		if b.age >= COLLAPSE_TIME:
			collapses.remove_at(i)
	if kick_left > 0:
		kick_left = maxf(0.0, kick_left - delta)
		var t := 1.0 - kick_left / KICK_TIME
		var offset := Vector2(sin(t * 15), sin(t * 21)).limit_length()
		forest.position = offset * kick_size * (1.0 - t)
	if ending_left > 0:
		ending_left = maxf(0.0, ending_left - delta)
		sky_material.set_shader_parameter("progress", 1.0 - ending_left / ending_time)
		if ending_left == 0.0:
			sky.hide()
		queue_redraw()
	if flare_left == 0 and collapses.is_empty() and ending_left == 0 and kick_left == 0:
		set_process(false)


func _draw() -> void:
	if flare_left > 0:
		_draw_flare(1.0 - flare_left / FLARE_TIME)
	for b in collapses:
		_draw_collapse(b)
	if ending_left > 0:
		_draw_ending(1.0 - ending_left / ending_time)


func _glow(point: Vector2, radius: float, color: Color) -> void:
	draw_texture_rect(GLOW, Rect2(point - Vector2.ONE * radius, Vector2.ONE * radius * 2), false, color)


func _stamp(tile: Tile, point: Vector2, angle: float, size: Vector2, tint: Color) -> void:
	draw_set_transform(point, angle)
	draw_texture_rect_region(PARTS, Rect2(-size * 0.5, size), Rect2(tile * 128, 0, 128, 128), tint)


func _draw_flare(t: float) -> void:
	var fade := 1.0 - t
	if display.reduce_effects:
		draw_arc(flare_origin, flare_radius, 0, TAU, 80, Color("#ffce79", 0.55 * fade), 2, true)
		return
	var radius := lerpf(18, flare_radius, 1.0 - fade * fade * fade)
	_glow(flare_origin, radius * 1.8, Color("#ff6819", fade * 0.76))
	draw_arc(flare_origin, flare_radius, 0, TAU, 80, Color("#ffbb65", 0.52 * fade), 1.5, true)
	draw_arc(flare_origin, radius, 0, TAU, 80, Color("#ff842c", 0.3 * fade), 16, true)
	draw_arc(flare_origin, radius, 0, TAU, 80, Color("#fff4ab", fade), 3, true)
	if display.quality == display.Quality.LOW:
		return
	var count := 54 if display.quality == display.Quality.HIGH else 28
	for i in count:
		var angle := (i + 0.31 * sin(i * 5.37)) * TAU / count + 0.12 * t
		var axis := Vector2.from_angle(angle)
		var heat := 0.5 + 0.5 * sin(i * 2.4 + t * 10)
		var length := 22 + 48 * heat
		var point := flare_origin + axis * (radius - length * 0.46 - 18 * (1.0 - heat))
		var flame := Color(1, 0.45 + heat * 0.55, 0.25 + heat * 0.65, fade)
		_stamp(Tile.FIRE, point, angle + 0.4, Vector2(length, 20 + 32 * heat), flame)
		var ember := flare_origin + axis * radius * (0.58 + 0.4 * cos(i * 4.1))
		_stamp(Tile.SPARK, ember + Vector2.UP * 30 * t, angle, Vector2(15, 6), Color("#ffda70", fade))
	draw_set_transform(Vector2.ZERO)


func _draw_collapse(b: Collapse) -> void:
	var pull := clampf(b.age / 0.16, 0.0, 1.0)
	var t := maxf(0, (b.age - 0.16) / (COLLAPSE_TIME - 0.16))
	var fade := 1.0 - t
	var core := 34.0 - 25.0 * pull * pull
	var point := b.point
	if b.kind == Boss.RAINKEEPER:
		_sink_crown(point, pull, t)
		return
	_glow(point, 105 * fade, Color(b.tint, 0.72 * fade))
	if b.kind == Boss.DRENCHER:
		_break_heart(point, pull, t)
	else:
		_split_eclipse(point, pull, t)
	draw_arc(point, core + 85 * (1 - fade * fade), 0, TAU, 48, Color(b.tint, fade * fade), 2.5, true)
	var count: int = [6, 14, 24][display.quality]
	for i in count:
		var angle := TAU * i / count
		var axis := Vector2.from_angle(angle + 0.36 * pull)
		var reach := (82.0 + 34.0 * sin(i * 2.4)) * (1 - fade * fade)
		var fall := 43 * t * t if b.kind == Boss.DRENCHER else -22 * t
		var tip := point + axis * (core + reach) + Vector2.DOWN * fall
		var size := (13 + 7 * cos(i * 3.1)) * sqrt(fade)
		var spin := angle + t * (2 + 4 * sin(i * 2.7))
		if b.kind == Boss.SNUFFER or i % 3 == 0:
			_stamp(Tile.SHELL, tip, spin, Vector2(size * 1.6, size * 1.2), Color(Color.WHITE, fade))
		else:
			_stamp(Tile.WATER, tip, angle + t * sin(angle), Vector2(28, 18) * fade, Color(Color.WHITE, fade))
		if t > 0 and i % 2 == 0:
			var spark := point + axis * (reach * 0.65) + Vector2.UP * 34 * t
			_stamp(Tile.STAR, spark, spin, Vector2(18, 24) * fade, Color("#ffdf91", fade))
	if t > 0.0:
		_stamp(Tile.STAR, point, 0.0, Vector2(150, 90) * fade * fade, Color("#fff3c4", fade))
	draw_set_transform(Vector2.ZERO)


func _split_eclipse(point: Vector2, pull: float, t: float) -> void:
	# The eye closes into a single line of dawn. Only the two shell halves remain.
	var rect := Rect2(-48, -48, 96, 96)
	if t == 0.0:
		draw_set_transform(point, 0, Vector2.ONE * (1.0 - 0.73 * pull))
		draw_texture_rect_region(ECLIPSE.ATLAS, rect, ECLIPSE.CORE)
		draw_set_transform(point, 0, Vector2(1 + pull, 1.0 - 0.9 * pull))
		draw_texture_rect_region(ECLIPSE.ATLAS, rect, ECLIPSE.EYE, Color("#ffdb9c"))
	for side in [-1.0, 1.0]:
		var offset := Vector2(side * (67.0 * t - 6.0 * pull), 48 * t * t - 9 * t)
		draw_set_transform(point + offset, side * t * 1.7, Vector2(-side, 1) * (1.0 - 0.5 * t))
		draw_texture_rect_region(ECLIPSE.ATLAS, rect, ECLIPSE.SHELL, Color(1, 1, 1, 1.0 - t))
	draw_set_transform(Vector2.ZERO)


func _sink_crown(point: Vector2, pull: float, t: float) -> void:
	# The cloak drains away first. The crown hangs for a beat, then hits the water.
	var drop := minf(1.0, t / 0.56)
	var ripple := maxf(0.0, (t - 0.56) / 0.44)
	var surface := point + Vector2.DOWN * 22
	_glow(point, 88.0, Color(0.42, 0.77, 1, (1.0 - t) * 0.58))
	if pull < 1.0:
		draw_set_transform(point + Vector2.DOWN * (22 * pull), 0, Vector2(1, 1.0 - pull))
		draw_texture_rect_region(KEEPER.ATLAS, Rect2(-48, -48, 96, 96), KEEPER.HOOD)
	var count := 6 if display.quality == display.Quality.LOW else 14
	for i in count:
		var age := clampf(t * 2.0 - 0.25 * sin(i * 7.5), 0.0, 1.0)
		var start := surface + Vector2(34 * cos(i * 2.4), -(32 + 17 * sin(i * 4.1)) * (1.0 - age * age))
		_stamp(Tile.WATER, start, PI / 2, Vector2(12, 5), Color(0.7, 0.9, 1, pull * (1.0 - age)))
	if ripple < 0.45:
		var y := -20.0 - 9.0 * pull + 51.0 * drop * drop
		draw_set_transform(point + Vector2.DOWN * y, drop * 0.22, Vector2(0.92, 0.92 - 2.0 * ripple))
		draw_texture_rect_region(KEEPER.ATLAS, Rect2(-48, -48, 96, 96), KEEPER.CROWN)
	if ripple > 0.0:
		draw_set_transform(surface, 0, Vector2(1, 0.36))
		draw_arc(Vector2.ZERO, 18 + 52 * sqrt(ripple), 0, TAU, 48, Color(0.78, 0.94, 1, 1.0 - ripple), 3.0, true)
	draw_set_transform(Vector2.ZERO)


func _break_heart(point: Vector2, pull: float, t: float) -> void:
	# Pull the water into the heart, split it, and throw the crest outward.
	if t == 0.0:
		var size := Vector2.ONE * lerpf(126.0, 68.0, pull)
		draw_texture_rect_region(WATER.ATLAS, Rect2(point - size * 0.5, size), WATER.region(WATER.Tile.HEART))
		for i in 5:
			var axis := Vector2.from_angle(1.257 * i + 0.26)
			var crack := PackedVector2Array([point, point + axis.rotated(0.38) * 7, point + axis * (9 + 15 * pull)])
			draw_polyline(crack, Color(0.8, 1.0, 0.94, pull), 1.6, true)
		return
	if display.quality == display.Quality.LOW:
		return
	var count := 12 if display.quality == display.Quality.HIGH else 7
	for i in count:
		var age := t / (0.68 + 0.19 * cos(i * 4.1))
		if age >= 1.0:
			continue
		var axis := Vector2.from_angle(TAU * i / count + 0.21)
		var foot := point + axis * (9 + 57 * age) + Vector2.DOWN * (19 * age * age)
		var height := (42 + 18 * sin(i * 2.7)) * 4 * age * (1 - age)
		draw_set_transform(foot, axis.angle() + PI / 2.0)
		draw_texture_rect(SPLASH, Rect2(-15, -height, 30, height), false, Color(0.73, 1, 0.91, 1 - age))
	draw_set_transform(Vector2.ZERO)


func _draw_ending(t: float) -> void:
	var fade := 1.0 - t
	if not dawn:
		# The last few sparks follow the dying wick up into the darkness.
		if display.quality != display.Quality.LOW:
			for i in 6:
				var drift := Vector2(sin(7 * t + i * 3) * (3 + 15 * t), -t * (24 + 11 * i))
				_stamp(Tile.SPARK, wick + drift, -PI / 2, Vector2(9, 5) * fade, Color("#ff9c44", fade))
			draw_set_transform(Vector2.ZERO)
		return
	var radius := wick.max(sky.size - wick).length() * 1.14 * (1 - pow(1.0 - t, 2.1))
	if display.quality == display.Quality.LOW:
		draw_arc(wick, radius, 0, TAU, 96, Color("#ffe190", fade), 3, true)
		return
	_glow(wick, 120 + t * 270, Color("#ffc458", fade))
	var count := 46 if display.quality == display.Quality.HIGH else 22
	for i in count:
		var angle := i * 2.39996
		var distance := radius * (0.59 + 0.38 * sin(i * 4.3))
		var point := wick + Vector2.from_angle(angle) * distance + Vector2.UP * 48 * t
		var size := 6 + 15 * pow(sin(i * 3.7 + t * 6), 2)
		_stamp(Tile.STAR, point, t, Vector2.ONE * size, Color("#fff9c4", fade))
	draw_set_transform(Vector2.ZERO)
