extends Node2D

# Kept by the run even after a temporary Sentinel disappears.
var performance: Dictionary = {}


func track_run(entries: Array, arena: Vector2) -> void:
	performance = {"kind": turret_type, "point": position / arena, "hits": 0, "damage": 0.0}
	if can_receive_boost():
		performance.boost_seconds = 0.0
	entries.append(performance)


func record_hit(amount: float) -> void:
	if not performance.is_empty():
		performance.hits += 1
		performance.damage += amount

# Idle turrets throttle target searches, even with a large swarm.
const IDLE_SEARCH_INTERVAL: float = 0.1
const BOOST_RADIUS: float = 110.0
const SHOT_DURATION := 0.12
const SHOT_SOUNDS := {"damage": &"shot", "sniper": &"watchlight", "sentinel": &"bolt"}
# Multipliers on each turret's translucent range color.
const COMBAT_RANGE_ALPHA := 0.7
const BOOSTED_RANGE_ALPHA := 1.4
const RANGE_FADE_RATE := (BOOSTED_RANGE_ALPHA - COMBAT_RANGE_ALPHA) / 0.125
const ART = preload("res://turrets/turret_art.gd")

var visual: ART
var effects: Node2D
var pickups: Node2D
var afterglow := 0.0
var ghost_boost := false
var trim_tier := 0:
	set(value):
		trim_tier = value
		if is_instance_valid(visual):
			visual.refresh()

@export var attack_range: float = 220.0:
	set(value):
		attack_range = value
		if is_instance_valid(range_indicator):
			range_indicator.queue_redraw()
@export var fire_interval: float = 1.5
@export var damage: float = 1.0
var purchase_cost: float = 0.0
var precision_bonus := 0.0
const CLOSE_RANGE := 110.0
const FAR_RANGE := 240.0
var turret_type: String = "damage"

var cooldown: float = 0.0
var shot_time: float = 0.0
var shot_endpoint: Vector2 = Vector2.ZERO
var boosted: bool = false:
	set(value):
		if value == boosted:
			return
		boosted = value
		if boosted:
			add_to_group("boosted_turrets")
		else:
			remove_from_group("boosted_turrets")
var range_indicator: Node2D
var range_color := Color(0.4, 0.8, 1.0, 0.15)
var range_segments := 64
var range_preview := false:
	set(value):
		range_preview = value
		if is_instance_valid(range_indicator):
			range_indicator.visible = range_visible()
			range_indicator.queue_redraw()


func _ready() -> void:
	if not effects:
		effects = get_node_or_null("../CombatEffects")
	# Animating a tether or attack must not rebuild the static range geometry.
	range_indicator = Node2D.new()
	range_indicator.name = "RangeIndicator"
	range_indicator.z_index = -3
	range_indicator.show_behind_parent = true
	range_indicator.draw.connect(_draw_range)
	add_child(range_indicator)
	visual = ART.new()
	visual.name = "Art"
	add_child(visual)
	get_node("/root/DisplaySettings").changed.connect(_refresh_visual_options)
	_refresh_visual_options()


func range_visible() -> bool:
	return range_preview or get_node("/root/DisplaySettings").show_turret_ranges


func _refresh_visual_options() -> void:
	range_indicator.visible = range_visible()
	visual.refresh()
	queue_redraw()


func _draw_range() -> void:
	var color := Color(range_color, 0.75) if range_preview else range_color
	range_indicator.draw_arc(Vector2.ZERO, attack_range, 0.0, TAU, range_segments, color, 2.0 if range_preview else 1.0, true)


func reset_attack() -> void:
	boosted = false
	afterglow = 0.0
	ghost_boost = false
	cooldown = 0.0
	shot_time = 0.0
	if is_instance_valid(visual):
		range_indicator.modulate.a = 1.0
		visual.reset()
	queue_redraw()


func can_receive_boost() -> bool:
	return turret_type in ["damage", "sniper", "ember", "tidecaller", "stormglass", "eclipse", "cindercoil"]


func in_boost_range() -> bool:
	var lantern := get_parent().get_node_or_null("Lantern")
	return can_receive_boost() and lantern != null and lantern.running and lantern.health > 0.0 and global_position.distance_squared_to(lantern.global_position) <= BOOST_RADIUS * BOOST_RADIUS


func _cooldown_step(delta: float) -> float:
	if pickups and pickups.bonuses.has(pickups.Kind.OVERCHARGE):
		return delta + minf(delta, pickups.bonuses[pickups.Kind.OVERCHARGE])
	return delta


func _tick_cooldown(step: float) -> void:
	# Carry the fraction of a frame past reload into the next shot. A ready
	# tower never banks extra shots while waiting for a target or a projectile.
	cooldown = cooldown - step if cooldown > 0.0 else 0.0
	if is_zero_approx(cooldown) or cooldown <= -fire_interval:
		cooldown = 0.0


