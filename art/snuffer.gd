extends Node2D

const ATLAS := preload("res://art/snuffer.svg")
const CORE := Rect2(0, 0, 384, 384)
const SHELL := Rect2(384, 0, 384, 384)
const EYE := Rect2(768, 0, 384, 384)
const PUPIL := Rect2(0, 384, 384, 384)
const ARC := Rect2(384, 384, 384, 384)
const RAY := Rect2(768, 384, 384, 384)
const GLOW := preload("res://art/glow.svg")
const VIOLET := Color("#bc9eff")
const EMBER := Color("#ff9a51")

@onready var boss := get_parent()
@onready var display := get_node("/root/DisplaySettings")
var animated := false
var clock := 0.0
var turn := 0.0
var gaze := Vector2.ZERO
var focus := 0.0
var spread := 0.0
var pulse := 0.0


func _ready() -> void:
	show_behind_parent = true
	display.changed.connect(_settings)
	_settings()


func _settings() -> void:
	animated = not display.reduce_effects and display.quality != display.Quality.LOW
	if not animated:
		clock = 0.0
		turn = 0.0
	advance(0.0)


func advance(delta: float) -> void:
	# Read the actual attack timers so slow, pause and long frames stay in sync.
	if animated:
		clock += delta
		turn += delta * (0.27 if boss.enraged else 0.14)
	focus = 0.0
	spread = 0.0
	pulse = 0.0
	if is_instance_valid(boss.target):
		gaze = global_position.direction_to(boss.target.global_position)
	match boss.attack:
		boss.Attack.VOLLEY_WARNING:
			focus = smoothstep(0.0, 0.9, 1.0 - boss.remaining) if animated else 1.0
		boss.Attack.VOLLEY:
			gaze = boss.heading
			focus = 1.0
			if animated:
				pulse = 1.0 - smoothstep(0.0, 0.18, boss.VOLLEY_INTERVAL - boss.remaining)
		boss.Attack.RING_WARNING:
			spread = smoothstep(0.0, 0.9, 1.0 - boss.remaining) if animated else 1.0
		boss.Attack.RINGS:
			spread = 1.0
			if animated:
				pulse = 1.0 - smoothstep(0.0, 0.32, boss.RING_INTERVAL - boss.remaining)
		boss.Attack.RECOVERY:
			if animated:
				var duration: float = boss.DESPERATION_RECOVERY_TIME if boss.desperate else boss.RECOVERY_TIME
				var settle := 1.0 - smoothstep(0.0, 0.38, duration - boss.remaining)
				if boss.volley_next:
					spread = settle
				else:
					focus = settle
	gaze *= 1.0 - spread
	queue_redraw()


func _part(region: Rect2, point: Vector2, angle: float, size: Vector2, tint := Color.WHITE) -> void:
	# The enemy base turns the body to aim. Keep the eclipse upright around the moving eye.
	draw_set_transform(point.rotated(-rotation), angle - rotation, size)
	draw_texture_rect_region(ATLAS, Rect2(-48, -48, 96, 96), region, tint)


func _draw() -> void:
	boss._draw_status(self, 100.0)
	var rise := smoothstep(0.0, 2.4, 3.0 - boss.arrival_remaining) if animated else 1.0
	var breath := sin(clock * 2.6)
	var heat := EMBER if boss.desperate else (Color("#df95ff") if boss.enraged else VIOLET)
	var light := 1.0 + 0.24 * maxf(0.0, display.hdr_peak - 1.0)
	var halo := 0.78 + 0.16 * rise + 0.18 * spread + 0.08 * pulse * spread
	draw_texture_rect(GLOW, Rect2(-67, -67, 134, 134), false, Color(heat, 0.44 + spread * 0.16))
	for i in 6:
		var angle := turn + TAU * i / 6
		_part(ARC, Vector2.ZERO, angle, Vector2.ONE * halo, heat * Color(light, light, light))
		if boss.enraged and not boss.desperate:
			_part(RAY, Vector2.ZERO, angle, Vector2(0.74, halo), heat)
	if boss.desperate:
		for i in 8:
			var angle := TAU * i / 8 - clock * 0.36
			var flare := 0.95 + spread * 0.17 + 0.04 * sin(clock * 5 + i * 2.1)
			_part(RAY, Vector2.ZERO, angle, Vector2(1.15, flare), EMBER * Color(light, light, light))
	var center := Vector2(0, 1.25 * breath)
	var size := 0.72 + 0.28 * rise
	_part(CORE, center, 0, Vector2.ONE * size)
	var gap := 3.5 * spread + 1.4 * pulse + (3.0 if boss.enraged else 0.0)
	for side in [-1.0, 1.0]:
		var offset := center + Vector2(side * gap, 0)
		var tilt: float = side * (0.13 * spread - 0.06 * focus + 0.025 * breath)
		_part(SHELL, offset, tilt, Vector2(-side * size, size))
	var eye := center + gaze * Vector2(3.0, 2.0)
	var height := (0.08 + 0.92 * rise) * (1.0 + 0.36 * spread - 0.32 * focus + pulse * 0.28)
	var color := heat.lerp(Color.WHITE, 0.50)
	if not boss.desperate:
		color = color.lerp(Color("#c0f5ff"), focus)
	_part(EYE, eye, 0, Vector2(size, height), color * Color(light, light, light))
	var offset := gaze * Vector2(4.5, 1.6 * height)
	_part(PUPIL, eye + offset, 0, Vector2(1.0 - focus * 0.30, height * 0.79))
