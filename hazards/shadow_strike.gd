extends Node2D

const QUIET_START = preload("res://game/encounter_schedule.gd").QUIET_START
const RADIUS := 65.0
const DAMAGE := 8.0
const RISE := preload("res://audio/night/shadow_rise.ogg")
const IMPACT := preload("res://audio/night/shadow_burst.ogg")
const GLOW := preload("res://art/glow.svg")
const PURPLE := Color("#b266ff")
const DEEP := Color("#140724")
const HOT := Color("#fff2ff")

var age := 0.0
var warning := 2.5
var fired := false
var phase := 0.0
var voice := AudioStreamPlayer.new()
var roots: Array[PackedVector2Array] = []
@onready var game := get_parent()
@onready var display := get_node("/root/DisplaySettings")
@onready var audio := get_node("/root/GameAudio")


func _ready() -> void:
	add_to_group("hazards")
	z_index = 2
	phase = fposmod(position.x * 0.13 + position.y * 0.31, TAU)
	var local_rng := RandomNumberGenerator.new()
	local_rng.seed = int(phase * 7919)
	for i in 8:
		var ray := PackedVector2Array([Vector2.ZERO])
		var dir := Vector2.from_angle(i * TAU / 8.0 + phase + local_rng.randf_range(-0.15, 0.15))
		for j in range(1, 7):
			ray.append(dir * (j * 10.0) + dir.orthogonal() * local_rng.randf_range(-6.5, 6.5))
		roots.append(ray)
	add_child(voice)
	audio.settings_changed.connect(_mix)
	_sound(RISE, 2.5 / warning)


func _mix() -> void:
	voice.volume_linear = audio.gain(&"effects") * (0.72 if fired else 0.53)


func _sound(stream: AudioStream, pitch: float) -> void:
	voice.stream = stream
	voice.pitch_scale = pitch
	_mix()
	if AudioServer.get_driver_name() != "Dummy":
		voice.play()


func _process(delta: float) -> void:
	if game.phase != game.Phase.RUNNING or game.encounters.final_boss_spawned or game.encounter_time() >= QUIET_START:
		voice.stop()
		queue_free()
		return
	age += delta
	if not fired and age >= warning:
		fired = true
		_sound(IMPACT, 1.0)
		if not display.reduce_effects and display.quality == display.Quality.HIGH:
			var effects := game.get_node("MajorEffects")
			effects._kick(1.05)
			effects.set_process(true)
		if global_position.distance_squared_to(game.lantern.global_position) <= RADIUS * RADIUS:
			game.lantern.take_damage(DAMAGE, "shadow_strike", "Eruption")
	if age > warning + 0.9:
		queue_free()
	queue_redraw()


func _glow(center: Vector2, size: Vector2, tint: Color) -> void:
	draw_texture_rect(GLOW, Rect2(center - size * 0.5, size), false, tint)


func _draw() -> void:
	var t := clampf(age / warning, 0.0, 1.0)
	var a := maxf(0.0, age - warning)
	var reduced: bool = display.reduce_effects
	var detail: bool = not reduced and display.quality > display.Quality.LOW
	var opacity := 1.0 - smoothstep(0.1, 0.57, a)
	if opacity <= 0:
		return
	var bright := PURPLE.lerp(Color("#ffb6ff"), smoothstep(0.64, 1.0, t))
	if not fired:
		_draw_warning(t, bright, detail)
	var spread := 1.0 if reduced else 0.33 + 0.67 * smoothstep(0, 0.92, t)
	for path in roots:
		var pieces := PackedVector2Array()
		for v in path:
			pieces.append(v * spread)
		draw_polyline(pieces, Color(DEEP, opacity), 5.2, true)
		draw_polyline(pieces, Color(bright, opacity), 2.4, true)
		draw_polyline(pieces, Color(HOT, opacity * t), 0.95, true)
		if detail:
			var tip := pieces[4]
			draw_line(tip, tip + tip.rotated(0.97) * 0.42, Color(bright, opacity * 0.9), 1.6, true)
	if not fired:
		return
	if reduced:
		draw_circle(Vector2.ZERO, RADIUS, Color(PURPLE, opacity * 0.31))
		return
	_draw_impact(a, bright, opacity, detail)


func _draw_warning(t: float, bright: Color, detail: bool) -> void:
	var strong: bool = display.strong_danger_cues
	var rim := HOT if strong else bright
	draw_circle(Vector2.ZERO, RADIUS, Color("#110621", 0.49 + 0.18 * t))
	draw_arc(Vector2.ZERO, RADIUS, 0, TAU, 80, DEEP, 5.0, true)
	draw_arc(Vector2.ZERO, RADIUS, 0, TAU, 80, rim, 2.8 if strong else 1.6, true)
	draw_arc(Vector2.ZERO, RADIUS - 4, -PI / 2, -PI / 2 + TAU * t, 80, HOT, 3.0, true)
	for j in 4:
		var dir := Vector2.from_angle(j * PI / 2)
		var side := dir.orthogonal()
		var at := dir * RADIUS
		draw_colored_polygon(PackedVector2Array([at - dir * 8, at + side * 4, at + dir * 6, at - side * 4]), rim)
	if detail:
		_glow(Vector2.ZERO, Vector2.ONE * 165, Color("#a537ff", 0.27 + t * 0.48))
		for j in 14:
			var dir := Vector2.from_angle(j * 2.39996 + phase)
			var r := fposmod(t * 1.9 + j * 0.763, 1.0)
			var dot := dir * (64.0 - 56.0 * r)
			draw_line(dot, dot + dir * 5.0, Color("#f2c6ff", sin(r * PI)), 1.9, true)


func _draw_impact(a: float, bright: Color, opacity: float, detail: bool) -> void:
	var bloom := 1.0 - smoothstep(0.035, 0.42, a)
	var lift := 0.32 + 0.68 * smoothstep(0, 0.09, a)
	draw_arc(Vector2.ZERO, RADIUS, 0, TAU, 80, Color(HOT, bloom), 4 * bloom, true)
	_glow(Vector2.ZERO, Vector2(205, 143), Color("#d059ff", bloom))
	_glow(Vector2(0, -61), Vector2(89, 200), Color("#9131ff", bloom))
	for i in range(-3, 4):
		var x := i * 12.0
		var b := Vector2(x, 3 + cos(i * 3.4) * 6)
		var h := (147.0 - absf(x) * 2.4 + sin(phase + i * 7.8) * 17) * lift
		var tip := b + Vector2(x * 0.72 + 8 * sin(i * 1.5 + a * 11), -h)
		var w := Vector2.RIGHT * (13.0 - absf(x) * 0.13) * opacity
		var bend := b.lerp(tip, 0.51) + Vector2(cos(i + phase) * 9.0, 0)
		draw_colored_polygon(PackedVector2Array([b - w, bend - w * 0.4, tip, bend + w * 0.58, b + w]), Color(DEEP, bloom))
		var edge := PackedVector2Array([b - w, bend - w * 0.4, tip])
		draw_polyline(edge, Color(PURPLE, bloom), 3.8, true)
		draw_polyline(edge, Color(HOT, bloom), 1.3, true)
	if detail:
		for i in 22:
			var v := Vector2.from_angle(i * 2.4 + phase)
			var pt := v * (22 + 76 * sqrt(a)) - Vector2(0, (100 + i % 7 * 32) * a)
			draw_line(pt, pt + Vector2(1, 6) * opacity, Color(bright if i % 2 else HOT, opacity), 2, true)