func _advance_cooldown(delta: float) -> float:
	var was_boosted := boosted
	var direct := in_boost_range()
	ghost_boost = not direct and pickups and pickups.bonuses.has(pickups.Kind.TWIN) and can_receive_boost() and global_position.distance_squared_to(pickups.twin) <= BOOST_RADIUS * BOOST_RADIUS
	if direct and pickups and pickups.bonuses.has(pickups.Kind.AFTERGLOW):
		afterglow = minf(3.0, pickups.bonuses[pickups.Kind.AFTERGLOW])
	else:
		afterglow = maxf(0, afterglow - delta)
	boosted = direct or ghost_boost or afterglow > 0
	var multiplier: float = get_parent().proximity_multiplier() if boosted else 1.0
	# Scale remaining firing work, so entering/leaving range applies immediately
	# without resetting the shot clock or changing the purchased upgrade stats.
	_tick_cooldown(_cooldown_step(delta) * multiplier)
	if boosted or was_boosted:
		queue_redraw()
	return multiplier


func _process(delta: float) -> void:
	_attack(delta)
	# Measure the active boost even while idle or while Eclipse's reload is suspended.
	if boosted and not performance.is_empty():
		performance.boost_seconds += delta
	var alpha := BOOSTED_RANGE_ALPHA if boosted else COMBAT_RANGE_ALPHA
	if not range_preview and not is_equal_approx(range_indicator.modulate.a, alpha):
		range_indicator.modulate.a = move_toward(range_indicator.modulate.a, alpha, delta * RANGE_FADE_RATE) if visual.motion else alpha
	visual.advance(delta)


func _hit(enemy: Node2D, amount: float) -> void:
	var before: float = enemy.health
	var play_hit_sound := turret_type != "stormglass" and turret_type != "tidecaller"
	enemy.take_damage(amount * (1.35 if enemy.brittle else 1.0), play_hit_sound)
	record_hit(before - enemy.health)


func _attack(delta: float) -> void:
	var multiplier := _advance_cooldown(delta)
	var was_firing := shot_time > 0.0
	shot_time = maxf(0.0, shot_time - delta)
	if was_firing and shot_time <= 0.0:
		queue_redraw()

	if cooldown <= 0.0:
		var enemy: Node2D = _find_target()

		if enemy != null:
			shot_endpoint = enemy.global_position
			shot_time = SHOT_DURATION
			cooldown += fire_interval
			get_node("/root/GameAudio").play(SHOT_SOUNDS[turret_type], global_position)
			var before: float = enemy.health
			if precision_bonus > 0:
				var distance := global_position.distance_to(shot_endpoint)
				if (turret_type == "damage" and distance <= CLOSE_RANGE) or (turret_type == "sniper" and distance >= FAR_RANGE):
					multiplier *= 1.0 + precision_bonus
			_hit(enemy, damage * multiplier)
			if effects and enemy.health < before and shot_time > 0.0 and not is_queued_for_deletion():
				effects.shot(turret_type, global_position, shot_endpoint)
			queue_redraw()
		else:
			cooldown = IDLE_SEARCH_INTERVAL


func _find_target() -> Node2D:
	var nearest: Node2D = null
	var nearest_distance_squared: float = attack_range * attack_range

	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Node2D

		if enemy == null or enemy.is_queued_for_deletion():
			continue

		var distance_squared: float = global_position.distance_squared_to(
			enemy.global_position
		)

		if distance_squared < nearest_distance_squared:
			nearest = enemy
			nearest_distance_squared = distance_squared

	return nearest


func _draw_boost() -> void:
	if not boosted or visual.reduced:
		return
	var lantern := get_parent().get_node_or_null("Lantern")
	if lantern == null:
		return
	if afterglow > 0 and not ghost_boost and not in_boost_range():
		draw_arc(Vector2.ZERO, 22, -PI/2, TAU * afterglow / 3.0 - PI/2, 32, Color("#56e8d0"), 2, true)
		return
	var source := to_local(pickups.twin if ghost_boost else lantern.global_position)
	var glow := Color("#ff72ca4d") if ghost_boost else Color("#ff9d244d")
	var beam := Color("#ff9ed7") if ghost_boost else Color("#ffda72")
	draw_line(Vector2.ZERO, source, glow, 6.0, true)
	draw_line(Vector2.ZERO, source, beam, 2.0, true)
	if visual.motion:
		var spark := source.lerp(Vector2.ZERO, visual.boost_phase)
		draw_circle(spark, 5.0, Color("#ff72ca66") if ghost_boost else Color("#ffad3866"))
		draw_circle(spark, 2.5, Color("#fffbd6"), true, -1, true)


func _draw() -> void:
	var reduced: bool = get_node("/root/DisplaySettings").reduce_effects
	_draw_boost()
	if shot_time > 0.0 and not reduced:
		var target := to_local(shot_endpoint)
		if turret_type == "sentinel":
			var fade := shot_time / SHOT_DURATION
			draw_line(Vector2.ZERO, target, Color("#9663ff", fade * 0.6), 5.0, true)
			draw_line(Vector2.ZERO, target, Color("#ddfaff", fade), 1.7, true)
		else:
			draw_line(Vector2.ZERO, target, Color("#ffdb82"), 2.0, true)
