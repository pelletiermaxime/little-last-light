extends "res://turrets/turret.gd"

const KEEPER := preload("res://bosses/rainkeeper.gd")
const CLOUD := preload("res://art/stormcloud.gd")
const INTERVAL := KEEPER.POOL_WARNING + KEEPER.RAIN_STRIKE_INTERVAL
const CHARGES := KEEPER.RAIN_STRIKES
const BASE_RADIUS := 72.0
# Downpour widens the rain without reserving more space between clouds.
const CLOUD_SPACING := BASE_RADIUS * 1.55
const BASE_LIFE := 2.5
const DAMAGE_PER_BOLT := 0.4
const BOLT_INTERVAL := 0.5
const FIRST_BOLT := 0.16

# The tower owns the clock. A reset (including the final boss dying during a
# chain) invalidates all its storms immediately. No per-hit timers or enemy refs.
class Storm extends Node2D:
	var age := -CLOUD.FLIGHT
	var power: float
	var thunder: bool
	var next_bolt := FIRST_BOLT
	var last_bolt := -INF
	var path := PackedVector2Array()
	var jump_sound := 0
	var art: CLOUD

var jumps := 2
var radius := BASE_RADIUS
var duration := BASE_LIFE
var strikes_left := CHARGES
var strike_interval := INTERVAL
var next_strike := 0.0
var storms: Array[Storm] = []
@onready var audio := get_node("/root/GameAudio")


func _init() -> void:
	turret_type = "stormglass"
	range_color = Color("#92aeff", 0.15)
	attack_range = 265.0
	fire_interval = 4.8
	damage = DAMAGE_PER_BOLT


func reset_attack() -> void:
	strikes_left = CHARGES
	next_strike = 0.0
	for storm in storms:
		_retire(storm)
	storms.clear()
	super.reset_attack()


func _retire(storm: Storm) -> void:
	storm.remove_from_group("stormclouds")
	storm.hide()
	storm.queue_free()


func _attack(delta: float) -> void:
	var multiplier := _advance_cooldown(delta)
	shot_time = maxf(0, shot_time - delta)
	for i in range(storms.size() - 1, -1, -1):
		var storm := storms[i]
		_advance(storm, delta)
		if not get_parent().lantern.running:
			return
		if storm.age >= duration:
			_retire(storm)
			storms.remove_at(i)
	if cooldown > 0:
		return
	if strikes_left == 0:
		strikes_left = CHARGES
	if next_strike > 0:
		next_strike -= _cooldown_step(delta) * multiplier
	while strikes_left > 0 and next_strike <= 0.00001:
		var point := _landing()
		if not point.is_finite():
			next_strike = 0.0
			cooldown = IDLE_SEARCH_INTERVAL
			return
		_launch(point, damage * multiplier)
		strikes_left -= 1
		next_strike += strike_interval
	if strikes_left == 0:
		next_strike = 0.0
		cooldown = fire_interval


func _landing() -> Vector2:
	var point := Vector2.INF
	var best := attack_range * attack_range
	var active := get_tree().get_nodes_in_group("stormclouds")
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var distance := global_position.distance_squared_to(enemy.global_position)
		if distance > best or enemy.is_queued_for_deletion() or enemy.health <= 0:
			continue
		# Lead moving shadows, but keep the first bolt within reach if they stop.
		var lead := minf(radius * 0.8, enemy.speed * enemy.slow_factor * 1.15)
		var center: Vector2 = enemy.global_position.move_toward(get_parent().lantern.global_position, lead)
		if _covered(center, active):
			continue
		best = distance
		point = center
	return point


func _covered(center: Vector2, active: Array[Node]) -> bool:
	# Reserve the impact area during flight too. Hold charges if all nearby
	# packs already have a storm, rather than stacking them on a single boss.
	for storm in active:
		if storm.global_position.distance_squared_to(center) < CLOUD_SPACING * CLOUD_SPACING:
			return true
	return false


func _launch(point: Vector2, power: float) -> void:
	shot_time = SHOT_DURATION
	var storm := Storm.new()
	storm.position = to_local(point)
	storm.power = power
	storm.thunder = strikes_left == CHARGES
	storm.add_to_group("stormclouds")
	add_child(storm)
	storms.append(storm)
	if DisplayServer.get_name() != "headless":
		storm.art = CLOUD.new()
		storm.add_child(storm.art)
		_pose(storm)
	audio.play(&"storm_cast", global_position)


func _advance(storm: Storm, delta: float) -> void:
	var flying := storm.age < 0
	storm.age += delta
	if flying and storm.age >= 0 and storm.thunder:
		audio.play(&"stormglass", storm.global_position)
	while storm.next_bolt <= storm.age and storm.next_bolt < duration:
		storm.next_bolt += BOLT_INTERVAL
		_strike(storm)
		if not get_parent().lantern.running:
			return
	# Echo only the first two real jumps. Many overlapping clouds share the
	# same mixer cooldown, so a full swarm never produces a sound per enemy.
	if storm.jump_sound > 0 and storm.age - storm.last_bolt >= storm.jump_sound * CLOUD.HOP:
		audio.play(&"storm_jump", storm.to_global(storm.path[storm.jump_sound]))
		storm.jump_sound += 1
		if storm.jump_sound >= mini(3, storm.path.size()):
			storm.jump_sound = 0
	if storm.art:
		_pose(storm)


func _pose(storm: Storm) -> void:
	storm.art.pose(-storm.position, storm.age, radius, duration, storm.path, storm.age - storm.last_bolt)


func _strike(storm: Storm) -> void:
	var targets: Array[Node2D] = []
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy.is_queued_for_deletion() and enemy.health > 0 and storm.global_position.distance_squared_to(enemy.global_position) <= radius * radius:
			targets.append(enemy)
	storm.path.clear()
	storm.jump_sound = 0
	var point := storm.global_position
	for i in mini(1 + jumps, targets.size()):
		var nearest := targets[0]
		for enemy in targets:
			if point.distance_squared_to(enemy.global_position) < point.distance_squared_to(nearest.global_position):
				nearest = enemy
		targets.erase(nearest)
		point = nearest.global_position
		storm.path.append(storm.to_local(point))
		_hit(nearest, storm.power)
		if not get_parent().lantern.running:
			return
	if not storm.path.is_empty():
		storm.last_bolt = storm.age
		if audio.play(&"storm_arc", storm.to_global(storm.path[0])) and storm.path.size() > 1:
			storm.jump_sound = 1


func _draw() -> void:
	_draw_boost()
