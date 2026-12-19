extends "res://turrets/turret.gd"

const PET := preload("res://art/cindercoil.gd")
const WINDUP := 0.38
const FLIGHT := 1.42
const RELOAD := 6.0
const REACH := 330.0
var pet: PET
var inferno := 0
var wildfire := 0
var longcoil := 0
@onready var audio := get_node("/root/GameAudio")
var path := Curve2D.new()
var flight := 0.0
var power := 0.0
var hits := {}
var trail: Wake
var side := 1
var search := 0.0


func _init() -> void:
	turret_type = "cindercoil"
	fire_interval = RELOAD
	attack_range = REACH
	range_color = Color("#ffb35d38")


func _ready() -> void:
	super._ready()
	pet = PET.new()
	visual.glow.modulate = Color("#ff8926")
	pet.z_index = 1
	add_child(pet)


func reset_attack() -> void:
	super.reset_attack()
	cooldown = fire_interval
	hits.clear()
	path.clear_points()
	side = 1
	search = 0
	flight = 0
	if is_instance_valid(trail):
		trail.queue_free()
	if pet:
		pet.rest()


func _attack(delta: float) -> void:
	var reloading := cooldown > 0
	var boost := _advance_cooldown(delta)
	if reloading and cooldown <= 0:
		audio.play(&"coil_rumble", global_position)
	if path.point_count == 0:
		search -= delta
		if cooldown <= 0 and search <= 0:
			search = IDLE_SEARCH_INTERVAL
			_plan()
		if path.point_count == 0:
			pet.sleeping(1.0 - maxf(0, cooldown) / fire_interval)
			return
	flight += delta
	if flight < WINDUP:
		pet.wake(path.sample_baked(15), flight / WINDUP)
		return
	if not is_instance_valid(trail):
		power = damage * boost
		trail = Wake.new()
		trail.tower = self
		trail.dps = power * 0.6
		get_parent().add_child(trail)
		audio.play(&"coil_sweep", global_position)
	var progress := minf(1, (flight - WINDUP) / FLIGHT)
	var distance := path.get_baked_length() * progress
	var from := pet.head
	var to := path.sample_baked(distance)
	pet.fly(to, progress)
	if progress < 0.86 and to.length() > 28:
		trail.leave(global_position + to)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_queued_for_deletion() or hits.has(enemy.get_instance_id()):
			continue
		var p := to_local(enemy.global_position)
		var reach: float = 15 + enemy.contact_distance * 0.65
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, from, to)) <= reach:
			hits[enemy.get_instance_id()] = true
			_hit(enemy, power * 1.5)
	if progress >= 1:
		trail.finished = true
		trail = null
		path.clear_points()
		hits.clear()
		cooldown = fire_interval
		flight = 0


func _plan() -> void:
	# Aim across the pack at its predicted position halfway through the sweep.
	var targets: Array[Vector2] = []
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var p := to_local(enemy.global_position)
		if enemy.is_queued_for_deletion() or p.length() > attack_range:
			continue
		var velocity: Vector2 = enemy.heading * enemy.speed * enemy.slow_factor
		var lead: Vector2 = (velocity * (WINDUP + FLIGHT * 0.5)).limit_length(enemy.position.distance_to(enemy.target.position))
		targets.append((p + lead).limit_length(attack_range))
	if targets.is_empty():
		return
	var best := -INF
	var center := Vector2.ZERO
	for point in targets:
		var score := 0.0
		var sum := Vector2.ZERO
		for other in targets:
			var weight := 1.0 - smoothstep(35, 115, point.distance_to(other))
			score += weight
			sum += other * weight
		if score > best:
			best = score
			center = sum / score
	_curve(path, center, side, longcoil)
	side *= -1


static func _curve(route: Curve2D, center: Vector2, turn: int, level: int) -> void:
	var forward := center.normalized() if center.length() > 1 else Vector2.RIGHT
	var across := forward.orthogonal() * turn
	var depth := maxf(68, center.length())
	var width := clampf(depth * 0.62, 68, 119) + level * 9
	var flank := forward * depth * 0.57
	route.add_point(Vector2.ZERO, Vector2.ZERO, -across * width * 0.68)
	route.add_point(flank - across * width, -flank * 0.56, flank * 0.48)
	route.add_point(forward * depth, -across * width * 0.65, across * width * 0.65)
	route.add_point(flank + across * width, flank * 0.48, -flank * 0.56)
	route.add_point(Vector2.ZERO, across * width * 0.68)


static func trail_lifetime(level: int) -> float:
	return 3.0 + level * 0.3


static func spread_radius(level: int) -> float:
	return 32.0 + 8.0 * level if level > 0 else 0.0


static func spread_count(level: int) -> int:
	return ceili(level * 0.5)


static func draw_spark(canvas: CanvasItem, origin: Vector2, target: Vector2, progress: float) -> void:
	var point := origin.lerp(target, progress) + Vector2.UP * 12 * sin(progress * PI)
	canvas.draw_texture_rect(Wake.GLOW, Rect2(point - Vector2(13, 13), Vector2(26, 26)), false, Color("#ff7726"))
	canvas.draw_circle(point, 2.2, Color("#fff3b3"), true, -1, true)


