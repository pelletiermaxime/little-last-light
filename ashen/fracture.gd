extends Node2D

# All branches of a single slam share the same hit and the same travelling front.
signal lamp_hit(hp: float)

const GLOW := preload("res://art/glow.svg")
const IMPACT := preload("res://ashen/rockfall.ogg")
const SPEED := 340.0
const LENGTH := 650.0
const RADIUS := 14.0
const DAMAGE := 8.0
const STEP := 12.5
const SCAR := 2.5
const FORK := 200.0
var paths: Array[PackedVector2Array]
var age := 0.0
var hit := false
var sound := AudioStreamPlayer2D.new()
@onready var lamp = get_parent().lantern
@onready var display := get_node("/root/DisplaySettings")
@onready var audio := get_node("/root/GameAudio")


# Build once at lock. Warning, lava and collision all follow the same rock seams.
static func plan(axis: Vector2, stage: int) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	var angles: Array = [[0.0], [0.0, -0.38], [-0.16, 0.16], [-0.32, 0.0, 0.32]][stage]
	for i in angles.size():
		var ray := axis.rotated(angles[i])
		var branch := stage == 1 and i == 1
		var start := result[0][int(FORK / STEP)] if branch else Vector2.ZERO
		var points := PackedVector2Array([start])
		for j in range(1, 19 if branch else int(LENGTH / STEP) + 1):
			var warp := sin(j * 2.52 + i * 1.9) * 4.6 + cos(j * 0.89 + i) * 3.0 + sin(j * j + i) * 4.0
			points.append(start + ray * (j * STEP) + ray.orthogonal() * warp)
		result.append(points)
	return result


static func warning(canvas: Node2D, paths_now: Array[PackedVector2Array], charge: float, strong: bool) -> void:
	for path in paths_now:
		canvas.draw_polyline(path, Color(0.08, 0.025, 0.06, 0.75), 5, true)
		canvas.draw_polyline(path, Color(1.0, 0.29, 0.04, 0.25 + charge * 0.48), 2.5 if strong else 1.3, true)
		for i in range(1, path.size() - 1, 3):
			var p := path[i]
			var t := clampf(charge * 1.4 - float(i) / path.size() * 0.6, 0.0, 1.0)
			var splinter := p + (path[i + 1] - p).rotated(sin(i * 5.0) * 1.2) * 0.95
			canvas.draw_line(p, splinter, Color(1.0, 0.41 + t * 0.31, 0.12, 0.35 + t), 1.7, true)
			canvas.draw_texture_rect(GLOW, Rect2(p - Vector2.ONE * 16, Vector2.ONE * 32), false, Color(1, 0.22, 0.02, t * 0.48))


func _ready() -> void:
	add_to_group("hazards")
	z_index = -1
	sound.stream = IMPACT
	sound.pitch_scale = 0.78
	sound.attenuation = 0.0
	add_child(sound)
	audio.settings_changed.connect(_mix)
	_mix()
	if AudioServer.get_driver_name() != "Dummy":
		sound.play()


func _mix() -> void:
	sound.volume_linear = audio.gain(&"effects") * 0.65


