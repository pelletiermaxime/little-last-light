extends "res://enemies/enemy.gd"

signal defeated

const TRAIL_SCRIPT = preload("res://hazards/water_trail.gd")
const HEALTH = preload("res://ui/boss_health.gd")
const TRAIL_SPACING: float = 24.0
const ARRIVAL_TIME: float = 3.0

var arrival_remaining: float = ARRIVAL_TIME
var trail: Node2D
var last_puddle: Vector2
var water := preload("res://art/drencher.gd").new()


func _create_body() -> void:
	body = water
	body.rotation = global_position.direction_to(target.global_position).angle() if is_instance_valid(target) else PI / 2
	add_child(body)


func _ready() -> void:
	contact_source = "drencher"
	rime_radius = 45.0
	max_health = 700.0
	speed = 78.0
	turn_speed = PI / 6.0
	contact_distance = 44.0
	contact_damage_per_second = 20.0
	slow_susceptibility = 0.5
	super._ready()
	add_to_group("bosses")
	z_index = 1
	trail = TRAIL_SCRIPT.new()
	trail.target = target
	add_child(trail)
	last_puddle = global_position


func _process(delta: float) -> void:
	if delta <= 0.0 or health <= 0.0 or is_queued_for_deletion():
		return
	var previous := body.rotation
	var elapsed := delta
	if arrival_remaining > 0.0:
		var warning_step := minf(delta, arrival_remaining)
		_consume_slow(warning_step)
		arrival_remaining -= warning_step
		delta -= warning_step
		queue_redraw()
		if delta <= 0.0:
			water.advance(elapsed, 0.0)
			return
	super._process(delta)
	water.advance(elapsed, angle_difference(previous, body.rotation))
	queue_redraw()
	if is_queued_for_deletion() or not is_instance_valid(trail) or trail.is_queued_for_deletion():
		return
	# Space puddles by distance so a stationary boss cannot stack a lethal pool.
	var distance := last_puddle.distance_to(global_position)
	if distance >= TRAIL_SPACING:
		var direction := last_puddle.direction_to(global_position)
		for index in range(mini(64, int(distance / TRAIL_SPACING))):
			last_puddle += direction * TRAIL_SPACING
			trail.leave_puddle(last_puddle)


func take_damage(amount: float, play_hit_sound := true) -> void:
	var was_alive := health > 0.0
	super.take_damage(amount, play_hit_sound)
	if was_alive and health <= 0.0:
		defeated.emit()
	if health <= 0.0 and is_instance_valid(trail):
		trail.process_mode = Node.PROCESS_MODE_DISABLED
		trail.queue_free()


func set_hit_flash(active: bool) -> void:
	hit_flash = active
	if active:
		water.hit()


func _draw() -> void:
	if arrival_remaining > 0:
		draw_arc(Vector2.ZERO, 46, 0, TAU, 48, Color("#9be8ff"), 3, true)
	HEALTH.draw_overhead(self, 53.0)
