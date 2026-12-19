extends Node2D

signal breached(repeat: bool, hp: float)

const BURROWER := preload("res://ashen/burrower.gd")
const GLOW := preload("res://art/glow.svg")
const CLAW := preload("res://ashen/claw.svg")
const DIG := preload("res://ashen/dig.ogg")
const HEAVE := preload("res://ashen/heave.ogg")
const BREACH := preload("res://ashen/breach.ogg")
const SPEED := 305.0
const LOCK_DISTANCE := 74.0
const WARNING := 1.05
const RADIUS := 55.0
const DAMAGE := 10.0
const SOIL := Color("#190f1d")
const JADE := Color("#61ffd1")

enum Phase { DIGGING, WARNING_UP, OPEN }
var enemy: BURROWER
var lead_time := 0.9
var velocity := Vector2.ZERO
var previous_lamp := Vector2.ZERO
var phase := Phase.DIGGING
var age := 0.0
var heading := Vector2.RIGHT
var mark := Vector2.ZERO
var origin := Vector2.ZERO
var trail := PackedVector2Array()
var sound := AudioStreamPlayer2D.new()
var level := 0.0
@onready var lamp = get_parent().lantern
@onready var audio := get_node("/root/GameAudio")
@onready var display := get_node("/root/DisplaySettings")


func _ready() -> void:
	add_to_group("hazards")
	z_index = -2
	sound.attenuation = 0.0
	sound.max_distance = 100000.0
	sound.panning_strength = 0.85
	add_child(sound)
	audio.settings_changed.connect(_volume)
	_start_tunnel()


func _start_tunnel() -> void:
	add_to_group("active_tunnels")
	phase = Phase.DIGGING
	age = 0.0
	previous_lamp = lamp.position
	velocity = Vector2.ZERO
	show()
	trail.clear()
	heading = position.direction_to(lamp.position)
	trail.append(position)
	_play(DIG, 0.26)


func _dive() -> void:
	# Keep the same creature and health bar. Towers lose it until it surfaces.
	position = enemy.position
	enemy.hide()
	enemy.remove_from_group("enemies")
	enemy.add_to_group("hazards")
	enemy.set_process(false)
	_start_tunnel()


func _physics_process(delta: float) -> void:
	if phase == Phase.DIGGING and delta > 0.0:
		velocity = (lamp.position - previous_lamp) / delta
		previous_lamp = lamp.position


func _volume() -> void:
	sound.volume_linear = level * audio.gain(&"effects")


func _play(stream: AudioStream, gain: float) -> void:
	level = gain
	_volume()
	sound.stream = stream
	if AudioServer.get_driver_name() != "Dummy":
		sound.play()


func _process(delta: float) -> void:
	if not lamp.running or is_queued_for_deletion():
		return
	age += delta
	match phase:
		Phase.DIGGING:
			var toward := position.direction_to(lamp.position)
			heading = toward.rotated(0.31 * sin(age * 6.0))
			position += heading * minf(SPEED * delta, position.distance_to(lamp.position))
			if position.distance_to(lamp.position) <= LOCK_DISTANCE:
				# Commit before the warning. The player can bait a miss even on Low.
				origin = position
				mark = lamp.position
				if enemy:
					var arena: Rect2 = get_parent().get_arena_rect().grow(-16.0)
					mark = (mark + velocity.limit_length(lamp.move_speed) * lead_time).clamp(arena.position, arena.end)
				phase = Phase.WARNING_UP
				age = 0.0
				_play(HEAVE, 0.37)
		Phase.WARNING_UP:
			var travel := maxf(0.24, origin.distance_to(mark) / SPEED)
			position = origin.lerp(mark, smoothstep(0, travel, age))
			if age >= WARNING:
				_breach()
		Phase.OPEN:
			if age > 1.6:
				hide()
				if not is_instance_valid(enemy):
					queue_free()
				return
	while trail[-1].distance_to(position) >= 9.0:
		trail.append(trail[-1].move_toward(position, 9.0))
		if trail.size() > 22:
			trail.remove_at(0)
	queue_redraw()


func _breach() -> void:
	phase = Phase.OPEN
	age = 0.0
	_play(BREACH, 0.51)
	remove_from_group("active_tunnels")
	var repeat := enemy != null
	if not repeat:
		enemy = BURROWER.new()
		enemy.target = lamp
		enemy.assist_movement_factor = get_parent().enemy_movement_multiplier()
		enemy.dive.connect(_dive)
	enemy.position = mark
	enemy.heading = mark.direction_to(lamp.position) if mark != lamp.position else heading
	enemy.chase = randf_range(5.0, 7.0)
	if repeat:
		enemy.age = 0.0
		enemy.digging = 0.0
		enemy.body.scale = Vector2.ONE
		enemy.remove_from_group("hazards")
		enemy.add_to_group("enemies")
		enemy.set_process(true)
		enemy.show()
		enemy.body.queue_redraw()
	else:
		get_parent().add_child(enemy)
	var before: float = lamp.health
	if mark.distance_to(lamp.position) <= RADIUS:
		lamp.take_damage(DAMAGE, "burrower", "Emergence")
	breached.emit(repeat, before - lamp.health)


func _draw() -> void:
	var fade := 1.0
	if phase == Phase.WARNING_UP:
		fade = 1.0 - smoothstep(0.08, 0.84, age)
	elif phase == Phase.OPEN:
		fade = 0.0
	if fade > 0.0:
		_draw_trail(fade)
	if phase == Phase.DIGGING:
		_mound(Vector2.ZERO, 16, age)
	elif phase == Phase.WARNING_UP:
		_draw_warning(mark - position, age / WARNING)
	else:
		_draw_crater()


