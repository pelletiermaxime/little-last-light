extends Node2D

const GLOW := preload("res://art/glow.svg")
const INK := Color("#110e1b")
const BARK := Color("#312333")
const RIDGE := Color("#64404a")
const RUSSET := Color("#b45a39")
const FIRE := Color(1.36, 0.32, 0.045)
const GOLD := Color(1.6, 0.86, 0.27)
const SUN := Color(1.8, 1.34, 0.74)
var fronts: Array[Sprite2D] = []
var beam: Sprite2D
var time := 0.0
var motion := true
@onready var boss = get_parent()


func _ready() -> void:
	for i in 2:
		fronts.append(_heat(false))
	beam = _heat(true)


func _heat(lance: bool) -> Sprite2D:
	var sprite := Sprite2D.new()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://art/furnace.gdshader")
	paint.set_shader_parameter("smoke", preload("res://art/canopy_noise.tres"))
	paint.set_shader_parameter("lance", lance)
	paint.set_shader_parameter("gap", boss.GAP)
	sprite.material = paint
	sprite.texture = GLOW
	sprite.show_behind_parent = true
	sprite.hide()
	add_child(sprite)
	return sprite


func _glow(p: Vector2, size: float, color: Color) -> void:
	draw_texture_rect(GLOW, Rect2(p - Vector2.ONE * size, Vector2.ONE * size * 2), false, color)


func _shard(coords: Array, color: Color, rim := 0.0) -> void:
	var points := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		points.append(Vector2(coords[i], coords[i + 1]))
	draw_colored_polygon(points, color)
	if rim > 0:
		points.append(points[0])
		draw_polyline(points, INK, rim, true)


func _draw() -> void:
	motion = not boss.display.reduce_effects
	time = boss.clock if motion else 0.0
	var stage = boss.Phase
	var age: float = boss.age
	var live := 1.0
	var hot := 0.0
	var ash := 0.0
	_waves()
	_lance()
	match boss.phase:
		stage.RISE:
			live = smoothstep(0.45, 2.45, age)
			_inward(1 - smoothstep(2.4, 3.0, age))
		stage.INHALE:
			hot = smoothstep(0, boss.INHALE, age)
			_inward(hot)
			_warning(boss.gap_angle, hot)
		stage.RELEASE:
			hot = 1.0 - smoothstep(0, 1.2, age)
			if boss.double_wave and age < boss.SECOND:
				_warning(boss.opening(1), age / boss.SECOND)
		stage.AIM, stage.LOCKED:
			hot = 1.0 if boss.phase == stage.LOCKED else smoothstep(0, boss.TRACK, age)
			_inward(hot)
		stage.LANCE:
			hot = 1.0
		stage.EXHALE:
			hot = 1 - smoothstep(0, 1, age)
		stage.ROOTS:
			var progress: float = age / boss.TRAVEL
			live = 1 - smoothstep(0.0, 0.27, progress) + smoothstep(0.72, 1.0, progress)
			_tunnel(progress)
		stage.ASH:
			ash = smoothstep(0, 1.65, age)
			live = 1 - ash
			_burst(age)
	if live < 0.01:
		return
	var beat := sin(time * (6.6 if boss.rage else 3.1))
	hot = maxf(hot, 0.47 if boss.rage else 0.0)
	_glow(Vector2(0, 12), 148 * live, Color(0.035, 0.012, 0.06, 1))
	_glow(Vector2.ZERO, (175 + 95 * hot) * live, Color(1.1, 0.21, 0.02, 0.39 + 0.4 * hot))
	_roots(live, hot)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE * live)
	draw_circle(Vector2.ZERO, 54, INK)
	draw_circle(Vector2.ZERO, 43, FIRE)
	_heart(17 + 12 * hot + 1.8 * beat, hot)
	_plates(live, hot, beat, ash)
	draw_set_transform(Vector2.ZERO)
	if boss.phase == stage.LANCE:
		# Light spills over the bark where the beam leaves the core.
		var lip: Vector2 = boss.aim * 50
		_glow(lip, 75, Color(1.6, 0.46, 0.05, 0.8))
		_glow(lip, 24 + boss.beam_radius(), GOLD)
		draw_line(Vector2.ZERO, lip * 1.48, SUN, boss.beam_radius() * 0.72, true)
	if motion:
		_cinders(live, hot)


