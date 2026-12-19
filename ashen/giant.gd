extends "res://ashen/grove_enemy.gd"

const ATLAS := preload("res://ashen/giant.svg")
const GLOW := preload("res://art/glow.svg")
const STEP := preload("res://ashen/tread.ogg")
const FRACTURE := preload("res://ashen/fracture.ogg")
const FALL := preload("res://ashen/rockfall.ogg")
const SLAM := preload("res://ashen/fracture.gd")
const WINDUP := 1.4
const RECOVERY := 0.85
const ARMOR := 2.5
const VORTEX_RESPONSE := 0.3
const STRIDE := 24.0
enum Part { CORE, CHEST, SHOULDER, HAND, FOOT, HEAD, CRACK, STONE, BURNING_HAND }

var stage := 0
var cooldown := 2.4
var interval := 8.0
var windup := 0.0
var recoil := 0.0
var hammer_side := 1.0
var paths: Array[PackedVector2Array] = []
var rumble := AudioStreamPlayer2D.new()
var distance_walked := 0.0
var age := 0.0
var step_sound := AudioStreamPlayer2D.new()
@onready var display := get_node("/root/DisplaySettings")
@onready var audio := get_node("/root/GameAudio")


func _ready() -> void:
	contact_source = "giant"
	rime_radius = 57.0
	max_health = 112.0
	speed = 38.0
	turn_speed = 1.8
	contact_distance = 47.0
	contact_damage_per_second = 24.0
	super._ready()
	body.rotation = 0.0
	hammer_side = -1.0 if heading.x < 0 else 1.0
	rumble.stream = FRACTURE
	rumble.pitch_scale = 0.65
	rumble.attenuation = 0.0
	add_child(rumble)
	step_sound.stream = STEP
	step_sound.attenuation = 0.0
	add_child(step_sound)
	audio.settings_changed.connect(_mix)
	_mix()


func _mix() -> void:
	rumble.volume_linear = audio.gain(&"effects") * 0.45
	step_sound.volume_linear = audio.gain(&"effects") * 0.23


func _process(delta: float) -> void:
	if windup > 0 and (frozen or freeze_left > 0):
		windup = 0.0
		cooldown = interval
		rumble.stop()
		paths.clear()
		body.queue_redraw()
		queue_redraw()
	var previous := position
	super._process(delta)
	# Keep the silhouette upright. Footfalls follow actual distance, including slows.
	body.rotation = 0.0
	if frozen or freeze_left > 0.0 or is_queued_for_deletion():
		return
	age += delta
	_attack(delta)
	var old_step := floori(distance_walked / STRIDE)
	distance_walked += previous.distance_to(position)
	if floori(distance_walked / STRIDE) != old_step and AudioServer.get_driver_name() != "Dummy":
		step_sound.pitch_scale = 1.0 if old_step % 2 else 0.87
		step_sound.play()
	if not display.reduce_effects or windup > 0 or recoil > 0:
		body.queue_redraw()


func _move(delta: float, factor: float) -> void:
	if windup <= 0 and recoil <= 0:
		super._move(delta, factor)


func _anvil() -> Vector2:
	return Vector2(hammer_side * 61, 38)


func _attack(delta: float) -> void:
	cooldown -= delta
	if recoil > 0:
		recoil = maxf(0, recoil - delta)
		if recoil == 0:
			body.queue_redraw()
		return
	if windup > 0:
		windup = maxf(0.0, windup - delta)
		queue_redraw()
		if windup == 0:
			var slam := SLAM.new()
			slam.paths = paths
			slam.position = position + _anvil()
			get_parent().add_child(slam)
			paths = []
			recoil = RECOVERY
			cooldown = interval
			step_sound.pitch_scale = 0.55
			if AudioServer.get_driver_name() != "Dummy":
				step_sound.play()
		return
	var to_lamp := target.position - (position + _anvil())
	if cooldown <= 0 and to_lamp.length() <= SLAM.LENGTH:
		var axis := to_lamp.normalized() if to_lamp.length_squared() > 0 else Vector2.RIGHT * hammer_side
		paths = SLAM.plan(axis, stage)
		windup = WINDUP
		queue_redraw()
		if AudioServer.get_driver_name() != "Dummy":
			rumble.play()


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
	var swing := sin(cycle) if motion and windup <= 0 and recoil <= 0 else 0.0
	var sway := cos(cycle) if motion else 0.0
	var pulse := sin(age * 3.8) if motion else 0.0
	var lean := Vector2(heading.x * 4.0 + sway * 2.4, -absf(swing) * 3 + pulse)
	var charge := 1.0 - windup / WINDUP if windup > 0 else 0.0
	var drop := pow(clampf((charge - 0.855) / 0.145, 0, 1), 2.5)
	var lift_arm := smoothstep(0.04, 0.75, charge) * (1.0 - drop)
	var crush := 1.0 - smoothstep(0.03, RECOVERY, RECOVERY - recoil) if recoil > 0 else drop
	lean += Vector2(hammer_side * (crush * 9 - lift_arm * 5), crush * 9 - lift_arm * 4)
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
		if side != hammer_side:
			Art.tile(body, Part.BURNING_HAND if stage >= 3 else Part.HAND, fist, side * -0.16 + swing * 0.13, scale_side)
		if stage < 3:
			var shoulder := lean + Vector2(side * 30, -18 + side * sway * 2)
			Art.tile(body, Part.SHOULDER, shoulder, 0.08 * sway, scale_side)
	_draw_hammer(lean, swing, lift_arm, crush, charge)
	var face := lean + Vector2(heading.x * 5, -17 + heading.y * 3)
	Art.tile(body, Part.HEAD, face, heading.x * 0.09)
	if stage == 3 and motion:
		for i in 12:
			var t := fposmod(age * 1.25 + i * 0.38, 1.0)
			var p := Vector2((29 + 13 * t) * (-1 if i % 2 else 1), 10 - t * (45 + i % 4 * 11))
			body.draw_line(p, p + Vector2(2, 4), Color(1, 0.45 + t * 0.43, 0.09, 1 - t), 1.7, true)