func _process(delta: float) -> void:
	if not lamp.running or is_queued_for_deletion():
		return
	var previous := age * SPEED
	age += delta
	if not hit and previous <= LENGTH:
		var here: Vector2 = lamp.position - position
		for path in paths:
			var offset := 0.0 if path[0] == Vector2.ZERO else FORK
			var start := maxf(0.0, previous - offset)
			var end := minf((path.size() - 1) * STEP, age * SPEED - offset)
			for i in range(floori(start / STEP), ceili(end / STEP)):
				var a := path[i].lerp(path[i + 1], maxf(0.0, start / STEP - i))
				var b := path[i].lerp(path[i + 1], minf(1.0, end / STEP - i))
				if here.distance_to(Geometry2D.get_closest_point_to_segment(here, a, b)) <= RADIUS:
					hit = true
					var before: float = lamp.health
					lamp.take_damage(DAMAGE, "giant", "Hammer fracture")
					lamp_hit.emit(before - lamp.health)
					break
			if hit:
				break
	if age > LENGTH / SPEED + SCAR:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var motion: bool = not display.reduce_effects
	if age < 0.65:
		var t := age / 0.65
		var radius := 28 + 70 * t
		draw_texture_rect(GLOW, Rect2(-Vector2.ONE * radius, Vector2.ONE * radius * 2), false, Color(1.6, 0.41, 0.035, 1 - t))
		if motion:
			for i in 22:
				var ray := Vector2.from_angle(i * 2.4)
				var p := ray * (15 + t * (42 + i % 6 * 11)) - Vector2(0, sin(t * PI) * (18 + i % 5 * 8))
				_shard(p, i * 1.2 + t * 5, 3.0 + i % 5, 1 - t)
	for path in paths:
		var front := age * SPEED - (0.0 if path[0] == Vector2.ZERO else FORK)
		if front <= 0.0:
			continue
		for i in range(mini(path.size() - 1, ceili(front / STEP))):
			var since := (front - i * STEP) / SPEED
			if since > SCAR:
				continue
			var a := path[i]
			var b := a.lerp(path[i + 1], minf(1, front / STEP - i))
			var normal := a.direction_to(b).orthogonal() * (-1 if i % 2 else 1)
			var fade := 1.0 - smoothstep(1.25, SCAR, since)
			var heat := 1.0 - smoothstep(0.02, 0.52, since)
			var shard := normal * (7 + 3 * sin(i * 4.1))
			var spur := a + normal * (12 + 10 * sin(i * 1.77)) + (b - a) * 0.69
			draw_line(a, b, Color(0.054, 0.026, 0.072, fade), 7.5, true)
			draw_colored_polygon([a - shard * 0.68, a + shard, spur, b], Color(0.08, 0.04, 0.08, fade))
			draw_line(a + shard, spur, Color(0.55, 0.33, 0.29, fade * 0.7), 1.3, true)
			draw_line(a, b, Color(0.6, 0.16, 0.076, fade * 0.68), 1.7, true)
			if heat <= 0.0:
				continue
			draw_texture_rect(GLOW, Rect2(a - Vector2.ONE * 47, Vector2.ONE * 94), false, Color(1.3, 0.22, 0.018, heat * 0.92))
			draw_colored_polygon([a - shard * 0.32, a + shard * 0.66, spur], Color(1.3, 0.37, 0.035, heat))
			draw_line(a, b, Color(1.4, 0.26, 0.015, heat), 8, true)
			draw_line(a, b, Color(1.9, 1.36, 0.41, heat), 3.6, true)
			if motion and i % 2 == 1:
				var t := minf(1, since * 2.1)
				var p := a + normal * (7 + 20 * t) * signf(sin(i * 7.0)) - Vector2(0, sin(PI * t) * (15 + i % 5 * 4))
				_shard(p, t * 6 + i, 4.0 + i % 4, heat)
		if front < (path.size() - 1) * STEP:
			var index := floori(front / STEP)
			var tip := path[index].lerp(path[index + 1], fposmod(front / STEP, 1.0))
			draw_texture_rect(GLOW, Rect2(tip - Vector2.ONE * 46, Vector2.ONE * 92), false, Color(1.8, 0.65, 0.09))
			var ray := path[index].direction_to(path[index + 1])
			for j in range(-2, 3):
				var lift := sin(age * 27 + j * 4.3) if motion else 0.0
				var p := tip + ray.orthogonal() * j * 5 - ray * (j * j + 4)
				var spike := p + Vector2(j * 3, -13.0 - lift * 6) - ray * 6
				draw_colored_polygon([p - Vector2(6, 0), spike, p + Vector2(6, 0)], Color("#481c22"))
				draw_line(p, spike, Color(1.8, 0.72, 0.12), 2.3, true)
			draw_line(tip - ray * 12, tip, Color(2.1, 1.7, 0.75), 6, true)


func _shard(p: Vector2, angle: float, size: float, fade: float) -> void:
	draw_set_transform(p, angle, Vector2.ONE * size)
	draw_colored_polygon([Vector2(-1, 0), Vector2(-0.4, -1), Vector2(0.7, -0.6), Vector2(1, 0.5), Vector2(-0.45, 1)], Color(0.13, 0.07, 0.12, fade))
	draw_colored_polygon([Vector2(-1, 0), Vector2(-0.4, -1), Vector2(0.7, -0.6), Vector2(-0.3, -0.5)], Color(1.7, 0.6, 0.09, fade))
	draw_set_transform(Vector2.ZERO)