func _roots(live: float, hot: float) -> void:
	for i in 9:
		var length := (1.06 + 0.17 * sin(i * 91.1)) * sqrt(live)
		var scale_y := (1.0 if i % 2 == 0 else -1.0) * live
		draw_set_transform(Vector2.ZERO, TAU * i / 9 + sin(i * 7.75) * 0.14, Vector2(length, scale_y))
		_shard([25,-19, 56,-17, 74,-27, 90,-23, 105,-32, 94,-18, 76,-16, 67,-7,
			88,5, 104,2, 121,14, 100,9, 84,15, 66,10, 52,19, 27,13], BARK, 3)
		_shard([38,0, 62,-12, 75,-22, 95,-23, 74,-17, 64,-4, 84,8, 62,4], RIDGE)
		_shard([38,12, 63,3, 79,11, 102,6, 83,17, 61,10, 47,23], INK)
		_shard([36,-9, 60,-9, 75,-22, 62,-6, 82,6, 57,-1], RUSSET.lerp(FIRE, hot))
		_shard([39,-7, 56,-6, 68,-14, 58,-4], GOLD)
		_shard([44,2, 63,4, 57,7, 48,15], INK)
	draw_set_transform(Vector2.ZERO)


func _heart(size: float, heat: float) -> void:
	_glow(Vector2.ZERO, 85, FIRE)
	for i in 3:
		var start := time * (0.9 + i * 0.23) + i * 2.1
		draw_arc(Vector2.ZERO, size + 6, start, start + 1.56, 24, GOLD, 2.2, true)
	draw_circle(Vector2.ZERO, size + 2, Color("#ffb326"), true, -1, true)
	draw_circle(Vector2.ZERO, size, SUN, true, -1, true)
	for band in 7:
		var radius := size * (0.32 + 0.09 * band)
		var angle := band * 3.2 + time * (0.9 + 0.16 * band)
		draw_arc(Vector2.ZERO, radius, angle, angle + 2.45, 28, Color(1.3, 0.55, 0.05, 0.48), 1.7, true)
	_glow(Vector2.ZERO, size * 1.5, Color(1.8, 1.4, 0.83, 0.88 + 0.12 * heat))


func _plates(live: float, heat: float, beat: float, ash: float) -> void:
	# Uneven bark shutters slide apart like the iris of a kiln.
	for i in 10:
		var angle := TAU * i / 10 - 0.18
		var open := 13 * heat + beat * 1.5 + ash * 51
		var offset := Vector2.from_angle(angle) * open * live
		var scale_x := (1.0 + 0.08 * sin(i * 3.75)) * live
		if boss.rage and i % 3 == 0:
			scale_x *= 0.78
			offset += Vector2.from_angle(angle) * live * 11
		draw_set_transform(offset, angle + heat * 0.11 + ash * 0.8, Vector2(scale_x, live))
		_shard([13,-5, 30,-17, 54,-19, 68,-12, 58,-6, 63,3, 49,14, 33,13, 20,6], BARK, 3)
		_shard([16,-4, 32,-14, 55,-15, 43,-7, 33,-7, 26,5], RIDGE)
		_shard([23,5, 44,-4, 62,-9, 48,0, 59,3, 45,10, 34,10], INK)
		_shard([14,-4, 33,-16, 49,-16, 30,-11, 21,3], RUSSET)
		_shard([13,-4, 31,-14, 20,-4, 20,4], GOLD if heat > 0.65 else FIRE)
		_shard([27,4, 43,0, 37,4, 52,4, 40,7, 31,6], FIRE if boss.rage else RUSSET)
		if boss.hit_flash and motion:
			_shard([19,-6, 41,-15, 33,-8, 24,1], GOLD)
		if not boss.rage or i % 3 != 0:
			_shard([36,-9, 55,-23, 52,-15, 79,-19, 61,-3, 42,1], BARK, 2)
			_shard([38,-9, 53,-19, 48,-12, 72,-17, 49,-7], RIDGE)
			_shard([38,-9, 51,-17, 42,-9, 52,-9], RUSSET)


