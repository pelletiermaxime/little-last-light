extends "res://turrets/turret.gd"

const WATER := preload("res://art/drencher.gd")
const SPEED := 540.0
const SPACING := 40.0
const POOL_RADIUS := 28.0
const PUSH_TIME := 0.16
const PUSH_DISTANCE := 38.0
var return_ratio := 0.0
var wave_width := 84.0
var pool_duration := 2.0

var direction := Vector2.RIGHT
var front := 0.0
var wave_damage := 0.0
var hit := {}
# The next shot may launch before the previous crest gets home.
var return_front := 0.0
var return_direction := Vector2.RIGHT
var return_damage := 0.0
var return_hit := {}
var pushes: Array[Dictionary] = []
var pools: Array[Dictionary] = []
var next_pool := 0.0
var tick := 0.0
var water := Node2D.new()


func _init() -> void:
	turret_type = "tidecaller"
	range_color = Color("#5decd9", 0.15)
	attack_range = 240.0
	fire_interval = 3.6
	water.z_index = -1
	water.draw.connect(_draw_water)
	add_child(water)


func reset_attack() -> void:
	super.reset_attack()
	front = 0.0
	return_front = 0.0
	return_hit.clear()
	tick = 0.0
	hit.clear()
	pools.clear()
	pushes.clear()
	water.queue_redraw()


func _attack(delta: float) -> void:
	var multiplier := _advance_cooldown(delta)
	shot_time = maxf(0.0, shot_time - delta)
	if cooldown <= 0.0 and front <= 0.0:
		var target := _find_target()
		if target:
			direction = global_position.direction_to(target.global_position)
			if direction.is_zero_approx():
				direction = Vector2.RIGHT
			hit.clear()
			front = 0.01
			next_pool = SPACING
			wave_damage = damage * multiplier
			cooldown += fire_interval
			shot_time = SHOT_DURATION
			get_node("/root/GameAudio").play(&"tide", global_position)
		else:
			cooldown = IDLE_SEARCH_INTERVAL
	if return_front > 0.0:
		_advance_return(SPEED * delta)
	if front > 0.0:
		_advance_wave(delta)
	if not pushes.is_empty():
		_push(delta)
	if not pools.is_empty():
		_soak(delta)
		water.queue_redraw()


func _advance_wave(delta: float) -> void:
	var previous := front
	front = minf(attack_range, front + SPEED * delta)
	while next_pool <= front:
		pools.append({"point": direction * next_pool, "life": pool_duration, "damage": wave_damage * 0.25, "angle": direction.angle()})
		next_pool += SPACING
	_sweep(previous, front, direction, wave_damage, hit, true)
	if front >= attack_range:
		front = 0.0
		if return_ratio > 0.0:
			return_front = attack_range
			return_direction = direction
			return_damage = wave_damage * return_ratio
			return_hit.clear()
			var remaining := previous + SPEED * delta - attack_range
			if remaining > 0.0:
				_advance_return(remaining)
	water.queue_redraw()


func _advance_return(distance: float) -> void:
	var previous := return_front
	return_front = maxf(0.0, previous - distance)
	_sweep(return_front, previous, return_direction, return_damage, return_hit, false)
	water.queue_redraw()


func _sweep(start: float, end: float, axis: Vector2, amount: float, struck: Dictionary, push: bool) -> void:
	# Sweep the whole distance even on a long frame. One impact per enemy per pass.
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_queued_for_deletion() or struck.has(enemy.get_instance_id()):
			continue
		var offset: Vector2 = enemy.global_position - global_position
		var along := axis.dot(offset)
		if along < start - 12 or along > end + 12 or absf(axis.cross(offset)) > wave_width * 0.5:
			continue
		struck[enemy.get_instance_id()] = true
		if push and not enemy.is_in_group("bosses"):
			pushes.append({"enemy": enemy, "left": PUSH_TIME, "axis": axis})
		_hit(enemy, amount)
		if not get_parent().lantern.running:
			return


