extends Node2D

signal lamp_hit(hp: float)

# A footprint heats up only while the lantern stays inside on High.
const RADIUS := 64.0
const WARNING := 4.6
const DAMAGE := 7.0
const GLOW := preload("res://art/glow.svg")
var charge := 0.0
var eruption := false
var cooling := 0.0
var cracks: Array[PackedVector2Array] = []
@onready var lamp = get_parent().lantern
@onready var audio := get_node("/root/GameAudio")
@onready var display := get_node("/root/DisplaySettings")


func _ready() -> void:
	z_index = -3
	var rng := RandomNumberGenerator.new()
	rng.seed = 271
	for i in 8:
		var ray := Vector2.from_angle(TAU * i / 8.0 + rng.randf_range(-0.21, 0.21))
		var vein := PackedVector2Array([ray * 6.0])
		for step in range(1, 11):
			var offset := ray.orthogonal() * rng.randf_range(-5.7, 5.7)
			vein.append(ray * (step * RADIUS / 10.0) + offset)
		cracks.append(vein)
		var fork := ray.rotated(0.78 if i % 2 else -0.78)
		var joint := vein[4 + i % 3]
		cracks.append(PackedVector2Array([joint, joint + fork * 10, joint + fork * 12 + ray * 6, joint + fork * 25 + ray * 8]))


func _process(delta: float) -> void:
	if not lamp.running:
		visible = false
		charge = 0.0
		cooling = 0.0
		return
	if cooling > 0.0:
		cooling = maxf(0.0, cooling - delta)
		if cooling == 0.0:
			charge = 0.0
		queue_redraw()
		return
	if charge == 0.0:
		if lamp.brightness != 2:
			return
		position = lamp.position
		rotation = lamp.elapsed * 2.1
		eruption = false
		visible = true
	if lamp.brightness != 2 or position.distance_to(lamp.position) > RADIUS:
		cooling = minf(0.62, charge)
		return
	var previous := charge
	charge = minf(WARNING, charge + delta)
	if previous < WARNING - 1.25 and charge >= WARNING - 1.25:
		audio.play(&"twig", position, 0.78)
	if charge >= WARNING:
		eruption = true
		cooling = 1.5
		audio.play(&"burst", position, 0.71)
		var before: float = lamp.health
		lamp.take_damage(DAMAGE, "fissure", "Heat burst")
		if lamp.health < before:
			lamp_hit.emit(before - lamp.health)
		visible = lamp.running
	queue_redraw()


func _draw() -> void:
	if charge < 0.42:
		return
	var progress := smoothstep(0.42, WARNING, charge)
	var fade := smoothstep(0.0, 0.62, cooling) if cooling > 0.0 else 1.0
	var heat := progress * fade
	var flash := maxf(0.0, (cooling - 1.1) / 0.4) if eruption else 0.0
	var width := 180.0 + 65.0 * heat
	draw_texture_rect(GLOW, Rect2(-Vector2.ONE * width / 2, Vector2.ONE * width), false,
		Color(1, 0.11 + flash * 0.37, 0.015, heat * 0.85))
	var core := Color("#ff4222").lerp(Color("#fff09a"), heat * heat)
	core.a = fade * smoothstep(0.0, 0.17, progress)
	for i in cracks.size():
		var fork := i % 2 == 1
		var path := cracks[i]
		var growth := smoothstep(0.36 if fork else 0.0, 0.96 if fork else 0.74, progress)
		var edge := growth * (path.size() - 1)
		var count := ceili(edge)
		if count < 1:
			continue
		var line := path.slice(0, count)
		line.append(path[count - 1].lerp(path[count], edge - count + 1.0))
		var thickness := (0.46 if fork else 1.0) * (0.53 + heat)
		draw_polyline(line, Color(0.08, 0.015, 0.04, core.a), thickness * 5.2, true)
		draw_polyline(line, Color(1, 0.115, 0.012, core.a * 0.76), thickness * 3.1, true)
		draw_polyline(line, core, thickness * 1.15, true)
		if not fork:
			draw_texture_rect(GLOW, Rect2(line[-1] - Vector2.ONE * 22, Vector2.ONE * 44), false, Color(1, 0.22, 0, heat))
			if flash > 0.0 and not display.reduce_effects:
				_flame(line[6], flash, i)
	if display.reduce_effects:
		return
	# The last second spits hot grit. A burst throws it beyond the footprint.
	var age := 1.5 - cooling if eruption else 0.0
	if heat < 0.58 and age == 0.0:
		return
	for i: int in range(46 if eruption else 15):
		var t := age * (1.0 + 0.19 * (i % 4)) if eruption else fposmod(charge * 1.8 + i * 0.318, 1.0)
		if t >= 1.0:
			continue
		var ray := Vector2.from_angle(i * 2.4)
		var p: Vector2 = ray * (14 + i % 5 * 10 + (t * 72 if eruption else 0))
		var lift := Vector2.UP.rotated(-rotation)
		p += lift * (sin(PI * t) * (52.0 if eruption else 16.0))
		var color := Color(1, 0.4 + 0.16 * (i % 4), 0.15, (1.0 - t) * heat)
		draw_line(p, p + (ray if eruption else lift) * (3 + i % 5), color, 1.8, true)


func _flame(foot: Vector2, flash: float, index: int) -> void:
	var up := Vector2.UP.rotated(-rotation)
	var width := up.orthogonal() * (4.0 + flash * 6.0)
	var rise := up * (39 + index % 5 * 9) * sin(flash * 2.65)
	var bend := width * sin(index * 7.8 + flash * 5.0)
	var tip := foot + rise + bend
	draw_colored_polygon([foot - width, foot + rise * 0.38 - width * 0.63, tip,
			foot + rise * 0.33 + width * 0.8, foot + width], Color(1, 0.19, 0.025, flash))
	draw_colored_polygon([foot - width * 0.51, foot + rise * 0.68, foot + width * 0.48],
			Color(1, 0.88, 0.32, flash))
