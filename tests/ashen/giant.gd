extends "res://enemies/enemy.gd"

const ATLAS := preload("res://tests/ashen/giant.svg")
const GLOW := preload("res://art/glow.svg")
const STEP := preload("res://tests/ashen/tread.ogg")
const FRACTURE := preload("res://tests/ashen/fracture.ogg")
const FALL := preload("res://tests/ashen/rockfall.ogg")
const ARMOR := 2.5
const STRIDE := 24.0
enum Part { CORE, CHEST, SHOULDER, HAND, FOOT, HEAD, CRACK, STONE, BURNING_HAND }

var stage := 0
var distance_walked := 0.0
var age := 0.0
var step_sound := AudioStreamPlayer2D.new()
@onready var display := get_node("/root/DisplaySettings")
@onready var audio := get_node("/root/GameAudio")


func _ready() -> void:
	rime_radius = 57.0
	max_health = 112.0
	speed = 38.0
	turn_speed = 1.8
	contact_distance = 47.0
	contact_damage_per_second = 24.0
	super._ready()
	body.rotation = 0.0
	step_sound.stream = STEP
	step_sound.attenuation = 0.0
	add_child(step_sound)
	audio.settings_changed.connect(_mix)
	_mix()


func _mix() -> void:
	step_sound.volume_linear = audio.gain(&"effects") * 0.23


func _process(delta: float) -> void:
	var previous := position
	super._process(delta)
	# Keep the silhouette upright. Footfalls follow actual distance, including slows.
	body.rotation = 0.0
	if frozen or freeze_left > 0.0 or is_queued_for_deletion():
		return
	age += delta
	var old_step := floori(distance_walked / STRIDE)
	distance_walked += previous.distance_to(position)
	if floori(distance_walked / STRIDE) != old_step and AudioServer.get_driver_name() != "Dummy":
		step_sound.pitch_scale = 1.0 if old_step % 2 else 0.87
		step_sound.play()
	if not display.reduce_effects:
		body.queue_redraw()


func take_damage(amount: float, play_hit_sound := true) -> void:
	if health <= 0.0 or is_queued_for_deletion() or amount <= 0.0:
		return
	# A light hit always chips the shell. At half health every shot lands in full.
	var previous := stage
	var damage := maxf(amount * 0.2, amount - ARMOR) if stage < 2 else amount
	super.take_damage(damage, play_hit_sound and stage >= 2)
	stage = floori(4.0 * (1.0 - health / max_health))
	if stage == previous:
		return
	body.queue_redraw()
	var pieces := Rubble.new()
	pieces.position = position
	pieces.stage = stage
	get_parent().add_child(pieces)


func set_hit_flash(active: bool) -> void:
	hit_flash = active
	body.self_modulate = Color(1.55, 1.22, 1.08) if active and not display.reduce_effects else Color.WHITE


class Art:
	static func tile(canvas: Node2D, part: Part, at: Vector2, angle := 0.0, size := Vector2.ONE, color := Color.WHITE) -> void:
		canvas.draw_set_transform(at, angle, size)
		var cell := Vector2(part % 3, floori(part / 3.0)) * 320
		canvas.draw_texture_rect_region(ATLAS, Rect2(-40, -40, 80, 80), Rect2(cell, Vector2(320, 320)), color)
		canvas.draw_set_transform(Vector2.ZERO)


