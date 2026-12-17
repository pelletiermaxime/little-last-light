extends Node2D

const ATLAS := preload("res://art/rainkeeper.svg")
const HOOD := Rect2(0, 0, 384, 384)
const SLEEVE := Rect2(384, 0, 384, 384)
const CROWN := Rect2(0, 384, 384, 384)
const EYES := Rect2(384, 384, 384, 384)
# Reuse the crown's suspended droplet at each cuff.
const DROP := Rect2(175, 507, 34, 57)

@onready var boss := get_parent()
@onready var display := get_node("/root/DisplaySettings")
var clock := 0.0
var gaze := Vector2.ZERO
var lift := 0.0
var animated := false


func _ready() -> void:
	# Keep the warning circles and health bar in front of the sleeves.
	show_behind_parent = true
	display.changed.connect(_settings)
	_settings()


func _settings() -> void:
	animated = not display.reduce_effects and display.quality != display.Quality.LOW
	if not animated:
		clock = 0.0
	advance(0.0)


func advance(delta: float) -> void:
	# Keep looking at the original mark even if the lantern has already dodged.
	if boss.attack == boss.Attack.WARNING or boss.attack == boss.Attack.ACTIVE:
		gaze = global_position.direction_to(boss.mark)
	elif is_instance_valid(boss.target):
		gaze = global_position.direction_to(boss.target.global_position)
	lift = 0.0
	if animated:
		clock += delta
		if boss.attack == boss.Attack.WARNING:
			lift = smoothstep(0.0, 0.93, 1.0 - boss.remaining / boss.POOL_WARNING)
		elif boss.attack == boss.Attack.ACTIVE:
			lift = 1.0 - smoothstep(0.0, 0.16, boss.RAIN_STRIKE_INTERVAL - boss.remaining)
	queue_redraw()


func _part(region: Rect2, point: Vector2, angle: float, size: Vector2, intensity := 1.0) -> void:
	draw_set_transform(point, angle, size)
	draw_texture_rect_region(ATLAS, Rect2(-48, -48, 96, 96), region,
		Color(intensity, intensity, intensity))


func _draw() -> void:
	boss._draw_status(self, 96.0)
	var breath := sin(clock * 2.1)
	var rise := smoothstep(0.0, 1.8, 3.0 - boss.arrival_remaining) if animated else 1.0
	var drift := sin(clock * 1.53)
	var center := Vector2(drift * 1.4, 1.8 * breath + 7.0 * (1.0 - rise) - lift * 2.5)
	var light := 1.0 + 0.28 * maxf(0.0, display.hdr_peak - 1.0)
	var charge := lift if animated else (1.0 if boss.attack == boss.Attack.WARNING else 0.0)
	# Raise the cloak on the same clock as the falling water, then let it drop.
	for side in [-1.0, 1.0]:
		var sway: float = drift * side * 0.09 + breath * 0.06
		var shoulder := center + Vector2(side * (12.0 + rise * 2.0), -6.0 - 4.0 * lift)
		var angle: float = -side * (-0.16 + sway + lift * 1.07)
		_part(SLEEVE, shoulder, angle, Vector2(-side * 0.84, 0.88), 1.0 + charge * 0.6)
		if lift > 0.0:
			var tip := shoulder + Vector2(side * 11.0, 35.0).rotated(angle)
			draw_set_transform(tip, 0)
			draw_texture_rect_region(ATLAS, Rect2(-1.9 * lift, -1, 3.8 * lift, 8 * lift), DROP)
	_part(HOOD, center, drift * 0.035, Vector2(1, 0.78 + 0.22 * rise))
	var eyes := center + gaze * Vector2(3.0, 2.0)
	_part(EYES, eyes, 0, Vector2(1, 0.86 + 0.24 * charge), light * (1.0 + charge * 0.28))
	var crown := center + Vector2(gaze.x, -20.0 - 3.5 * lift + breath * 0.65)
	if boss.enraged:
		draw_set_transform(crown, 0)
		for i: int in boss.ENRAGED_STRIKES:
			var angle := -PI / 2 + (i - 2) * 0.49
			var point := Vector2.from_angle(angle) * (22.0 + charge * 3.0)
			draw_texture_rect_region(ATLAS, Rect2(point - Vector2(3, 5), Vector2(6, 10)), DROP, Color(1.8, 0.65, 1.5))
	_part(CROWN, crown, drift * 0.05, Vector2.ONE * (1.12 if boss.enraged else 0.92), 1.0 + 0.38 * charge * light)
