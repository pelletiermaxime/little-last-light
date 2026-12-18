extends RefCounted

const MOTIONS := ["hold", "patrol", "survivor", "booster", "greedy", "experienced", "strafe", "adaptive", "veteran"]
const LAYOUTS := ["rings", "fortress", "spread", "clusters", "beginner"]
const STRIKE = preload("res://hazards/shadow_strike.gd")
const DROP = preload("res://hazards/enemy_droplet.gd")
const TRAIL = preload("res://hazards/water_trail.gd")
const CHARGER = preload("res://enemies/charger.gd")
const KEEPER = preload("res://bosses/rainkeeper.gd")
const SNUFFER = preload("res://bosses/snuffer.gd")
const TOWER = preload("res://turrets/turret.gd")
const K = preload("res://game/run_pickups.gd").Kind
const HORIZON := 0.36
const THAW_LEAD := 0.45
var game
var motion: String
var route := 0
var next_decision := 0.0
var next_light := 0.0
var escaping := false
var home := Vector2.ZERO
var action := ""
# Best input before accounting for moving fracture fronts, for paired telemetry.
var without_crossing := Vector2.ZERO
var threats: Array[Vector3] = []
var boosts: Array[Vector2] = []
var refresh_boosts: Array[Vector2] = []


static func player_name(mode: String) -> String:
	return {"hold":"AFK", "patrol":"Patroller", "adaptive":"Adaptive Strafe"}.get(mode, mode.capitalize())


