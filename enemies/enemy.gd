extends Node2D

signal killed(enemy: Node2D)

var assist_movement_factor := 1.0

const CONTACT_DISTANCE: float = 20.0
const CONTACT_TOLERANCE: float = 0.1
const PURSUER_ATLAS: Texture2D = preload("res://enemies/pursuer_atlas.svg")
# Each 40-unit tile faces right. Keep the face centered on the original
# contact point, cropping the unused margins around the trailing wisps.
const BODY_REGIONS := [Rect2(4, 152, 128, 112), Rect2(164, 152, 128, 112), Rect2(324, 152, 128, 112)]
# Sample inside the white swatch to avoid texture filtering at its edges.
const BAR_REGION := Rect2(86, 6, 4, 4)
const Rime := preload("res://art/rime.gd")

@export var contact_distance: float = CONTACT_DISTANCE
@export var speed: float = 85.0
# 75 degrees per second: a half-turn takes 2.4 seconds.
@export var turn_speed: float = 5.0 * PI / 12.0
@export var contact_damage_per_second: float = 15.0
@export var max_health: float = 1.0
@export_range(0.0, 1.0) var slow_susceptibility: float = 1.0

var eclipse_grace := 0.0
var black_hole: Node2D
var captured := false:
	set(value):
		if captured != value:
			captured = value
			modulate = Color(0.59, 0.49, 0.79, 0.62) if captured else Color.WHITE
var release_grace := 0.0
var slow_remaining: float = 0.0
var slow_factor: float = 1.0
var brittle := false
var freeze_left := 0.0
var frostbite_left := 0.0
var frostbite_credit := {}

var health: float
var contact_source := "pursuer"
var contact_attack := "Body contact"

var target: Node2D
var heading: Vector2 = Vector2.ZERO:
	set(value):
		heading = value
		if is_instance_valid(body):
			body.rotation = value.angle() if not value.is_zero_approx() else -PI / 2.0
var body: Node2D
var rime_radius := 15.0
var rime: Rime
var hit_flash := false
var frozen := false:
	set(value):
		if frozen != value:
			frozen = value
			_refresh_status()


func _ready() -> void:
	health = max_health
	add_to_group("enemies")
	get_node("/root/DisplaySettings").changed.connect(queue_redraw)
	_create_body()
	_refresh_status()
	queue_redraw()
	

func _process(delta: float) -> void:
	if delta <= 0.0 or is_queued_for_deletion():
		return
	if freeze_left > 0:
		delta = _thaw(delta)
		if delta <= 0:
			return
	# Split expiry frames so contact damage uses actual time at each speed.
	var slowed_step := minf(delta, slow_remaining)
	if slowed_step > 0.0:
		_move(slowed_step, slow_factor)
	_consume_slow(delta)
	if delta > slowed_step:
		_move(delta - slowed_step, 1.0)
	_update_release(delta)


func _update_release(delta: float) -> void:
	if release_grace > 0:
		release_grace = maxf(0.0, release_grace - delta)
		if release_grace <= 0.000001:
			captured = false


func apply_slow(factor: float, duration: float) -> void:
	if health <= 0.0 or is_queued_for_deletion() or duration <= 0.0:
		return
	var effective := lerpf(1.0, clampf(factor, 0.0, 1.0), slow_susceptibility)
	if effective >= 1.0:
		return
	var was_slowed := slow_remaining > 0.0
	slow_factor = minf(slow_factor, effective)
	slow_remaining = maxf(slow_remaining, duration)
	if not was_slowed and not frozen:
		_refresh_status()


func apply_pulse(source: Node2D, fifth: bool) -> void:
	apply_slow(source.slow_factor, source.slow_duration)
	if slow_remaining <= 0:
		return
	match source.effect:
		"freeze":
			if fifth and not is_in_group("bosses"):
				freeze_left = 1.0
				_refresh_status()
		"brittle":
			brittle = true
		"frostbite":
			# Overlap refreshes one effect without adding damage or postponing its tick.
			if frostbite_left <= 0:
				frostbite_left = 0.5
			frostbite_credit = source.performance


func _thaw(delta: float) -> float:
	# Stillness suspends processing independently. Pulse also stops a charge mid-flight.
	var step := minf(freeze_left, delta)
	freeze_left -= step
	_consume_slow(step)
	if freeze_left <= 0:
		_refresh_status()
	return delta - step


func _consume_slow(delta: float) -> float:
	eclipse_grace = maxf(0.0, eclipse_grace - delta)
	# Return movement time for subclasses; attack clocks continue at normal speed.
	var slowed_step := minf(delta, slow_remaining)
	var movement_time := slowed_step * slow_factor + delta - slowed_step
	if frostbite_left > 0:
		frostbite_left -= slowed_step
		while frostbite_left <= 0.000001 and health > 0:
			frostbite_left += 0.5
			var before := health
			take_damage(0.5)
			if not frostbite_credit.is_empty():
				frostbite_credit.damage += before - health
	slow_remaining = maxf(0.0, slow_remaining - delta)
	if slow_remaining <= 0.0 and slow_factor != 1.0:
		slow_factor = 1.0
		brittle = false
		frostbite_left = 0.0
		frostbite_credit = {}
		_refresh_status()
	return movement_time * assist_movement_factor


