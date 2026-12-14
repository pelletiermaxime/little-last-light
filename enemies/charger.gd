extends "res://enemies/enemy.gd"

enum State { APPROACH, WARNING, CHARGING, RECOVERY }
const WING := Rect2(384, 0, 80, 64)
const CARAPACE := Rect2(496, 0, 136, 128)
const PLUME := Rect2(480, 168, 160, 80)

@export var approach_speed: float = 60.0
@export var trigger_distance: float = 190.0
@export var warning_duration: float = 0.9
@export var locked_warning_duration: float = 0.4
@export var warning_turn_speed: float = PI / 2.0
@export var charge_speed: float = 380.0
@export var charge_duration: float = 0.7
@export var recovery_duration: float = 1.0
@export var charge_damage: float = 12.0

var state: State = State.APPROACH
var state_remaining: float = 0.0


func _create_body() -> void:
	# Wing hinges, eyes and the warning lane all follow the same aim.
	pass


func _ready() -> void:
	super._ready()
	add_to_group("chargers")
	z_index = 2


func _process(delta: float) -> void:
	if not is_instance_valid(target) or delta <= 0.0 or is_queued_for_deletion():
		return
	if freeze_left > 0:
		delta = _thaw(delta)
		if delta <= 0:
			return
	var movement_time := _consume_slow(delta)
	if health <= 0:
		return
	if state == State.APPROACH:
		var distance := global_position.distance_to(target.global_position)
		heading = global_position.direction_to(target.global_position)
		if heading.is_zero_approx():
			heading = Vector2.DOWN
		if distance > trigger_distance:
			global_position += heading * minf(approach_speed * movement_time, distance - trigger_distance)
			queue_redraw()
			return
		# Track slowly first, then hold the final aim before charging.
		state = State.WARNING
		state_remaining = warning_duration
		get_node("/root/GameAudio").play(&"track", global_position)

	# Split long frames at state boundaries so warning time is never charge time.
	var remaining := delta
	while remaining > 0.0:
		var step := minf(remaining, state_remaining)
		if state == State.WARNING and state_remaining > locked_warning_duration:
			if state_remaining - step <= locked_warning_duration:
				get_node("/root/GameAudio").play(&"lock", global_position)
			# Only the tracking part of this step can turn, even on a long frame.
			var tracking_step := minf(step, state_remaining - locked_warning_duration)
			var desired := global_position.direction_to(target.global_position)
			if not desired.is_zero_approx():
				var max_turn := warning_turn_speed * tracking_step
				heading = heading.rotated(clampf(heading.angle_to(desired), -max_turn, max_turn)).normalized()
		if state == State.CHARGING:
			var movement := heading * charge_speed * assist_movement_factor * step
			var overlapping := global_position.distance_to(target.global_position) <= CONTACT_DISTANCE
			var fraction := 0.0 if overlapping else _first_contact_fraction(movement)
			global_position += movement * fraction
			if overlapping or fraction < 1.0 or global_position.distance_to(target.global_position) <= CONTACT_DISTANCE:
				# A charge hits once and stops. Recovery gives the player space.
				state = State.RECOVERY
				state_remaining = recovery_duration
				target.take_damage(charge_damage)
				queue_redraw()
				return
		remaining -= step
		state_remaining = maxf(0.0, state_remaining - step)
		if state_remaining <= 0.0:
			match state:
				State.WARNING:
					state = State.CHARGING
					state_remaining = charge_duration
				State.CHARGING:
					state = State.RECOVERY
					state_remaining = recovery_duration
				State.RECOVERY:
					state = State.APPROACH
					break
	queue_redraw()


func _draw() -> void:
	var forward := heading if not heading.is_zero_approx() else Vector2.DOWN
	var side := forward.orthogonal()
	var color := Color.WHITE
	var sweep := 0.06
	if state == State.WARNING:
		var progress := 1.0 - state_remaining / maxf(warning_duration, 0.001)
		var end := forward * charge_speed * assist_movement_factor * charge_duration
		var locked := state_remaining <= locked_warning_duration
		if get_node("/root/DisplaySettings").strong_danger_cues:
			draw_line(forward * 18, end, Color("#080d13"), 7.0, true)
			draw_dashed_line(forward * 18, end, Color.WHITE, 3.0, 12.0, true)
			draw_line(end - forward * 14 + side * 9, end, Color.WHITE, 3.0, true)
			draw_line(end - forward * 14 - side * 9, end, Color.WHITE, 3.0, true)
		draw_line(Vector2.ZERO, end, Color(1.0, 0.65, 0.3, 0.25 if locked else 0.12), CONTACT_DISTANCE * 2.0)
		if locked:
			draw_line(forward * 18.0, end, Color("#fff1cb"), 3.0, true)
		else:
			draw_dashed_line(forward * 18.0, end, Color("#ffd78c"), 2.0, 9.0)
		draw_arc(Vector2.ZERO, 19.0, -PI / 2.0, -PI / 2.0 + TAU * progress, 48, Color("#ffe6ac"), 3.0, true)
		sweep = lerpf(sweep, 0.50, smoothstep(0.0, 1.0, progress))
		color = color.lerp(Color(1.45, 1.6, 1.9), progress)
	elif state == State.CHARGING:
		sweep = -0.43
		draw_set_transform(-forward * 16.0, forward.angle())
		draw_texture_rect_region(PURSUER_ATLAS, Rect2(-17, -10, 34, 20), PLUME)
		draw_set_transform(Vector2.ZERO)
	elif state == State.RECOVERY:
		sweep = -0.32
		color = Color(0.62, 0.59, 0.67)
	_draw_status(self, 39.0)
	if hit_flash:
		color = Color(2.1, 2.0, 1.5)
	elif frozen or freeze_left > 0:
		color = Color(0.55, 1.15, 1.9)
	elif slow_remaining > 0.0:
		color = Color(0.66, 1.45, 1.2)
	var angle := forward.angle()
	for sign_y in [-1.0, 1.0]:
		draw_set_transform(forward * 2.0, angle + sign_y * sweep, Vector2(0.86, 0.86 * sign_y))
		draw_texture_rect_region(PURSUER_ATLAS, Rect2(-16, -14, 20, 16), WING, color)
	draw_set_transform(Vector2.ZERO, angle)
	draw_texture_rect_region(PURSUER_ATLAS, Rect2(-17, -16, 34, 32), CARAPACE, color)
	draw_set_transform(Vector2.ZERO)
	if health_bar_visible():
		draw_rect(Rect2(-12, -26, 24, 3), Color("#35414e"))
		draw_rect(Rect2(-12, -26, 24 * health / max_health, 3), Color("#ffcf7a"))
