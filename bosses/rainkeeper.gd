extends "res://enemies/enemy.gd"

signal defeated

enum Attack { ARRIVAL, RECOVERY, WARNING, ACTIVE }

const POOL_RADIUS := 115.0
const HEALTH = preload("res://ui/boss_health.gd")
const POOL_WARNING := 0.85
const POOL_DURATION := 4.0
const POOL_DPS := 12.0
const RAIN_STRIKES := 4
const ENRAGED_STRIKES := 5
const RAIN_STRIKE_INTERVAL := 0.35
const RAIN_RECOVERY := 3.0
const ENRAGED_RECOVERY := 2.0

var attack: Attack = Attack.ARRIVAL
var remaining := 3.0
var arrival_remaining := 3.0
var mark := Vector2.ZERO
var rain_strikes := 0
var enraged := false
var rain_pools: Array[Dictionary] = []
var water := preload("res://art/rain_strike.gd").new()
var keeper := preload("res://art/rainkeeper.gd").new()


func _ready() -> void:
	rime_radius = 48.0
	max_health = 1100.0
	speed = 78.0
	contact_distance = 30.0
	contact_damage_per_second = 0.0
	slow_susceptibility = 0.5
	super._ready()
	add_to_group("bosses")
	add_to_group("rainkeepers")
	z_index = 2
	add_child(water)


func _create_body() -> void:
	body = keeper
	add_child(body)


func boss_title() -> String:
	return "THE RAINKEEPER"


func _process(delta: float) -> void:
	if delta <= 0.0 or health <= 0.0 or is_queued_for_deletion() or not is_instance_valid(target) or not target.running:
		return
	var time_left := delta
	# Warning time cannot damage; older pools retain their own expiry clocks.
	while time_left > 0.000001 and not is_queued_for_deletion() and target.running:
		var step := minf(time_left, remaining)
		var movement_time := _consume_slow(step)
		if health <= 0:
			return
		_tick_rain(step)
		if attack == Attack.RECOVERY:
			_drift(movement_time)
		time_left -= step
		remaining = maxf(0.0, remaining - step)
		if remaining <= 0.000001:
			_advance()
	arrival_remaining = remaining if attack == Attack.ARRIVAL else 0.0
	keeper.advance(delta)
	water.refresh()
	queue_redraw()


func _drift(movement_time: float) -> void:
	var offset: Vector2 = target.global_position - global_position
	global_position += offset.normalized() * minf(speed * movement_time, maxf(0.0, offset.length() - 90.0))
	global_position = global_position.clamp(Vector2(36, 36), (get_parent().get_arena_rect().size - Vector2(36, 36)).max(Vector2(36, 36)))


func _advance() -> void:
	match attack:
		Attack.ARRIVAL, Attack.RECOVERY:
			rain_strikes = 0
			_mark_strike()
		Attack.WARNING:
			attack = Attack.ACTIVE
			rain_pools.append({"point": mark, "remaining": POOL_DURATION})
			get_node("/root/GameAudio").play(&"rain", mark)
			rain_strikes += 1
			remaining = RAIN_STRIKE_INTERVAL
		Attack.ACTIVE:
			if rain_strikes < (ENRAGED_STRIKES if enraged else RAIN_STRIKES):
				_mark_strike()
			else:
				attack = Attack.RECOVERY
				remaining = ENRAGED_RECOVERY if enraged else RAIN_RECOVERY


func _mark_strike() -> void:
	mark = target.global_position
	attack = Attack.WARNING
	remaining = POOL_WARNING
	get_node("/root/GameAudio").play(&"rain_warning", mark, 1.2 if enraged else 1.0)


func _tick_rain(step: float) -> void:
	# Old pools obstruct the return route, but overlap never multiplies damage.
	var exposure := 0.0
	for pool in rain_pools:
		# The lantern's center is safe as soon as it crosses the visible rim.
		if target.global_position.distance_to(pool.point) <= POOL_RADIUS:
			exposure = maxf(exposure, minf(step, pool.remaining))
		pool.remaining -= step
	rain_pools = rain_pools.filter(func(pool: Dictionary): return pool.remaining > 0.0)
	if exposure > 0.0:
		target.take_damage(POOL_DPS * exposure, "rainkeeper", "Rain pool")


func take_damage(amount: float, play_hit_sound := true) -> void:
	if attack == Attack.ARRIVAL: return
	var was_alive := health > 0.0
	super.take_damage(amount, play_hit_sound)
	if not enraged and health > 0.0 and health <= max_health * 0.5:
		enraged = true
		# Never shorten an active warning or move its mark.
		if attack == Attack.RECOVERY:
			remaining = minf(remaining, ENRAGED_RECOVERY)
		get_parent().clearing.weather.strike(position.x / get_viewport_rect().size.x)
		keeper.queue_redraw()
	if was_alive and health <= 0.0:
		defeated.emit()
	if health <= 0.0:
		rain_pools.clear()


func _draw() -> void:
	var pale := HEALTH.RAINKEEPER_ENRAGED if enraged else Color("#a6ebee")
	var strong: bool = get_node("/root/DisplaySettings").strong_danger_cues
	for pool in rain_pools:
		var point := to_local(pool.point)
		var fade: float = minf(1.0, pool.remaining / 0.5)
		draw_arc(point, POOL_RADIUS, 0, TAU, 80, Color(pale, fade), 3.0 if strong else 1.25, true)
	if attack == Attack.WARNING:
		var point := to_local(mark)
		draw_arc(point, POOL_RADIUS, 0, TAU, 80, Color("#0a2238"), 7.0 if strong else 5.0, true)
		draw_arc(point, POOL_RADIUS, 0, TAU, 80, Color.WHITE if strong else pale, 4.0 if strong else 2.5, true)
		draw_arc(point, POOL_RADIUS * remaining / POOL_WARNING, 0, TAU, 64, pale, 2.0, true)
		if point.length() > 36.0:
			draw_dashed_line(point.normalized() * 36.0, point, Color(pale, 0.45), 1.5, 10.0)
	if attack == Attack.ARRIVAL:
		draw_arc(Vector2.ZERO, 46, 0, TAU, 64, pale, 3.0, true)
	HEALTH.draw_overhead(self, 53.0)