func _inward(strength: float) -> void:
	if not motion:
		return
	for i in 62:
		var t := fposmod(time * (0.5 + (i % 5) * 0.08) + i * 0.138, 1.0)
		var dir := Vector2.from_angle(i * 2.4 + t * t * 0.75)
		var p := dir * (32 + (1 - t) * (165 + i % 7 * 43))
		var alpha := strength * sin(t * PI)
		draw_line(p, p + dir.rotated(-0.22) * (4 + t * 17), Color(GOLD, alpha), 1.6, true)
		_glow(p, 14, Color(FIRE, alpha * 0.7))


func _cinders(live: float, hot: float) -> void:
	for i in 30:
		var t := fposmod(time * 0.65 + i * 0.151, 1.0)
		var p := Vector2.from_angle(i * 2.4) * (45 + t * 65) * live - Vector2(0, t * t * 42)
		_glow(p, 11, Color(FIRE, (1 - t) * live))
		draw_circle(p, 1.25 + hot, Color(GOLD, (1 - t) * live))


func _tunnel(progress: float) -> void:
	var path: Vector2 = boss.destination - boss.origin
	var head := smoothstep(0.12, 0.84, progress)
	var last: Vector2 = boss.origin - boss.position
	for i in range(1, 41):
		var t := minf(i / 40.0, head)
		var p: Vector2 = boss.origin - boss.position + path * t
		p += path.orthogonal().normalized() * sin(t * PI) * (24 + 8 * sin(t * 35))
		var glow := smoothstep(0, 0.12, progress) * (1 - smoothstep(0.78, 1, progress))
		draw_line(last, p, Color(INK, glow), 12, true)
		draw_line(last, p, Color(FIRE, glow), 3.0, true)
		_glow(p, 28, Color(FIRE, glow * (0.25 + 0.5 * t)))
		last = p
		if t == head:
			break
	_glow(last, 68, Color(GOLD, 0.9))


func _burst(age: float) -> void:
	if not motion:
		return
	for i in 42:
		var t := clampf(age / 1.65, 0, 1)
		var p := Vector2.from_angle(i * 2.4) * (35 + (1.0 - pow(1 - t, 3)) * (64 + 17 * (i % 7)))
		p.y += t * t * 102
		draw_set_transform(p, i + t * 11, Vector2.ONE * (1 - t))
		_shard([-9,-5, 11,0, -4,8], BARK, 2)
		draw_line(Vector2(-7, -4), Vector2(9, 0), GOLD, 2, true)
	draw_set_transform(Vector2.ZERO)


func _warning(angle: float, strength: float) -> void:
	for i in 3:
		var start: float = angle + i * boss.SECTOR + boss.GAP
		var end: float = angle + (i + 1) * boss.SECTOR - boss.GAP
		draw_arc(Vector2.ZERO, 110, start, end, 36, Color(INK, 0.8), 7.0, true)
		draw_arc(Vector2.ZERO, 110, start, end, 36, Color(GOLD, 0.55 + 0.45 * strength), 3.0, true)
		for edge in [start, end]:
			var axis := Vector2.from_angle(edge)
			draw_line(axis * 97, axis * 190, Color(GOLD, 0.56), 1.6, true)
			_glow(axis * 110, 27, GOLD)