# All layouts keep the free starter 80 px east of center. The random layout
# uses a private generator so changing formations can't roll a new forecast.
static func positions(layout: String, center: Vector2, campaign_seed: int) -> Array[Vector2]:
	var points: Array[Vector2] = []
	var starter := Vector2(80, 0)
	match layout:
		"rings":
			for ring in range(1, 4):
				for i in range(1 if ring == 1 else 0, 6 * ring):
					points.append(Vector2.from_angle(TAU * i / (6 * ring)) * 80 * ring)
		"fortress":
			for row in range(-4, 5):
				for column in range(-4, 5):
					var p := starter + Vector2(column * 74 + (row & 1) * 37, row * 64)
					if p != starter:
						points.append(p)
			points.sort_custom(func(a, b): return a.length_squared() < b.length_squared())
			points.resize(35)
		"spread":
			for y in range(-2, 3):
				for x in range(-3, 4):
					points.append(Vector2(x * 158, y * 128))
			points.sort_custom(func(a, b): return a.length_squared() < b.length_squared())
		"clusters":
			# Four consecutive purchases form a mixed battery at each site.
			for column in [0, -1, 1]:
				for row in [0, -1, 1]:
					for offset in [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
						var p: Vector2 = Vector2(column * 296, row * 204) + offset * 60
						if p.distance_to(starter) >= 72:
							points.append(p)
		"beginner":
			var rng := RandomNumberGenerator.new()
			rng.seed = campaign_seed
			while points.size() < 35:
				var p := Vector2(rng.randf_range(-490, 490), rng.randf_range(-265, 265))
				if p.distance_to(starter) >= 74 and points.all(func(other): return p.distance_to(other) >= 74):
					points.append(p)
	for i in points.size():
		points[i] += center
	return points


func begin(scene, config: Dictionary) -> void:
	game = scene
	motion = config.motion
	route = 0
	next_light = 0
	next_decision = 0
	escaping = false
	if motion == "veteran":
		home = _boost_position()
	action = "Holding center"
	game.lantern.touch_direction = Vector2.ZERO
	game.lantern.set_brightness(2 if motion in ["greedy", "adaptive", "veteran"] else int(config.light))


func steer() -> void:
	if game == null or game.phase != game.Phase.RUNNING or game.get_tree().paused or motion == "hold":
		return
	var lamp = game.lantern
	var here: Vector2 = lamp.position
	var center: Vector2 = game.get_arena_rect().get_center()
	if motion == "veteran":
		lamp.set_brightness(_veteran_light(game.get_tree(), lamp.brightness))
		if lamp.elapsed < next_decision:
			return
		escaping = _overwhelmed(here)
		if escaping:
			next_decision = lamp.elapsed + 0.095
			_strafe(lamp, here, center)
			return
	if motion in ["strafe", "adaptive"]:
		if motion == "adaptive":
			lamp.set_brightness(_adaptive_light(game.get_tree()))
		if lamp.elapsed >= next_decision:
			next_decision = lamp.elapsed + 0.095
			_strafe(lamp, here, center)
		return
	var target := center + Vector2.from_angle(TAU * route / 12) * 132
	if here.distance_to(target) < 12:
		route = (route + 1) % 12
	var pickup = game.pickups
	if motion == "patrol":
		action = "Patrolling"
		if pickup.active and here.distance_to(pickup.pickup_position) < 160:
			target = pickup.pickup_position
			action = "Collecting " + pickup.NAMES[pickup.kind]
		lamp.touch_direction = here.direction_to(target)
		return
	if lamp.elapsed < next_decision:
		return
	next_decision = lamp.elapsed + 0.12
	_scan(here)
	var danger := _risk(here) > 0.25
	if motion in ["greedy", "experienced"] and lamp.elapsed >= next_light:
		var low: bool = lamp.health <= lamp.max_health * 0.32
		var level := 2
		if low or danger:
			level = 0 if low or motion == "experienced" else 1
		elif motion == "experienced" and (lamp.health < lamp.max_health * 0.65 or game.get_tree().has_group("bosses")):
			level = 1
		lamp.set_brightness(level)
		next_light = lamp.elapsed + 1.5
	action = "Circling"
	var chase := false
	var boost_weight := 42 if motion in ["booster", "veteran"] else 13
	if motion == "veteran":
		action = "Returning to towers"
		target = home
		if pickup.bonuses.has(K.AFTERGLOW):
			boost_weight = 10
		elif pickup.bonuses.has(K.OVERCHARGE) and not game.get_tree().has_group("bosses"):
			boost_weight = 64
		if pickup.active and home.distance_to(pickup.pickup_position) < 155 and pickup.stillness_remaining <= 0:
			target = pickup.pickup_position
			action = "Collecting " + pickup.NAMES[pickup.kind]
			chase = true
	if motion in ["greedy", "experienced"]:
		if pickup.active and (motion == "greedy" or here.distance_to(pickup.pickup_position) < 310):
			target = pickup.pickup_position
			action = "Collecting " + pickup.NAMES[pickup.kind]
			chase = true
		elif game.night.event in [game.night.Event.SWARM, game.night.Event.STAR]:
			target = game.night.point
			action = "Gathering energy"
			chase = true
	var best := -INF
	var best_plain := -INF
	var move := Vector2.ZERO
	var arena: Rect2 = game.get_arena_rect().grow(-26)
	var active := 0
	# Score a short step in each direction, including the option to stay put.
	for i in 17:
		var direction := Vector2.ZERO if i == 16 else Vector2.from_angle(i * TAU / 16)
		var point: Vector2 = here + direction * lamp.move_speed * HORIZON
		if not arena.has_point(point):
			continue
		var boosted := 0
		for tower in boosts:
			if tower.distance_squared_to(point) <= TOWER.BOOST_RADIUS ** 2:
				boosted += 1
		var progress := here.distance_to(target) - point.distance_to(target)
		var score := progress * (2.2 if chase else 0.5) + direction.dot(lamp.touch_direction) * 12
		score += boosted * boost_weight
		# Visit unlit towers while the previous group still has Afterglow.
		for tower in refresh_boosts:
			if tower.distance_squared_to(point) <= TOWER.BOOST_RADIUS ** 2:
				score += 55
		var risk := _risk(point) + 0.5 * _risk(here.lerp(point, 0.5))
		var penalty := 95 if motion == "greedy" else 340
		if score - risk * penalty > best_plain:
			best_plain = score - risk * penalty
			without_crossing = direction
		risk += _crossing_risk(here, direction * lamp.move_speed)
		score -= risk * penalty
		if score > best:
			best = score
			move = direction
			active = boosted
	if danger:
		action = "Dodging"
	elif active > 0 and not chase:
		action = "Boosting %d towers" % active
	lamp.touch_direction = move


func _boost_position() -> Vector2:
	# Pick a defensible spot once per night, including off-center layouts.
	var best: Vector2 = game.get_arena_rect().get_center()
	var candidates := [best]
	for tower in game.get_tree().get_nodes_in_group("turrets"):
		if tower.turret_type != "pulse":
			candidates.append(tower.position)
	var most := -1
	for point in candidates:
		var count := 0
		for i in range(1, candidates.size()):
			if point.distance_squared_to(candidates[i]) <= TOWER.BOOST_RADIUS ** 2:
				count += 1
		if count > most:
			best = point
			most = count
	return best


func _veteran_light(tree: SceneTree, current: int) -> int:
	if tree.has_group("bosses"):
		return 0
	var count := tree.get_node_count_in_group("enemies")
	if game.pickups.kindling_remaining > 0:
		var lamp = game.lantern
		return 0 if count > 20 and lamp.health <= lamp.max_health * 0.25 else 2
	if count <= 20:
		return 2
	# Don't flicker as towers pick off individual shadows at the threshold.
	return 2 if current == 2 and count < 24 else 1


func _overwhelmed(here: Vector2) -> bool:
	# Dodge individual threats in place. Leave for a pack, then wait for a
	# clear route back instead of cutting through the swarm on the next step.
	var close := 0
	var inside := 0
	var pickups = game.pickups
	if pickups.stillness_remaining > THAW_LEAD:
		return false
	var protected: bool = pickups.charges >= 2 or pickups.shield_grace > HORIZON
	var hold_extra := 2 if protected else 0
	for enemy in game.get_tree().get_nodes_in_group("enemies"):
		if enemy.is_in_group("bosses") or enemy.is_queued_for_deletion():
			continue
		if enemy.position.distance_squared_to(here) <= 120 * 120:
			close += 1
		if enemy.position.distance_squared_to(home) <= 165 * 165:
			inside += 1
		if close >= 4 + hold_extra or inside >= 8 + hold_extra or (escaping and (inside >= 3 + hold_extra or close >= 2 + hold_extra)):
			return true
	return false


func _adaptive_light(tree: SceneTree) -> int:
	if tree.has_group("bosses"):
		return 0
	return 2 if tree.get_node_count_in_group("enemies") < 15 else 1


func _strafe(lamp: Node2D, here: Vector2, center: Vector2) -> void:
	# Keep moving around the pack. Only break the arc for pickups already ahead.
	action = "Strafing"
	var pickup = game.pickups
	# Keep the pack chasing across the vortex or burning trail. A tighter
	# orbit also brings the fireflies and lantern back through the defense.
	var pivot := center
	var radius := 185.0
	var circling_core := false
	if motion == "veteran":
		if pickup.bonuses.has(K.BLACK_HOLE) and lamp.health > lamp.max_health * 0.4 and here.distance_to(pickup.vortex.position) <= 310:
			circling_core = true
			pivot = pickup.vortex.position
			radius = 135.0
		elif pickup.bonuses.has(K.WILDFIRE):
			radius = 135.0
		elif pickup.bonuses.has(K.FIREFLIES):
			radius = 150.0
		elif pickup.bonuses.has(K.AFTERGLOW) or pickup.bonuses.has(K.OVERCHARGE):
			pivot = home
			radius = 155.0
	var offset := here - pivot
	var tangent := Vector2.from_angle(offset.angle() + PI / 2.0)
	var aim := (tangent + offset.normalized() * clampf((radius - offset.length()) / 55.0, -1.2, 1.2)).normalized()
	if offset.length() < 60:
		aim = Vector2.RIGHT
	if pickup.active and here.distance_to(pickup.pickup_position) < 160 and aim.dot(here.direction_to(pickup.pickup_position)) > 0.4:
		aim = here.direction_to(pickup.pickup_position)
		action = "Collecting " + pickup.NAMES[pickup.kind]
	var velocities: Array[Vector2] = []
	threats.clear()
	for enemy in game.get_tree().get_nodes_in_group("enemies"):
		var p: Vector2 = enemy.position - here
		if enemy is CHARGER:
			if enemy.state == CHARGER.State.CHARGING or (enemy.state == CHARGER.State.WARNING and enemy.state_remaining < 0.26):
				_avoid(p, 42)
				velocities.append(enemy.heading * enemy.charge_speed)
		elif p.length_squared() <= 180 * 180:
			# Preserve the normal 16 px buffer on larger enemies too.
			_avoid(p, maxf(36.0, enemy.contact_distance + 16.0))
			velocities.append(enemy.heading * enemy.speed * enemy.slow_factor)
	_strafe_hazards(here, velocities)
	var best := -INF
	var best_plain := -INF
	var step := Vector2.ZERO
	var box: Rect2 = game.get_arena_rect().grow(-22)
	for i in 16:
		var dir := Vector2.from_angle(TAU * i / 16.0)
		if not box.has_point(here + dir * 74):
			continue
		var score: float = dir.dot(aim) * 3.0 + dir.dot(lamp.touch_direction)
		if circling_core:
			score -= maxf(0, 90 - (here + dir * 74).distance_to(pivot)) * 0.08
		# Closest approach along the whole step, including fast crossing charges.
		for j in threats.size():
			var p := Vector2(threats[j].x, threats[j].y)
			var v: Vector2 = velocities[j] - dir * lamp.move_speed
			var t := clampf(-p.dot(v) / maxf(v.length_squared(), 0.1), 0.02, 0.39)
			var gap := (p + v * t).length()
			if gap < threats[j].z:
				score -= (threats[j].z - gap) * (1.2 - t * 2.0)
		if score > best_plain:
			best_plain = score
			without_crossing = dir
		score -= 32.0 * _crossing_risk(here, dir * lamp.move_speed)
		if score > best:
			best = score
			step = dir
	lamp.touch_direction = step


# Optional timed hazards shared by boost-seeking and escape decisions.
func _crossing_risk(_here: Vector2, _velocity: Vector2) -> float:
	return 0.0


func _strafe_hazards(here: Vector2, velocities: Array[Vector2]) -> void:
	for hazard in game.get_tree().get_nodes_in_group("hazards"):
		if hazard is DROP and hazard.position.distance_to(here) < 220:
			_avoid(hazard.position - here, 38)
			velocities.append(hazard.velocity)


func _avoid(p: Vector2, radius: float) -> void:
	threats.append(Vector3(p.x, p.y, radius))


func _risk(point: Vector2) -> float:
	var score := 0.0
	for t in threats:
		var distance := point.distance_squared_to(Vector2(t.x, t.y))
		if distance < t.z * t.z:
			score += 1.0 - distance / (t.z * t.z)
	return score


func _scan(here: Vector2) -> void:
	var tree: SceneTree = game.get_tree()
	boosts.clear()
	refresh_boosts.clear()
	threats.clear()
	var veteran := motion == "veteran"
	var pickup = game.pickups
	var frozen: bool = veteran and pickup.stillness_remaining > THAW_LEAD
	var afterglow: bool = veteran and pickup.bonuses.has(K.AFTERGLOW)
	var margin := 68
	if veteran and pickup.charges >= 2:
		margin = 34
	elif veteran and pickup.bonuses.has(K.FIREFLIES):
		margin = 44
	if motion in ["booster", "experienced", "veteran"]:
		for tower in tree.get_nodes_in_group("turrets"):
			if tower.turret_type != "pulse" and here.distance_to(tower.position) < 200:
				boosts.append(tower.position)
				if afterglow and tower.afterglow < 0.75:
					refresh_boosts.append(tower.position)
	for enemy in tree.get_nodes_in_group("enemies"):
		# Frozen bodies are safe to cross. Existing pools and shots still hurt.
		if frozen and enemy.frozen and not enemy is KEEPER:
			continue
		if enemy is KEEPER:
			if not frozen and enemy.attack == KEEPER.Attack.WARNING:
				_avoid(enemy.mark, KEEPER.POOL_RADIUS + 36)
			for pool in enemy.rain_pools:
				_avoid(pool.point, KEEPER.POOL_RADIUS + 26)
		elif enemy is SNUFFER:
			if enemy.attack in [SNUFFER.Attack.VOLLEY_WARNING, SNUFFER.Attack.VOLLEY]:
				_avoid(Geometry2D.get_closest_point_to_segment(here, enemy.position, enemy.position + enemy.heading * 800), 70)
		elif enemy is CHARGER and enemy.state in [CHARGER.State.WARNING, CHARGER.State.CHARGING]:
			var end: Vector2 = enemy.position + enemy.heading * enemy.charge_speed * enemy.charge_duration
			_avoid(Geometry2D.get_closest_point_to_segment(here, enemy.position, end), 85)
		elif here.distance_to(enemy.position) < 210:
			_avoid(enemy.position + enemy.heading * enemy.speed * 0.22, enemy.contact_distance + margin)
	for hazard in tree.get_nodes_in_group("hazards"):
		if hazard is STRIKE and not hazard.fired:
			_avoid(hazard.position, STRIKE.RADIUS + 50)
		elif hazard is TRAIL:
			for pool in hazard.puddles:
				if here.distance_to(pool.point) < 160:
					_avoid(pool.point, TRAIL.RADIUS + 36)
		elif hazard is DROP and here.distance_to(hazard.position) < 300:
			_avoid(hazard.position + hazard.velocity * 0.16, 44)
			_avoid(hazard.position + hazard.velocity * HORIZON, 42)
