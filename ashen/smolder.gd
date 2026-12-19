extends "res://ashen/grove_enemy.gd"

signal defeated

const HEALTH := preload("res://ui/boss_health.gd")
const FIRE := preload("res://hazards/fire_path.gd")
const ART := preload("res://ashen/smolder_art.gd")
const WINDUP := 1.65
const ARRIVAL := 2.4
const BURNOUT := 1.3
enum State { HUNT, COIL, SWEEP, ASH }

var state := State.HUNT
var arrival_remaining := ARRIVAL
var rage := false
var rest := 2.0
var charge := 0.0
var route := PackedVector2Array()
var cursor := 0
var spin := 1
var ash := 0.0
var trail: FIRE
var voice := AudioStreamPlayer2D.new()
@onready var audio := get_node("/root/GameAudio")
@onready var display := get_node("/root/DisplaySettings")


func boss_title() -> String:
	return "THE SMOLDERING ONE"


func boss_color() -> Color:
	return Color("#ff7b50") if rage else Color("#ffbd66")


func _create_body() -> void:
	body = ART.new()
	add_child(body)


func _ready() -> void:
	max_health = 1500
	rime_radius = 58
	speed = 101
	contact_distance = 46
	contact_damage_per_second = 15
	slow_susceptibility = 0.38
	super._ready()
	heading = position.direction_to(target.position)
	body.rotation = 0
	add_to_group("bosses")
	z_index = 1
	trail = FIRE.new()
	get_parent().add_child(trail)
	voice.attenuation = 0
	add_child(voice)
	audio.settings_changed.connect(_mix)
	_mix()
	_sound(preload("res://audio/forest/thunder.ogg"), 0.72)


func _mix() -> void:
	voice.volume_linear = audio.gain(&"effects") * 0.6


func _sound(stream: AudioStream, pitch: float) -> void:
	voice.stream = stream
	voice.pitch_scale = pitch
	if AudioServer.get_driver_name() != "Dummy":
		voice.play()


func _process(delta: float) -> void:
	if is_queued_for_deletion() or not target.running:
		return
	if state == State.ASH:
		ash += delta
		if ash >= BURNOUT:
			queue_free()
			return
	elif arrival_remaining > 0:
		arrival_remaining = maxf(0.0, arrival_remaining - delta)
		_consume_slow(delta)
	elif not frozen:
		super._process(delta)
		if state != State.ASH and not trail.is_queued_for_deletion():
			trail.leave(position)
	body.rotation = 0.0
	body.advance(delta)
	queue_redraw()


func _move(delta: float, factor: float) -> void:
	var sweeping := state == State.SWEEP
	factor *= assist_movement_factor
	match state:
		State.HUNT:
			rest -= delta
			if rest <= 0:
				_plan()
				return
			var toward := position.direction_to(target.position)
			if toward.length_squared() > 0:
				heading = heading.rotated(clampf(heading.angle_to(toward), -delta * 2.5, delta * 2.5))
			if position.distance_to(target.position) > contact_distance:
				position += heading * speed * factor * delta
				var arena: Rect2 = get_parent().get_arena_rect().grow(-45)
				position = position.clamp(arena.position, arena.end)
		State.COIL:
			charge = minf(1.0, charge + delta / WINDUP)
			if charge >= 1:
				state = State.SWEEP
				_sound(preload("res://ashen/breach.ogg"), 0.76)
		State.SWEEP:
			var travel := (385.0 if rage else 315.0) * factor * delta
			while travel > 0 and cursor < route.size():
				var next := route[cursor]
				var distance := position.distance_to(next)
				if distance > 0.01:
					heading = position.direction_to(next)
				position = position.move_toward(next, travel)
				travel -= distance
				if travel >= 0:
					cursor += 1
			if cursor == route.size():
				rest = 2.5 if rage else 3.6
				state = State.HUNT
				charge = 0.0
				route.clear()
	if position.distance_to(target.position) <= contact_distance:
		var before: float = target.health
		target.take_damage(contact_damage_per_second * delta, "smolder", "Sweep" if sweeping else "Body contact")
		if before > target.health:
			lamp_hit.emit(before - target.health)


func _plan() -> void:
	# A fixed, open arc. The lamp can leave through the gap or bait the sweep away.
	var arena: Rect2 = get_parent().get_arena_rect()
	var radius := minf(162.0, minf(arena.size.x, arena.size.y) * 0.32)
	var bounds := arena.grow(-radius - 38)
	var center: Vector2 = target.position.clamp(bounds.position, bounds.end)
	var initial := center.direction_to(position)
	if initial.is_zero_approx():
		initial = -heading
	var arc := TAU * (0.77 if rage else 0.66)
	spin *= -1
	state = State.COIL
	charge = 0
	cursor = 0
	route.clear()
	for i in 41:
		route.append(center + initial.rotated(spin * arc * i / 40.0) * radius)
	_sound(preload("res://ashen/fracture.ogg"), 0.55 if rage else 0.7)


func take_damage(amount: float, play_hit_sound := true) -> void:
	if state == State.ASH or arrival_remaining > 0 or is_queued_for_deletion():
		return
	if amount >= health:
		# Keep the body briefly so its charcoal plates can fall away in sequence.
		health = 0
		state = State.ASH
		if rime:
			rime.set_status(false, false)
		remove_from_group("enemies")
		remove_from_group("bosses")
		add_to_group("hazards")
		trail.extinguished = true
		_sound(preload("res://ashen/rockfall.ogg"), 0.68)
		defeated.emit()
		return
	super.take_damage(amount, play_hit_sound)
	if not rage and health <= max_health * 0.5:
		rage = true
		trail.rage = true
		speed = 126
		_sound(preload("res://ashen/heave.ogg"), 0.6)


func set_hit_flash(active: bool) -> void:
	hit_flash = active
	body.modulate = Color(1.4, 1.17, 1.08) if active and not display.reduce_effects else Color.WHITE


func _draw() -> void:
	if state == State.ASH:
		return
	HEALTH.draw_overhead(self, 82)
	if state != State.COIL:
		return
	var start := Vector2.ZERO
	for i in route.size():
		var p := route[i] - position
		var heat := smoothstep(0.0, 0.35, charge - 0.6 * i / route.size())
		draw_line(start, p, Color(0.13, 0.035, 0.04, 0.72), 5, true)
		draw_line(start, p, Color(1.25, 0.32 + heat * 0.38, 0.09, 0.35 + heat * 0.58), 2.2, true)
		if i % 4 == 0:
			var ray := start.direction_to(p)
			draw_polyline([p - ray * 8 + ray.orthogonal() * 5, p, p - ray * 8 - ray.orthogonal() * 5],
					Color(1.3, 0.8, 0.22, 0.5 + 0.5 * heat), 2.5, true)
		start = p