func _rock(p: Vector2, size: float, angle: float, alpha: float) -> void:
	draw_set_transform(p, angle, Vector2.ONE * size)
	draw_colored_polygon([Vector2(-1, 0.15), Vector2(-0.56, -0.8), Vector2(0.58, -0.62),
			Vector2(1, 0.2), Vector2(0.28, 0.85), Vector2(-0.71, 0.62)], Color(SOIL, alpha))
	draw_colored_polygon([Vector2(-0.88, 0), Vector2(-0.5, -0.73), Vector2(0.52, -0.6),
			Vector2(0.74, 0), Vector2(-0.1, 0.28)], Color("#754750", alpha))
	draw_colored_polygon([Vector2(-0.88, 0), Vector2(-0.5, -0.73), Vector2(0.52, -0.6),
			Vector2(-0.32, -0.39)], Color("#e3a171", alpha))
	draw_set_transform(Vector2.ZERO)


func _draw_trail(fade: float) -> void:
	var prev := trail[0] - position
	for i in range(1, trail.size()):
		var p := trail[i] - position
		var fraction := float(i) / trail.size()
		var strength := fraction * fade
		var side := prev.direction_to(p).orthogonal()
		draw_line(prev, p, Color(SOIL, strength), 24 * fraction, true)
		draw_line(prev, p, Color(JADE, strength * 0.26), 8.0, true)
		draw_line(prev, p, Color(JADE, strength), 2.7, true)
		for s: int in [-1, 1]:
			var edge := p + side * s * fraction * (11 + 4 * cos(trail[i].x))
			_rock(edge, 3 + 6 * fraction, trail[i].y, strength)
		prev = p
	if display.reduce_effects:
		return
	for i in 16:
		var t := fposmod(age * 2.1 + i * 0.31, 1.0)
		var side := heading.orthogonal() * (1 if i % 2 else -1)
		var p := (side * (25 + i % 7 * 3) - heading * 95) * t
		p.y -= sin(PI * t) * 13
		_rock(p, 2.0 + i % 3, t * 9 + i, (1.0 - t) * fade)


func _mound(center: Vector2, radius: float, time: float) -> void:
	draw_texture_rect(GLOW, Rect2(center - Vector2.ONE * 47, Vector2.ONE * 94), false, Color(JADE, 0.62))
	draw_circle(center, radius, SOIL, true, -1, true)
	for i in 10:
		var ray := Vector2.from_angle(i * TAU / 10)
		var lift := 0.0 if display.reduce_effects else 2.2 * sin(time * 21 + i)
		_rock(center + ray * (radius * 0.72 + lift), radius * (0.32 + i % 3 * 0.08), i * 2.3, 1)
	_rock(center, radius * 0.68, 0.21, 1)


func _draw_warning(center: Vector2, progress: float) -> void:
	# The teeth close inward. The outside rim stays at the actual damage radius.
	var rise := smoothstep(0, 0.92, progress)
	var tint := JADE.lerp(Color("#fff7c1"), rise * rise)
	draw_circle(center, RADIUS, Color(0.02, 0.11, 0.14, 0.55 + rise * 0.21))
	draw_texture_rect(GLOW, Rect2(center - Vector2.ONE * 81, Vector2.ONE * 162), false, Color(JADE, 0.35 + 0.55 * rise))
	draw_arc(center, RADIUS, 0, TAU, 72, SOIL, 5.0, true)
	draw_arc(center, RADIUS, 0, TAU, 72, tint, 1.8 if not display.strong_danger_cues else 3.5, true)
	for i in 16:
		var a := TAU * i / 16
		var ray := Vector2.from_angle(a)
		_rock(center + ray * (RADIUS - 7), 5 + 4 * rise, a, 0.92)
		draw_line(center + ray * (RADIUS - 3), center + ray * (RADIUS - 6 - 9 * rise), tint, 2.3, true)
	_mound(center, 13 + 18 * rise, age)
	for side in [-1.0, 1.0]:
		var p := center + Vector2(side * (RADIUS - 5 - 12 * rise), 9)
		draw_set_transform(p, -PI * 0.5 + side * 0.24, Vector2(1, side) * (1.28 + 0.42 * rise))
		draw_texture_rect(CLAW, Rect2(-7, -17, 34, 27), false)
	draw_set_transform(Vector2.ZERO)


func _draw_crater() -> void:
	var fade := 1.0 - smoothstep(0.4, 1.6, age)
	draw_circle(Vector2.ZERO, RADIUS * 0.71, Color(SOIL, 0.83 * fade), true, -1, true)
	for i in 18:
		var ray := Vector2.from_angle(i * TAU / 18)
		_rock(ray * (RADIUS * 0.68 + 4 * sin(i * 3.8)), 7 + i % 5, i, fade)
	if display.reduce_effects or age >= 0.72:
		return
	draw_texture_rect(GLOW, Rect2(-92, -92, 184, 184), false, Color(JADE, exp(-age * 7.5)))
	for i in 34:
		var t := minf(1.0, age * (1.4 + (i % 6) * 0.19))
		var p := Vector2.from_angle(i * 2.4) * (24 + (40 + i % 8 * 7) * t)
		p.y -= (25 + i % 6 * 7) * sin(PI * t)
		_rock(p, 3 + i % 5, i + t * 6, 1 - t)