class Wake extends "res://hazards/fire_path.gd":
	const BURN_TICKS := 10
	var tower: Node2D
	var dps := 0.0
	var tick := 0.0
	var finished := false
	var burning: Dictionary[int, int] = {}
	var deaths: Array[Vector2] = []
	var secondary: Dictionary[int, Vector2] = {}
	var embers := Node2D.new()
	var flames := Node2D.new()

	func _ready() -> void:
		lifetime = tower.trail_lifetime(tower.inferno)
		add_to_group("coil_wakes")
		super._ready()
		flames.z_index = 1
		flames.material = fire
		flames.draw.connect(_draw_ignition.bind(true))
		embers.z_index = 1
		embers.draw.connect(_draw_ignition.bind(false))
		add_child(embers)
		add_child(flames)

	func ambient_crackle() -> bool:
		return false

	func radius(age: float) -> float:
		return lerpf(8, 18 + tower.inferno * 2, smoothstep(0, 0.8, age)) * (1.0 - smoothstep(lifetime - 0.7, lifetime, age))

	func _burn(delta: float, _near: float) -> void:
		if not is_instance_valid(tower) or (finished and points.is_empty() and burning.is_empty() and deaths.is_empty()):
			queue_free()
			return
		tick += delta
		while tick >= 0.1:
			tick -= 0.1
			var remaining: Dictionary[int, int] = {}
			for enemy in get_tree().get_nodes_in_group("enemies"):
				if enemy.is_queued_for_deletion():
					continue
				var id := enemy.get_instance_id()
				# One tick per enemy. Re-entering the trail refreshes the burn.
				var left: int = BURN_TICKS if _touches(enemy) else burning.get(id, 0) - 1
				if left == BURN_TICKS and tower.wildfire > 0:
					secondary.erase(id)
					# Register before damage so even a lethal first tick counts.
					burning[id] = left
					if not enemy.killed.is_connected(_wildfire):
						enemy.killed.connect(_wildfire)
				if left < 0:
					continue
				var before: float = enemy.health
				enemy.take_damage(dps * 0.1, false)
				tower.record_hit(before - enemy.health)
				if left > 0 and enemy.health > 0:
					remaining[id] = left
			burning = remaining
			for id in secondary.keys():
				if not burning.has(id):
					secondary.erase(id)
			# Cinders spawn their fragments after killed is emitted. Resolve after
			# the damage pass so they can catch sparks regardless of tree order.
			for point in deaths:
				_spread(point)
			deaths.clear()
		flames.queue_redraw()
		embers.queue_redraw()

	func _wildfire(enemy: Node2D) -> void:
		var id := enemy.get_instance_id()
		if burning.has(id) and not secondary.has(id) and not is_queued_for_deletion():
			deaths.append(enemy.global_position)

	func _spread(origin: Vector2) -> void:
		var radius_sq: float = tower.spread_radius(tower.wildfire) ** 2
		var nearby: Array[Node2D] = []
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy.is_queued_for_deletion() or burning.has(enemy.get_instance_id()):
				continue
			if origin.distance_squared_to(enemy.global_position) <= radius_sq:
				nearby.append(enemy)
		nearby.sort_custom(func(a, b): return origin.distance_squared_to(a.global_position) < origin.distance_squared_to(b.global_position))
		for i in mini(nearby.size(), tower.spread_count(tower.wildfire)):
			var id := nearby[i].get_instance_id()
			burning[id] = BURN_TICKS
			secondary[id] = origin

	func _touches(enemy: Node2D) -> bool:
		for i in points.size():
			var reach: float = radius(clock - born[i]) + enemy.contact_distance * 0.45
			if points[i].distance_squared_to(enemy.global_position) <= reach * reach:
				return true
		return false

	func _draw_ignition(draw_flames: bool) -> void:
		for id in burning:
			var enemy := instance_from_id(id) as Node2D
			if not enemy or enemy.is_queued_for_deletion():
				continue
			var back: Vector2 = -enemy.heading
			var wind := (back + Vector2.UP * 0.62).normalized()
			var size := clampf(enemy.rime_radius / 19.0, 0.63, 1.4)
			var root := enemy.global_position + back * 10 * size
			if not draw_flames and not display.reduce_effects and secondary.has(id):
				var progress := ((BURN_TICKS - burning[id]) * 0.1 + tick) / 0.18
				if progress < 1:
					embers.draw_set_transform(Vector2.ZERO)
					tower.draw_spark(embers, secondary[id], enemy.global_position, progress)
			var t := 0.0 if display.reduce_effects else clock
			var heat := smoothstep(0, 4, burning[id] - tick * 10)
			var phase := float(id % 19)
			if draw_flames:
				for i in 4:
					var puff := 1.0 - i * 0.2
					var r := size * puff * (15 + 2 * sin(phase + t * 13 + i)) * heat
					var point := root + wind * (i * 9.0 * size * heat) + wind.orthogonal() * i * sin(t * 15 + phase + i)
					var rect := Rect2(point - Vector2(1.8, 3.0) * r, Vector2(3.6, 4.8) * r)
					flames.draw_texture_rect(GLOW, rect, false, Color(1, 1, 1, heat))
				continue
			embers.draw_set_transform(root, wind.angle(), Vector2.ONE * size)
			embers.draw_texture_rect(GLOW, Rect2(-28, -41, 82, 82), false, Color(1.5, 0.38, 0.04, heat))
			if display.reduce_effects:
				continue
			for i in 7:
				var u := fposmod(t * 1.6 + phase * 0.1 + i * 0.37, 1.0)
				var spark := Vector2(19 + 36 * u, (i - 3) * 4 + 5 * sin(phase + i + t * 11))
				embers.draw_line(spark, spark + Vector2(3, 0), Color(1.7, 0.98, 0.19, heat * (1 - u)), 1.7, true)