func _push(delta: float) -> void:
	for i in range(pushes.size() - 1, -1, -1):
		var shove := pushes[i]
		if not is_instance_valid(shove.enemy) or shove.enemy.is_queued_for_deletion():
			pushes.remove_at(i)
			continue
		var step := minf(shove.left, delta)
		shove.enemy.position += shove.axis * PUSH_DISTANCE * step / PUSH_TIME
		shove.left -= step
		if shove.left <= 0.0:
			pushes.remove_at(i)


func _pool_damage_at(point: Vector2) -> float:
	var offset := point - global_position
	if offset.length_squared() <= (attack_range + POOL_RADIUS) ** 2:
		# Several puddles from the same tower still count as one.
		for pool in pools:
			if offset.distance_squared_to(pool.point) <= POOL_RADIUS ** 2:
				return pool.damage
	return 0.0


func _soak(delta: float) -> void:
	tick -= delta
	if tick <= 0.0:
		tick += 0.5
		var others := get_tree().get_nodes_in_group("turrets").filter(
			func(t): return t != self and t.turret_type == "tidecaller" and not t.pools.is_empty())
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy.is_queued_for_deletion():
				continue
			var amount := _pool_damage_at(enemy.global_position)
			if amount <= 0.0:
				continue
			var count := 1
			for other in others:
				if other._pool_damage_at(enemy.global_position) > 0.0:
					count += 1
			# Share 1 + 1/2 + 1/4 + ... across independent tick timers.
			if count > 1:
				amount *= (2.0 - pow(0.5, count - 1)) / count
			_hit(enemy, amount)
			if not get_parent().lantern.running:
				return
	for i in range(pools.size() - 1, -1, -1):
		pools[i].life -= delta
		if pools[i].life <= 0.0:
			pools.remove_at(i)


func _draw() -> void:
	_draw_boost()


func _draw_water() -> void:
	var region := WATER.region(WATER.Tile.POOL)
	for pool in pools:
		var fade := minf(1.0, pool.life * 1.8)
		# Stretch the eddies into a single wake. Gold foam marks friendly water.
		water.draw_set_transform(pool.point, pool.angle, Vector2(1.45, 1))
		var swirl: float = (pool.life - pool_duration) * 3.0 if visual.motion else 0.0
		var extent := Vector2.ONE * POOL_RADIUS
		water.draw_texture_rect_region(WATER.ATLAS, Rect2(-extent, extent * 2), region, Color(0.55, 1.4, 1.1, fade * 0.38))
		water.draw_arc(Vector2.ZERO, 21, swirl, swirl + 1.25, 10, Color(1, 0.87, 0.48, fade * 0.65), 1.1, true)
	if front > 0:
		_draw_crest(direction, front, false)
	if return_front > 0:
		_draw_crest(return_direction, return_front, true)


func _draw_crest(axis: Vector2, distance: float, returning: bool) -> void:
	water.draw_set_transform(axis * distance, axis.angle() + (PI if returning else 0.0))
	var crest := PackedVector2Array()
	var wake := PackedVector2Array()
	for i in 25:
		var t := i / 12.0 - 1.0
		var x := -t * t * 17.0
		if visual.motion:
			x += sin(distance * 0.08 + t * 11.0) * 2.0
		crest.append(Vector2(x, wave_width * 0.5 * t))
		wake.append(crest[-1] - Vector2(6 + (1.0 - t*t) * 19.0, 0))
	for i in range(24, -1, -1):
		wake.append(crest[i])
	water.draw_colored_polygon(wake, Color("#138fa9a6"))
	water.draw_polyline(crest, Color("#ffdb85ce") if returning else Color("#51efd9af"), 8.0, true)
	water.draw_polyline(crest, Color("#e1fffd"), 2.0, true)
	if visual.motion:
		for i in 12:
			var drop := crest[i * 2] + Vector2(6 + 5 * sin(distance * 0.06 + i * 7.5), 1)
			water.draw_circle(drop, 1.0 + 0.6 * sin(i * 4.0), Color("#cbfff5"), true, -1, true)
