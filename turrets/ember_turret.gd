extends "res://turrets/turret.gd"

const FLIGHT_TIME := 0.45
var flight_time := FLIGHT_TIME
var splash_radius := 65.0
const FLASH_TIME := 0.25
const AMBER := Color("#ffc16b")
var pending_time: float = 0.0
var launched_damage: float = 0.0


func _init() -> void:
	turret_type = "ember"
	range_color = Color(1.0, 0.7, 0.35, 0.12)
	attack_range = 220.0
	fire_interval = 3.0
	damage = 1.0


func reset_attack() -> void:
	pending_time = 0.0
	launched_damage = 0.0
	super.reset_attack()


func _find_target() -> Node2D:
	var origin := global_position
	var range_sq := attack_range * attack_range
	var reach_sq := (attack_range + splash_radius) ** 2
	var splash_sq := splash_radius * splash_radius
	var candidates: Array[Node2D] = []
	var points: Array[Vector2] = []
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var point: Vector2 = enemy.global_position
		var distance := origin.distance_squared_to(point)
		if distance >= reach_sq or enemy.is_queued_for_deletion() or enemy.health <= 0.0:
			continue
		# Shadows just beyond firing range can still be caught by the blast.
		points.append(point)
		if distance < range_sq:
			candidates.append(enemy)
	if candidates.size() <= 1:
		return null if candidates.is_empty() else candidates[0]

	# Sort only the points. Keep candidates in tree order for exact ties.
	points.sort()
	var best: Node2D
	var closest := INF
	var most := 0
	for candidate in candidates:
		var point := candidate.global_position
		var distance := origin.distance_squared_to(point)
		# The horizontal span bounds how many shadows the circle could hit.
		var start := points.bsearch(Vector2(point.x - splash_radius, -INF))
		var end := points.bsearch(Vector2(point.x + splash_radius, INF))
		var possible := end - start
		if possible < most or (possible == most and distance >= closest):
			continue
		var hits := 0
		for i in range(start, end):
			if point.distance_squared_to(points[i]) <= splash_sq:
				hits += 1
		if hits > most or (hits == most and distance < closest):
			best = candidate
			most = hits
			closest = distance
	return best


func _attack(delta: float) -> void:
	var was_animating := pending_time > 0.0 or shot_time > 0.0
	var multiplier := _advance_cooldown(delta)
	shot_time = maxf(0.0, shot_time - delta)
	if pending_time > 0.0:
		pending_time -= delta
		if pending_time <= 0.000001:
			pending_time = 0.0
			_release_attack()
	if cooldown <= 0.0 and pending_time == 0.0:
		var target := _find_target()
		if target != null:
			# Snapshot the landing point, so movement or a killed target cannot steer the coal.
			shot_endpoint = target.global_position
			# Damage belongs to the launched coal, even if the lantern moves during flight.
			launched_damage = damage * multiplier
			pending_time = flight_time
			get_node("/root/GameAudio").play(&"coal", global_position)
			cooldown += fire_interval
		else:
			cooldown = IDLE_SEARCH_INTERVAL
	if was_animating or pending_time > 0.0 or shot_time > 0.0:
		queue_redraw()


func _release_attack() -> void:
	get_node("/root/GameAudio").play(&"burst", shot_endpoint)
	if effects:
		effects.explode(shot_endpoint, splash_radius)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_queued_for_deletion() or enemy.health <= 0.0:
			continue
		var distance_squared: float = enemy.global_position.distance_squared_to(shot_endpoint)
		if distance_squared <= splash_radius * splash_radius:
			var center := distance_squared <= splash_radius * splash_radius * 0.25
			_hit(enemy, launched_damage * (1.0 + precision_bonus if center else 1.0))
	shot_time = FLASH_TIME


func _draw() -> void:
	_draw_boost()
	var progress := 1.0 - pending_time / flight_time
	var flash := shot_time / FLASH_TIME
	var landing := to_local(shot_endpoint)
	if pending_time > 0.0:
		# Broken perimeter is the damage footprint, not acquisition range.
		for segment in range(12):
			var angle := TAU * segment / 12.0
			draw_arc(landing, splash_radius, angle, angle + TAU / 18.0, 6, Color(1.0, 0.75, 0.4, 0.55), 1.5, true)
		var coal := landing * progress + Vector2.UP * sin(progress * PI) * 40.0
		draw_circle(coal, 9.0, Color(1.0, 0.6, 0.15, 0.12))
		draw_circle(coal, 4.0, AMBER)
		draw_circle(coal, 1.5, Color("#fff3d4"))
	if flash > 0.0 and not get_node("/root/DisplaySettings").reduce_effects:
		draw_circle(landing, splash_radius, Color(1.0, 0.7, 0.3, flash * 0.15))
		draw_arc(landing, splash_radius, 0.0, TAU, 48, Color(1.0, 0.85, 0.6, flash), 2.0, true)