func update_capture() -> void:
	captured = position.distance_squared_to(black_hole.vortex.position) <= black_hole.DISK_RADIUS ** 2


func _move(delta: float, movement_factor: float) -> void:
	if not is_instance_valid(target) or is_queued_for_deletion():
		return

	var distance: float = global_position.distance_to(target.global_position)

	# Contact damage scales with time, so frame rate does not change its strength.
	# Movement can stop a fraction of a pixel outside the intended distance.
	if distance <= contact_distance + CONTACT_TOLERANCE:
		if black_hole:
			update_capture()
		if not captured:
			target.take_damage(contact_damage_per_second * delta, contact_source, contact_attack)
		return
	if speed <= 0.0:
		return

	var desired := global_position.direction_to(target.global_position)
	# Initialize on the first movement, after Main has set the spawn position.
	if heading.is_zero_approx():
		heading = desired
	var max_turn := maxf(0.0, turn_speed) * delta
	heading = heading.rotated(clampf(heading.angle_to(desired), -max_turn, max_turn)).normalized()
	var movement := heading * speed * movement_factor * assist_movement_factor * delta
	# Only the front of a swarm can reach the contact circle this step.
	# Keep the swept test for close approaches and long frames.
	var fraction := 1.0
	if distance <= contact_distance + movement.length() + CONTACT_TOLERANCE:
		fraction = _first_contact_fraction(movement)
	global_position += movement * fraction
	if black_hole:
		update_capture()
	# Only the part of the frame spent touching the lantern deals damage.
	# A curved approach may miss it entirely, even when it is very close.
	if fraction < 1.0 and not captured:
		target.take_damage(contact_damage_per_second * delta * (1.0 - fraction), contact_source, contact_attack)


func _create_body() -> void:
	# Rotate the cached body while the health bar stays upright.
	body = Node2D.new()
	body.rotation = heading.angle() if not heading.is_zero_approx() else -PI / 2.0
	body.draw.connect(_draw_body)
	add_child(body)


func _refresh_status() -> void:
	# Stillness can catch a new arrival before its body exists.
	if not is_node_ready():
		return
	var locked := frozen or freeze_left > 0.0
	var active := locked or slow_remaining > 0.0
	if active and not rime:
		rime = Rime.new()
		add_child(rime)
		rime.setup(body if body else self, rime_radius)
	if rime:
		rime.set_status(active, locked)


func health_bar_visible() -> bool:
	return health > 0.0 and health < max_health


func _mantle() -> int:
	# Spawn toughness reaches 6 at the mist and 11 at the Drencher.
	return 2 if max_health >= 11.0 else (1 if max_health >= 6.0 else 0)


func _draw_body() -> void:
	body.draw_texture_rect_region(PURSUER_ATLAS, Rect2(-19, -14, 32, 28), BODY_REGIONS[_mantle()])


func _first_contact_fraction(movement: Vector2) -> float:
	# Intersect this frame's movement segment with the contact circle. Checking
	# only the endpoint could skip right through the lantern on a long frame.
	var entry := Geometry2D.segment_intersects_circle(
		global_position, global_position + movement,
		target.global_position, contact_distance
	)
	return entry if entry >= 0.0 else 1.0


func take_damage(amount: float, play_hit_sound := true) -> void:
	if health <= 0.0 or amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	var effects := get_node_or_null("../CombatEffects")
	if effects:
		effects.on_damage(self, play_hit_sound)
	if health <= 0.0:
		killed.emit(self)
		queue_free()
		return
	queue_redraw()


func set_hit_flash(active: bool) -> void:
	hit_flash = active
	if body:
		# Leave frost, health bars and attack warnings alone.
		body.self_modulate = Color(2.1, 2.0, 1.5) if active else Color.WHITE
		if not is_in_group("bosses"):
			body.scale = Vector2(0.82, 1.09) if active and not frozen else Vector2.ONE
	else:
		queue_redraw()


func _draw() -> void:
	# Health bars remain upright, and only change when taking damage.
	# Using the body's atlas also lets the renderer batch adjacent enemies.
	if health_bar_visible():
		draw_texture_rect_region(PURSUER_ATLAS, Rect2(-12, -18, 24, 3), BAR_REGION, Color("#35414e"))
		draw_texture_rect_region(PURSUER_ATLAS, Rect2(-12, -18, 24 * health / max_health, 3), BAR_REGION, Color("#efb17b"))
