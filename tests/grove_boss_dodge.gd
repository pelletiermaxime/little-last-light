extends RefCounted

# Score the same short steps as Veteran, whether boosting or escaping a pack.
const SMOLDER := preload("res://ashen/smolder.gd")
const FURNACE := preload("res://ashen/furnace.gd")
const STEP := 0.36
const REACTION_FLOOR := 0.10

# Remember only what the attack showed at a steering decision. A moving
# targeting line doesn't tell the player where the lance will lock.
class Cue:
	var clock: float
	var breath := INF
	var gaps: Array[float] = []
	var ray := Vector2.ZERO
	var turn := 0
	var locked := false

	func _init(boss: FURNACE) -> void:
		clock = boss.clock
		if boss.phase == FURNACE.Phase.INHALE:
			breath = boss.age - FURNACE.INHALE
			gaps.append(boss.gap_angle)
		elif boss.wave_age < INF:
			breath = boss.wave_age
			gaps.append(boss.opening(0))
			if boss.double_wave:
				gaps.append(boss.opening(1))
		if boss.phase in [FURNACE.Phase.LOCKED, FURNACE.Phase.LANCE]:
			locked = boss.phase == FURNACE.Phase.LOCKED
			ray = boss.aim
			turn = boss.turn

var furnace: FURNACE
var pending: Array[Cue] = []
var seen: Cue
var danger: Array[Vector4] = []
var reaction := 0.32


func observe(tree: SceneTree, here: Vector2, delay: float) -> void:
	reaction = delay
	danger.clear()
	var active: FURNACE
	for boss in tree.get_nodes_in_group("bosses"):
		if boss.is_queued_for_deletion() or boss.arrival_remaining > 0:
			continue
		if boss is SMOLDER:
			_read_sweep(boss, here)
		elif boss is FURNACE and not boss.frozen and boss.phase != FURNACE.Phase.ROOTS:
			active = boss
	if active != furnace or not is_instance_valid(active):
		pending.clear()
		seen = null
	furnace = active
	if furnace:
		pending.append(Cue.new(furnace))
		while not pending.is_empty() and furnace.clock - pending[0].clock >= REACTION_FLOOR - 0.00001:
			seen = pending.pop_front()


func _read_sweep(boss: SMOLDER, here: Vector2) -> void:
	var trail := boss.trail
	for i in trail.points.size():
		if trail.points[i].distance_squared_to(here) > 160 * 160:
			continue
		var age: float = trail.clock - trail.born[i]
		if age >= trail.lifetime:
			continue
		var r := maxf(trail.radius(age), trail.radius(age + STEP))
		var offset := trail.points[i] - here
		danger.append(Vector4(offset.x, offset.y, r + 16, 0))
	# Stillness stops the moving boss, but the trail burns independently.
	if boss.frozen:
		return
	# The coiled arc is fixed only after the boss shows its warning.
	if boss.state == SMOLDER.State.COIL and boss.charge * SMOLDER.WINDUP < reaction:
		return
	var start := boss.position
	var eta := (1 - boss.charge) * SMOLDER.WINDUP
	for i in range(boss.cursor, boss.route.size()):
		var p := boss.route[i]
		eta += p.distance_to(start) / ((385.0 if boss.rage else 315.0) * boss.slow_factor)
		var offset := p - here
		if offset.length_squared() < 180 * 180:
			danger.append(Vector4(offset.x, offset.y, boss.contact_distance + 20, eta))
		start = p


func risk(here: Vector2, velocity: Vector2) -> float:
	if is_instance_valid(furnace):
		return _furnace_risk(here - furnace.position, velocity)
	var worst := 0.0
	var speed_sq := maxf(1, velocity.length_squared())
	for hazard in danger:
		var offset := Vector2(hazard.x, hazard.y)
		var closest := clampf(offset.dot(velocity) / speed_sq, 0.06, STEP)
		var distance := offset.distance_to(velocity * closest)
		var end := offset.distance_to(velocity * STEP)
		# We can leave a future sweep line, but crossing live fire already hurts.
		var weight := 1.0 if hazard.w <= STEP else 0.43
		worst = maxf(worst, weight * (hazard.z - end) / 19.0)
		if hazard.w <= closest + 0.10:
			worst = maxf(worst, (hazard.z - distance) / 24.0)
	return worst


func _furnace_risk(offset: Vector2, velocity: Vector2) -> float:
	var next := offset + velocity * STEP
	var score := maxf(0, (78 - next.length()) / 12)
	if not seen:
		return score
	# Allow time to recognize each warning, then steer toward the last
	# observed gap. The second warning appears at the first release.
	if not seen.gaps.is_empty():
		var elapsed := seen.breath + (furnace.clock - seen.clock)
		for i in seen.gaps.size():
			var warning_age := elapsed + FURNACE.INHALE if i == 0 else elapsed
			if warning_age < reaction:
				continue
			var since := elapsed - i * FURNACE.SECOND
			var d := offset.length()
			var front := FURNACE.WAVE_START + since * FURNACE.WAVE_SPEED
			if d < front - 18:
				continue
			var eta := maxf(0, (d - front) / (FURNACE.WAVE_SPEED - velocity.dot(offset.normalized())))
			var point := offset + velocity * clampf(eta, 0.06, STEP)
			var gap := seen.gaps[i]
			var miss := absf(wrapf(point.angle() - gap, -FURNACE.SECTOR / 2, FURNACE.SECTOR / 2))
			var margin := point.length() * (FURNACE.GAP - miss)
			# A later opening must never outweigh a wave crossing right now.
			score += clampf((20 - margin) / 32, 0, 6) * (2.4 if eta < 0.46 else 0.72)
	if seen.locked:
		score += 1.4 * maxf(0, 0.8 + seen.turn * seen.ray.cross(velocity.normalized()))
	if seen.ray != Vector2.ZERO:
		for dt in [0.1, 0.22, STEP]:
			var p: Vector2 = offset + velocity * dt
			if p.dot(seen.ray) > 0:
				score += maxf(0, (FURNACE.BEAM_MAX + 19 - absf(p.cross(seen.ray))) / 22)
	return score