func _second_gaps() -> void:
	# The embers trace the safe paths as they will curve at each distance.
	var reach := minf(get_viewport_rect().size.length(), boss.wave_radius(0) - 32)
	var start := maxf(105, boss.wave_radius(1) + 32)
	for i in 3:
		for radius in range(105 + ceili((start - 105) / 26) * 26, int(reach), 26):
			var travel: float = (radius - boss.WAVE_START) / boss.WAVE_SPEED
			var angle: float = boss.opening(1, travel) + i * boss.SECTOR
			var p := Vector2.from_angle(angle) * radius
			_glow(p, 17, Color("#77e9d8aa"))
			draw_circle(p, 3.8, INK)
			draw_circle(p, 2.3, Color("#bcffed"))


func _waves() -> void:
	if boss.double_wave and boss.wave_age < INF:
		_second_gaps()
	for i in 2:
		var ring := fronts[i]
		ring.visible = boss.wave_age < INF and (i == 0 or boss.double_wave) and boss.wave_age >= boss.SECOND * i
		if not ring.visible:
			continue
		var radius: float = boss.wave_radius(i)
		ring.rotation = boss.opening(i)
		ring.scale = Vector2.ONE * (radius + 58.0) * 2.0 / GLOW.get_width()
		ring.material.set_shader_parameter("radius", radius)
		ring.material.set_shader_parameter("seconds", time)
		if not motion:
			continue
		for j in 72:
			var a: float = ring.rotation + (j % 3) * boss.SECTOR + boss.GAP + (j / 3.0) / 24.0 * (boss.SECTOR - 2 * boss.GAP)
			var lag := fposmod(time * 175 + j * 31, 66)
			var p := Vector2.from_angle(a) * (radius - lag)
			draw_line(p, p + p.normalized() * 6, Color(GOLD, 1 - lag / 66), 2.1, true)


func _lance() -> void:
	var stage = boss.Phase
	var length := get_viewport_rect().size.length()
	beam.visible = boss.phase in [stage.LANCE, stage.EXHALE] and (boss.phase != stage.EXHALE or boss.age < 0.8)
	if boss.phase in [stage.AIM, stage.LOCKED]:
		var fixed: bool = boss.phase == stage.LOCKED
		var width := 3.5 if fixed else 1.6
		var tip: Vector2 = boss.aim * length
		draw_line(Vector2.ZERO, tip, INK, width + 3, true)
		draw_line(Vector2.ZERO, tip, SUN if fixed else GOLD, width, true)
		for i in range(92, int(length), 35):
			var p: Vector2 = boss.aim * (i if fixed else i + fposmod(time * 76, 35))
			_glow(p, 21 if fixed else 11, GOLD)
			var side: Vector2 = boss.aim.rotated(boss.turn * PI / 2)
			var arrow := p + side * (18 if fixed else 12)
			draw_polyline([arrow - side * 6 - boss.aim * 5, arrow, arrow - side * 6 + boss.aim * 5], GOLD, 2, true)
	if not beam.visible:
		return
	var fade: float = 1.0 if boss.phase == stage.LANCE else 1 - smoothstep(0, 0.8, boss.age)
	beam.rotation = boss.aim.angle()
	beam.position = boss.aim * length / 2
	beam.scale = Vector2(length, 280) / GLOW.get_size()
	beam.material.set_shader_parameter("radius", boss.beam_radius() if boss.phase == stage.LANCE else maxf(0.1, boss.BEAM_MAX * fade))
	beam.material.set_shader_parameter("opacity", fade)
	beam.material.set_shader_parameter("seconds", time)
	if motion:
		for i in 60:
			var side := (1 if i % 2 == 0 else -1) * (24 + 19 * sin(i * 4.13 + time * 5))
			var p: Vector2 = boss.aim * fposmod(time * 820 + 137 * i, length) + boss.aim.orthogonal() * side
			draw_line(p, p + boss.aim * (6 + i % 17), Color(GOLD, fade * 0.8), 1.6, true)
