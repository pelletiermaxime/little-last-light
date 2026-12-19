extends "res://ashen/grove_enemy.gd"

signal defeated

const ART := preload("res://ashen/furnace_art.gd")
const HEALTH := preload("res://ui/boss_health.gd")
const ARRIVAL := 3.0
const INHALE := 1.65
const TRACK := 1.5
const LOCK := 0.35
const BURN := 3.0
const BEAM_MAX := 32.0
const SWEEP_DELAY := 0.45
const TRAVEL := 2.25
const GAP := 0.39
const SECTOR := TAU / 3
const SECOND := 1.5
const SECOND_OFFSET := deg_to_rad(35.0)
const WAVE_START := 62.0
const WAVE_SPEED := 325.0
enum Phase { RISE, INHALE, RELEASE, AIM, LOCKED, LANCE, EXHALE, ROOTS, ASH }

var phase := Phase.RISE
var age := 0.0
var clock := 0.0
var arrival_remaining := ARRIVAL
var rage := false
var double_wave := false
var sweep_rate := 0.0
var aim := Vector2.LEFT
var gap_angle := 0.0
var turn := 1
var wave_age := INF
var struck := [false, false]
var origin := Vector2.ZERO
var destination := Vector2.ZERO
var voice := AudioStreamPlayer.new()
var roar := AudioStreamPlayer.new()
var draft := AudioStreamPlayer.new()
@onready var audio := get_node("/root/GameAudio")
@onready var display := get_node("/root/DisplaySettings")


func boss_title() -> String:
	return "THE FURNACE"


func boss_color() -> Color:
	return Color("#ff754b") if rage else Color("#ffce62")


func _create_body() -> void:
	body = ART.new()
	body.show_behind_parent = true
	add_child(body)


func _ready() -> void:
	max_health = 3200
	rime_radius = 62
	slow_susceptibility = 0.35
	super._ready()
	add_to_group("bosses")
	add_child(voice)
	add_child(roar)
	add_child(draft)
	draft.stream = preload("res://audio/forest/gust.ogg")
	roar.stream = preload("res://audio/forest/thunder.ogg")
	roar.pitch_scale = 0.84
	voice.volume_linear = 0.58 * audio.gain(&"effects")
	_sound(preload("res://ashen/rockfall.ogg"), 0.68)


func _sound(sound: AudioStream, pitch: float) -> void:
	voice.stream = sound
	voice.pitch_scale = pitch
	if AudioServer.get_driver_name() != "Dummy":
		voice.play()


func _enter(next: Phase) -> void:
	phase = next
	age = 0.0
	match phase:
		Phase.INHALE:
			gap_angle = position.angle_to_point(target.position) + turn * 0.84
			double_wave = rage
			_sound(preload("res://ashen/heave.ogg"), 0.61)
		Phase.RELEASE:
			struck.fill(false)
			wave_age = 0.0
			_sound(preload("res://ashen/breach.ogg"), 0.67)
		Phase.AIM:
			aim = Vector2.from_angle(position.angle_to_point(target.position))
			sweep_rate = deg_to_rad(32.0 if rage else 10.0)
			_sound(preload("res://ashen/fracture.ogg"), 0.62)
			draft.volume_linear = 0
			if AudioServer.get_driver_name() != "Dummy":
				draft.play()
		Phase.LOCKED:
			_sound(preload("res://ashen/tread.ogg"), 1.15)
		Phase.LANCE:
			_sound(preload("res://ashen/breach.ogg"), 0.55)
			roar.volume_linear = audio.gain(&"effects") * 0.42
			if AudioServer.get_driver_name() != "Dummy":
				roar.play()
		Phase.ROOTS:
			turn *= -1
			origin = position
			destination = _next_site()
			# Keep the HUD and cleanup active without wasting shots underground.
			remove_from_group("enemies")
			add_to_group("hazards")
			if rime:
				rime.set_status(false, false)
			_sound(preload("res://ashen/dig.ogg"), 0.8)
		Phase.ASH:
			roar.stop()
			draft.stop()
			_sound(preload("res://ashen/rockfall.ogg"), 0.78)


func _next_site() -> Vector2:
	# A clear patch on the other side of the defenses, away from the lamp.
	var arena: Rect2 = get_parent().get_arena_rect()
	var center := arena.get_center()
	var angle := center.angle_to_point(position) + 2.55
	var best := center
	var score := -INF
	var towers := get_tree().get_nodes_in_group("turrets")
	for i in [0, 1, -1, 2, -2, 3, -3]:
		var candidate := center + Vector2.from_angle(angle + i * 0.32) * minf(170, arena.size.y * 0.32)
		var clearance := minf(100, candidate.distance_to(target.position) - 34)
		for tower in towers:
			clearance = minf(clearance, candidate.distance_to(tower.position))
		if clearance > score:
			score = clearance
			best = candidate
	return best


func wave_radius(index: int) -> float:
	return WAVE_START + (wave_age - index * SECOND) * WAVE_SPEED