func _draw_body() -> void:
	var motion: bool = not display.reduce_effects
	var cycle := PI * distance_walked / STRIDE
	var swing := sin(cycle) if motion else 0.0
	var sway := cos(cycle) if motion else 0.0
	var pulse := sin(age * 3.8) if motion else 0.0
	var lean := Vector2(heading.x * 4.0 + sway * 2.4, -absf(swing) * 3 + pulse)
	body.draw_texture_rect(GLOW, Rect2(-84, 10, 168, 66), false, Color(0.03, 0.01, 0.05, 0.98))
	if stage >= 2:
		body.draw_texture_rect(GLOW, Rect2(lean - Vector2.ONE * 80, Vector2.ONE * 160), false,
				Color(1.0, 0.19, 0.03, 0.54 + 0.13 * pulse))
	for side: int in [-1, 1]:
		var scale_side := Vector2(-side, 1)
		var lift := maxf(0, swing * side)
		Art.tile(body, Part.FOOT, Vector2(side * 14 + heading.x * 6 * sway * side, 33 - 9 * lift),
				0.14 * side * lift, scale_side)
	Art.tile(body, Part.CORE, lean)
	if stage < 2:
		Art.tile(body, Part.CHEST, lean)
		if stage == 1:
			Art.tile(body, Part.CRACK, lean, 0, Vector2.ONE, Color(1, 1, 1, 0.89 + 0.11 * pulse))
	for side: int in [-1, 1]:
		var scale_side := Vector2(-side, 1)
		var fist := lean + Vector2(side * (37 + 2 * swing), 12 + side * sway * 6)
		Art.tile(body, Part.BURNING_HAND if stage >= 3 else Part.HAND, fist, side * -0.16 + swing * 0.13, scale_side)
		if stage < 3:
			var shoulder := lean + Vector2(side * 30, -18 + side * sway * 2)
			Art.tile(body, Part.SHOULDER, shoulder, 0.08 * sway, scale_side)
	var face := lean + Vector2(heading.x * 5, -17 + heading.y * 3)
	Art.tile(body, Part.HEAD, face, heading.x * 0.09)
	if stage == 3 and motion:
		for i in 12:
			var t := fposmod(age * 1.25 + i * 0.38, 1.0)
			var p := Vector2((29 + 13 * t) * (-1 if i % 2 else 1), 10 - t * (45 + i % 4 * 11))
			body.draw_line(p, p + Vector2(2, 4), Color(1, 0.45 + t * 0.43, 0.09, 1 - t), 1.7, true)


func _draw() -> void:
	if health_bar_visible():
		draw_rect(Rect2(-27, -65, 54, 5), Color("#140f1e"))
		draw_rect(Rect2(-26, -64, 52 * health / max_health, 3), Color("#ffa356"))


# Separate from the enemy so a killing blow can leave cooling debris.
class Rubble extends Node2D:
	var stage: int
	var age := 0.0
	var sound := AudioStreamPlayer2D.new()
	@onready var audio := get_node("/root/GameAudio")
	@onready var display := get_node("/root/DisplaySettings")

	func _ready() -> void:
		add_to_group("hazards")
		z_index = -1
		sound.attenuation = 0.0
		sound.stream = FALL if stage == 4 else FRACTURE
		sound.pitch_scale = 1.14 - stage * 0.09 if stage < 4 else 1.0
		add_child(sound)
		audio.settings_changed.connect(_mix)
		_mix()
		if AudioServer.get_driver_name() != "Dummy":
			sound.play()

	func _mix() -> void:
		sound.volume_linear = audio.gain(&"effects") * (0.57 if stage == 4 else 0.4)

	func _process(delta: float) -> void:
		age += delta
		if age > (3.6 if stage == 4 else 1.4):
			queue_free()
			return
		queue_redraw()

	func _draw() -> void:
		var end := stage == 4
		var fade := 1.0 - smoothstep(1.5 if end else 0.55, 3.6 if end else 1.4, age)
		var motion: bool = not display.reduce_effects
		if end:
			draw_texture_rect(GLOW, Rect2(-84, -70, 168, 168), false, Color(1, 0.21, 0.05, fade))
		if motion and (stage == 2 or stage == 3):
			var t := minf(1, age * 1.65)
			for s: int in [-1, 1]:
				var p := Vector2(s * (25 + t * 51), 37 * t - 35 * sin(PI * t))
				var size := 1.0 - t * 0.56
				if stage == 3:
					Art.tile(self, Part.SHOULDER, p, s * t * 4, Vector2(-s, 1) * size, Color(1, 1, 1, fade))
				else:
					# Peel the actual two halves of the chest away from the core.
					draw_set_transform(p, s * t * 4, Vector2.ONE * size)
					var region := Rect2(320 if s < 0 else 480, 0, 160, 320)
					draw_texture_rect_region(ATLAS, Rect2(-20, -40, 40, 80), region, Color(1, 1, 1, fade))
					draw_set_transform(Vector2.ZERO)
		if not motion and not end:
			return
		for i: int in range(20 if end else 7):
			var t := minf(1.0, age * (1.45 + 0.25 * (i % 5))) if motion else 1.0
			var ray := Vector2.from_angle(i * 2.4 + stage)
			var radius: float = 8 + i * 2 if end else 45 + i * 5
			var p := ray * radius * t + Vector2(0, 21 * t - (26 + i % 4 * 11) * sin(PI * t))
			Art.tile(self, Part.STONE, p, i + t * 5, Vector2.ONE * (0.24 + i % 4 * 0.14), Color(1, 1, 1, fade))
			if end and i % 2 == 1:
				draw_texture_rect(GLOW, Rect2(p - Vector2.ONE * 16, Vector2.ONE * 32), false,
						Color(1, 0.28, 0.03, fade * (1.0 - t * 0.32)))