func _draw_hammer(lean: Vector2, swing: float, lift_arm: float, crush: float, charge: float) -> void:
	var side := hammer_side
	var shoulder := lean + Vector2(side * 29, -8)
	var fist := Vector2(side * (51 + 3 * swing), 18 + 4 * swing)
	fist = fist.lerp(Vector2(side * 55, -66), lift_arm).lerp(_anvil() - Vector2(0, 19), crush)
	fist.x += side * 18 * sin(lift_arm * PI)
	var elbow := shoulder.lerp(fist, 0.52) + Vector2(side * (9 + 12 * lift_arm), 5)
	var fire := minf(1, 0.16 + stage * 0.09 + charge + crush * 0.75)
	var arm := PackedVector2Array([shoulder, elbow, fist])
	body.draw_polyline(arm, Color("#100b17"), 26, true)
	body.draw_polyline(arm, Color("#563743"), 19, true)
	body.draw_polyline(arm, Color(1.5, 0.27, 0.03, fire), 7, true)
	Art.tile(body, Part.STONE, shoulder.lerp(elbow, 0.35), -0.6 * side, Vector2(0.86, 0.95))
	Art.tile(body, Part.STONE, elbow, 0.45 * side, Vector2(1.05, 1.05))
	if charge > 0:
		var spark := lean.lerp(shoulder, minf(1, charge * 3))
		spark = spark.lerp(elbow, smoothstep(0.3, 0.54, charge)).lerp(fist, smoothstep(0.54, 0.72, charge))
		body.draw_texture_rect(GLOW, Rect2(spark - Vector2.ONE * 50, Vector2.ONE * 100), false, Color(1.7, 0.46, 0.06, 0.86))
	var angle := side * (0.20 + 0.14 * swing - 0.65 * lift_arm) * (1.0 - crush)
	body.draw_set_transform(fist, angle, Vector2(side, 1))
	body.draw_texture_rect(GLOW, Rect2(-58, -56, 116, 116), false, Color(1.5, 0.29, 0.035, fire))
	# Slabs of basalt with a single incandescent seam running between the knuckles.
	body.draw_colored_polygon([Vector2(-27,-12),Vector2(-13,-30),Vector2(14,-28),Vector2(29,-11),Vector2(32,12),Vector2(14,23),Vector2(-20,21),Vector2(-30,6)], Color("#100a17"))
	body.draw_colored_polygon([Vector2(-23,-9),Vector2(-10,-25),Vector2(12,-23),Vector2(25,-8),Vector2(27,10),Vector2(12,19),Vector2(-18,18),Vector2(-25,6)], Color(0.7 + fire, 0.13 + fire * fire * 0.57, 0.025))
	var rim := Color(0.65 + fire * 0.55, 0.36 + fire * 0.34, 0.29)
	_plate([Vector2(-24,-12), Vector2(-13,-27), Vector2(10,-29), Vector2(1,-17), Vector2(4,-10), Vector2(-13,-6)], rim)
	_plate([Vector2(5,-17), Vector2(15,-26), Vector2(29,-11), Vector2(29,2), Vector2(14,-4), Vector2(9,-10)], rim)
	_plate([Vector2(-29,3),Vector2(-23,-9),Vector2(-13,-3),Vector2(-15,9),Vector2(-20,17),Vector2(-26,12)], rim)
	for i in 3:
		var x := -13 + i * 14
		var y := -3 - (4 if i == 1 else 0)
		_plate([Vector2(x,y + 4),Vector2(x + 6,y),Vector2(x + 13,y + 4),Vector2(x + 11,15),Vector2(x + 2,19),Vector2(x - 1,14)], rim)
	body.draw_set_transform(Vector2.ZERO)


func _plate(points: PackedVector2Array, rim: Color) -> void:
	body.draw_colored_polygon(points, Color("#241928"))
	var center := (points[0] + points[3]) * 0.5
	body.draw_colored_polygon([points[0], points[1], points[2], center], Color("#6a4950"))
	body.draw_colored_polygon([points[0], center, points[-1]], Color("#412f42"))
	body.draw_polyline([points[0], points[1], points[2]], rim, 1.6, true)


func _draw() -> void:
	if windup > 0:
		draw_set_transform(_anvil())
		SLAM.warning(self, paths, 1 - windup / WINDUP, display.strong_danger_cues)
		draw_set_transform(Vector2.ZERO)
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
