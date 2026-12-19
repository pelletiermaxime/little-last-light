extends "res://turrets/turret.gd"

const DISK := preload("res://art/eclipse.gd")
const GIANT := preload("res://ashen/giant.gd")
const INTERVAL := preload("res://bosses/snuffer.gd").RING_INTERVAL
const RADIUS := 105.0
const FLIGHT := 0.42
const DURATION := 3.0 * INTERVAL
const RELOAD := 3.25
const RECOVERY := 1.25

# At high fire rates the next cast can launch while Singularity is still
# holding the previous group. Each black hole keeps its own position and clock.
class Vortex extends Node2D:
	var age := -FLIGHT
	var radius: float
	var field: DISK
	var captured := {}

var radius := RADIUS
var strength := 1.0
var duration := DURATION
var vortices: Array[Vortex] = []
var age: float:
	get: return INF if vortices.is_empty() else vortices.back().age
@onready var audio := get_node("/root/GameAudio")


func _init() -> void:
	turret_type = "eclipse"
	attack_range = 265.0
	fire_interval = RELOAD
	damage = 0.0
	range_color = Color(DISK.VIOLET, 0.15)
	process_priority = 1


func reset_attack() -> void:
	for vortex in vortices:
		vortex.remove_from_group("vortices")
		vortex.hide()
		vortex.queue_free()
	vortices.clear()
	super.reset_attack()


func _cast(point: Vector2) -> void:
	shot_endpoint = point
	cooldown = fire_interval
	var vortex := Vortex.new()
	vortex.radius = radius
	vortex.position = to_local(point)
	vortex.add_to_group("vortices")
	add_child(vortex)
	vortices.append(vortex)
	if DisplayServer.get_name() != "headless":
		vortex.field = DISK.new()
		vortex.field.z_index = -1
		vortex.add_child(vortex.field)
	audio.play(&"eclipse_cast", global_position)


func _acquire() -> void:
	var nearest := attack_range * attack_range
	var pack_distance := radius * 1.45
	var reach_sq := (attack_range + pack_distance) ** 2
	var anchor := Vector2.INF
	var available: Array[Node2D] = []
	var active := get_tree().get_nodes_in_group("vortices")
	for shadow in get_tree().get_nodes_in_group("enemies"):
		if shadow.is_queued_for_deletion() or shadow.is_in_group("bosses") or shadow.eclipse_grace > 0:
			continue
		var point: Vector2 = shadow.global_position
		var distance := global_position.distance_squared_to(point)
		if distance > reach_sq:
			continue
		if _reserved(point, active):
			continue
		available.append(shadow)
		if distance < nearest:
			nearest = distance
			anchor = point
	if not anchor.is_finite():
		cooldown = IDLE_SEARCH_INTERVAL
		return
	# Aim into the pack, leading it through the opening animation.
	var sum := Vector2.ZERO
	var count := 0
	for shadow in available:
		if anchor.distance_squared_to(shadow.global_position) < pack_distance * pack_distance:
			sum += shadow.global_position + shadow.heading * shadow.speed * shadow.slow_factor * FLIGHT
			count += 1
	_cast(global_position + (sum / count - global_position).limit_length(attack_range))


func _reserved(point: Vector2, active: Array[Node]) -> bool:
	for other in active:
		if point.distance_squared_to(other.global_position) <= other.radius * other.radius:
			return true
	return false


func _attack(delta: float) -> void:
	# Only the part of this frame after the third contraction counts toward
	# reload. Singularity extends the field independently of the tower.
	_advance_cooldown(clampf(age + delta - DURATION, 0.0, delta))
	for i in range(vortices.size() - 1, -1, -1):
		var vortex := vortices[i]
		var previous := vortex.age
		vortex.age += delta
		if previous < 0 and vortex.age >= 0:
			audio.play(&"eclipse_pull", vortex.global_position)
		if vortex.age > 0 and previous < duration:
			_pull(vortex, minf(vortex.age, duration) - maxf(previous, 0.0))
		if previous < duration and vortex.age >= duration:
			vortex.remove_from_group("vortices")
		if vortex.field:
			vortex.field.pose(radius, vortex.age, duration, vortex.age / INTERVAL, not visual.motion)
		if vortex.age >= duration + DISK.FADE:
			vortex.queue_free()
			vortices.remove_at(i)
		queue_redraw()
	if cooldown <= 0:
		_acquire()


func _pull(vortex: Vortex, delta: float) -> void:
	var phase := minf(vortex.age / INTERVAL, 3.0)
	var surge := pow(sin(PI * phase), 2.0)
	var rim := 39.0 - 6.0 * minf(2, floorf(phase))
	for shadow in get_tree().get_nodes_in_group("enemies"):
		if shadow.is_queued_for_deletion() or shadow.is_in_group("bosses"):
			continue
		var offset: Vector2 = shadow.global_position - vortex.global_position
		var distance := offset.length()
		if distance > radius or distance < 0.01:
			continue
		var motion := delta
		if shadow is GIANT:
			if shadow.windup > 0:
				continue
			motion *= GIANT.VORTEX_RESPONSE
		# One owner per shadow, one stat per catch, then a clear escape window.
		var id := shadow.get_instance_id()
		if not vortex.captured.has(id):
			if shadow.eclipse_grace > 0:
				continue
			vortex.captured[id] = true
			shadow.eclipse_grace = maxf(0.0, duration - vortex.age + RECOVERY)
			record_hit(0.0)
		var orbit := move_toward(distance, rim, (64.0 + 134.0 * surge) * strength * motion)
		var turn := (1.15 + 1.9 * surge) * minf(1.0, 48.0 / distance)
		shadow.global_position = vortex.global_position + offset.rotated(turn * motion) * (orbit / distance)


func opening() -> float:
	if not is_finite(age):
		return 0.0
	return smoothstep(-FLIGHT, -0.13, age) * (1.0 - smoothstep(DURATION, DURATION + DISK.FADE, age))


func pulse() -> float:
	return pow(maxf(0, sin(PI * age / INTERVAL)), 2.0) if age >= 0 and age < DURATION else 0.0


func _draw() -> void:
	_draw_boost()
	if not is_finite(age) or not visual.motion:
		return
	var open := opening()
	var origin := DISK.eye_offset(visual.clock, open) * DISK.TOWER_SCALE
	var travel := smoothstep(-0.32, 0, age)
	var tip := origin.lerp(to_local(shot_endpoint), travel)
	var brightness := open * (0.18 + 0.24 * pulse() + 0.58 * (1.0 - travel))
	draw_line(origin, tip, Color(DISK.VIOLET, brightness * 0.32), 5, true)
	draw_line(origin, tip, Color(DISK.PEARL, brightness), 1.0, true)
	if age < DURATION:
		var spark := tip if age < 0 else origin.lerp(tip, fmod(age / INTERVAL, 1.0))
		draw_texture_rect(DISK.SNUFFER.GLOW, Rect2(spark - Vector2(17, 17), Vector2(34, 34)), false, DISK.VIOLET)
		draw_circle(spark, 2.2, Color(DISK.PEARL, open))
