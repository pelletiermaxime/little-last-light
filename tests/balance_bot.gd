extends RefCounted

const MOTIONS := ["hold", "patrol", "survivor", "booster", "greedy", "experienced"]
const LAYOUTS := ["rings", "fortress", "spread", "clusters", "beginner"]
const STRIKE = preload("res://hazards/shadow_strike.gd")
const DROP = preload("res://hazards/enemy_droplet.gd")
const TRAIL = preload("res://hazards/water_trail.gd")
const CHARGER = preload("res://enemies/charger.gd")
const KEEPER = preload("res://bosses/rainkeeper.gd")
const SNUFFER = preload("res://bosses/snuffer.gd")
const TOWER = preload("res://turrets/turret.gd")
const HORIZON := 0.36
var game
var motion: String
var route := 0
var next_decision := 0.0
var next_light := 0.0
var action := ""
var threats: Array[Vector3] = []
var boosts: Array[Vector2] = []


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
	action = "Holding center"
	game.lantern.touch_direction = Vector2.ZERO
	game.lantern.set_brightness(2 if motion == "greedy" else int(config.light))


func steer() -> void:
	if game == null or game.phase != game.Phase.RUNNING or game.get_tree().paused or motion == "hold":
		return
	var lamp = game.lantern
	var here: Vector2 = lamp.position
	var center: Vector2 = game.get_arena_rect().get_center()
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
		score += boosted * (42 if motion == "booster" else 13)
		var risk := _risk(point) + 0.5 * _risk(here.lerp(point, 0.5))
		score -= risk * (95 if motion == "greedy" else 340)
		if score > best:
			best = score
			move = direction
			active = boosted
	if danger:
		action = "Dodging"
	elif active > 0 and not chase:
		action = "Boosting %d towers" % active
	lamp.touch_direction = move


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
	threats.clear()
	if motion in ["booster", "experienced"]:
		for tower in tree.get_nodes_in_group("turrets"):
			if tower.turret_type != "pulse" and here.distance_to(tower.position) < 200:
				boosts.append(tower.position)
	for enemy in tree.get_nodes_in_group("enemies"):
		if enemy is KEEPER:
			if enemy.attack == KEEPER.Attack.WARNING:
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
			_avoid(enemy.position + enemy.heading * enemy.speed * 0.22, enemy.contact_distance + 68)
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