func opening(index: int, travel := -1.0) -> float:
	# Compare gaps at the same radius. Each wave starts its own rotation clock.
	if travel < 0:
		travel = wave_age - index * SECOND
	return gap_angle + turn * (index * SECOND_OFFSET + clampf(travel, 0, 4) * 0.17)


func _waves(delta: float) -> void:
	if wave_age == INF:
		return
	var offset: Vector2 = target.position - position
	wave_age += delta
	if double_wave and wave_age >= SECOND and wave_age - delta < SECOND:
		_sound(preload("res://ashen/breach.ogg"), 0.84)
	for i in (2 if double_wave else 1):
		if struck[i] or wave_age < i * SECOND:
			continue
		var r := wave_radius(i)
		var d := offset.length()
		# Sweep the front across this frame. Each front can only hit once.
		if d < maxf(54, r - WAVE_SPEED * delta - 12) or d > r + 12:
			continue
		var angle := wrapf(offset.angle() - opening(i), -SECTOR * 0.5, SECTOR * 0.5)
		if absf(angle) > GAP:
			struck[i] = true
			_hit(10.0, "Second breath" if i == 1 else "Breath")
	if wave_radius(1 if double_wave else 0) > get_viewport_rect().size.length() + 80:
		wave_age = INF


func beam_radius() -> float:
	return lerpf(12.0, BEAM_MAX, smoothstep(0.0, BURN, age))


func _hit(amount: float, attack: String) -> void:
	var before: float = target.health
	target.take_damage(amount, "furnace", attack)
	if before > target.health:
		lamp_hit.emit(before - target.health)


func _process(delta: float) -> void:
	if is_queued_for_deletion() or not target.running or frozen:
		return
	clock += delta
	age += delta
	voice.volume_linear = 0.58 * audio.gain(&"effects")
	if phase != Phase.ASH:
		_consume_slow(delta)
		_waves(delta)
		if phase != Phase.ROOTS and phase != Phase.RISE and position.distance_to(target.position) < 50:
			_hit(18 * delta, "Body contact")
	match phase:
		Phase.RISE:
			arrival_remaining = maxf(0, ARRIVAL - age)
			if arrival_remaining == 0:
				_enter(Phase.INHALE)
		Phase.INHALE:
			if age >= INHALE:
				_enter(Phase.RELEASE)
		Phase.RELEASE:
			if age >= (SECOND + 1.7 if double_wave else 1.9):
				_enter(Phase.AIM)
		Phase.AIM:
			aim = Vector2.from_angle(position.angle_to_point(target.position))
			draft.pitch_scale = 0.57 + 0.35 * smoothstep(0, TRACK, age)
			draft.volume_linear = audio.gain(&"effects") * 0.52 * smoothstep(0, TRACK, age)
			if age >= TRACK:
				_enter(Phase.LOCKED)
		Phase.LOCKED:
			if age >= LOCK:
				_enter(Phase.LANCE)
		Phase.LANCE:
			var power := clampf(age / BURN, 0, 1)
			roar.volume_linear = audio.gain(&"effects") * (0.42 + 0.36 * power)
			draft.volume_linear = audio.gain(&"effects") * 0.52
			var moving := clampf(age, SWEEP_DELAY, BURN) - clampf(age - delta, SWEEP_DELAY, BURN)
			aim = aim.rotated(turn * sweep_rate * moving)
			var offset: Vector2 = target.position - position
			if offset.dot(aim) > 0 and absf(offset.cross(aim)) <= beam_radius():
				_hit(lerpf(12, 38, power) * delta, "Lance")
			if age >= BURN:
				_enter(Phase.EXHALE)
		Phase.EXHALE:
			roar.volume_linear = audio.gain(&"effects") * 0.78 * (1 - smoothstep(0, 0.8, age))
			draft.volume_linear = roar.volume_linear * 0.6
			if age >= 1.1:
				roar.stop()
				draft.stop()
				_enter(Phase.ROOTS)
		Phase.ROOTS:
			if age >= TRAVEL * 0.5:
				position = destination
			if age >= TRAVEL:
				remove_from_group("hazards")
				add_to_group("enemies")
				_refresh_status()
				_enter(Phase.INHALE)
		Phase.ASH:
			if age >= 1.8:
				queue_free()
	body.queue_redraw()
	queue_redraw()


func take_damage(amount: float, play_hit_sound := true) -> void:
	if phase in [Phase.RISE, Phase.ROOTS, Phase.ASH] or is_queued_for_deletion():
		return
	if amount >= health:
		health = 0
		wave_age = INF
		remove_from_group("enemies")
		remove_from_group("bosses")
		add_to_group("hazards")
		if rime:
			rime.set_status(false, false)
		_enter(Phase.ASH)
		defeated.emit()
		return
	super.take_damage(amount, play_hit_sound)
	if health <= max_health * 0.5 and not rage:
		rage = true
		_sound(preload("res://ashen/rockfall.ogg"), 1.2)


func set_hit_flash(active: bool) -> void:
	hit_flash = active


func _draw() -> void:
	if phase not in [Phase.RISE, Phase.ROOTS, Phase.ASH]:
		HEALTH.draw_overhead(self, 92)
