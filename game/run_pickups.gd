extends Node2D

enum Kind { KINDLING, FLARE, SENTINEL, STILLNESS, OVERCHARGE, TWIN, THUNDER, FIREFLIES, AFTERGLOW, WILDFIRE, GUARDIAN, BLACK_HOLE }

const NAMES := ["Kindling", "Flare", "Sentinel", "Stillness", "Overcharge", "Twin Flame", "Thunderstorm", "Fireflies", "Afterglow", "Wildfire", "Guardian", "Black Hole"]
const COLORS := [
	Color("#ffda58"), Color("#ff836d"), Color("#d3a1ff"), Color("#71edff"),
	Color("#8effaf"), Color("#ff9ed7"), Color("#8dabff"), Color("#e5fd53"),
	Color("#56e8d0"), Color("#ff903a"), Color("#57afff"), Color("#ff8ad2"),
]
const DURATIONS := {
	Kind.OVERCHARGE: 8.0, Kind.TWIN: 10.0, Kind.THUNDER: 10.0, Kind.FIREFLIES: 12.0,
	Kind.AFTERGLOW: 12.0, Kind.WILDFIRE: 12.0, Kind.GUARDIAN: 18.0, Kind.BLACK_HOLE: 10.0,
}
const HINTS := [
	"Double your energy generation for 12 seconds.", "Clear nearby shadows and damage bosses.",
	"Summon a powerful turret for 15 seconds.", "Freeze all enemies for 5 seconds.",
	"Double turret speed for 8 seconds.", "A ghost lantern boosts towers beyond your reach for 10 seconds.",
	"Lightning hits groups of shadows for 10 seconds.", "Five lights circle you and burn enemies, even bosses, for 12 seconds.",
	"Boosts linger for 3 seconds after you leave.", "Leave a burning trail for 12 seconds.",
	"Block the next three hits for up to 18 seconds.", "After 1s, pull for 10s. Darkened enemies deal no contact damage.",
]
const ICONS := preload("res://art/pickups.svg")
const GLOW := preload("res://art/glow.svg")
const INK := Color("#090d21")
const SENTINEL_SCRIPT = preload("res://turrets/sentinel.gd")
const TURRET := preload("res://turrets/turret.gd")
const TWIN_SPEED := 320.0
const TWIN_RETARGET := 0.25
const FIREFLY_COUNT := 5
const FIREFLY_RADIUS := 96.0
const FIREFLY_HIT_RADIUS := 28.0
const FIREFLY_TICKS_PER_SECOND := 10
const STILLNESS_DURATION := 5.0
const FROST_WAVE_TIME := 0.62
const ENEMY := preload("res://enemies/enemy.gd")
const CINDER := preload("res://ashen/cinder.gd")
const BURROWER := preload("res://ashen/burrower.gd")
const GIANT := preload("res://ashen/giant.gd")
const CHARGER := preload("res://enemies/charger.gd")
const DISK := preload("res://art/eclipse.gd")
const DISK_RADIUS := 70.0
const FORMATION := 1.0
const RELEASE_GRACE := 0.5
const PULL_RADIUS := 230.0
const CORE_RADIUS := 34.0
const CORE_DAMAGE := 0.25

const FIRST_SPAWN := 12.0
const LIFETIME := 18.0
const KINDLING_DURATION := 12.0
const COLLECTION_RADIUS := 28.0
const MARKER_RADIUS := 24.0
const MIN_DISTANCE := 160.0
const FLARE_RADIUS := 320.0
const FLARE_BOSS_DAMAGE := 16.0

var next_spawn := FIRST_SPAWN
var active := false
var kind: Kind = Kind.KINDLING
var pickup_position := Vector2.ZERO
var remaining := 0.0
var kindling_remaining := 0.0
var notice_remaining := 0.0
var notice := ""
var explained_kinds: Dictionary = {}
# Stable enum names survive reordering and are independent of per-run hints.
var discovered: Array[String] = []
var explain_current := false
var sentinel: Node2D
var stillness_remaining := 0.0
var frost_wave := Node2D.new()
var wave_remaining := 0.0
# Object keys can break dictionary iteration after death and later insertions.
# Instance IDs stay stable until we discard the saved processing mode.
var frozen_enemies: Dictionary[int, int] = {}
var status: Label
var description: Label
var timers := VBoxContainer.new()
var timer_labels: Dictionary = {}
var forecast: Label
var spirit_timer: Label
var event_hint: Label
var bonuses := {}
var twin := Vector2.ZERO
var twin_target := Vector2.ZERO
var twin_retarget_in := 0.0
var firefly_start := 0.0
var firefly_tick := 0
var firefly_previous_center := Vector2.ZERO
var firefly_sample_age := 0.0
var firefly_positions: Dictionary[int, Vector2] = {}
var vortex := DISK.new()
var trail: Array[Vector2] = []
var charges := 0
var shield_grace := 0.0
var next_thunder := 0.0
var rng := RandomNumberGenerator.new()
@onready var main: Node2D = get_parent()


func _ready() -> void:
	rng.randomize()
	# Pickups stay above ordinary enemies but below warnings and droplets.
	z_index = 1
	add_child(vortex)
	frost_wave.z_as_relative = false
	frost_wave.z_index = -2
	frost_wave.draw.connect(_draw_frost_wave)
	add_child(frost_wave)
	get_node("/root/DisplaySettings").changed.connect(_refresh_wave)
	var layer := CanvasLayer.new()
	add_child(layer)
	status = _label(17, Color.WHITE)
	layer.add_child(status)
	description = _label(16, Color("#fff5dc"))
	layer.add_child(description)
	timers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timers.add_theme_constant_override("separation", 1)
	layer.add_child(timers)
	forecast = _label(14, Color("#b7d5eb"))
	forecast.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	timers.add_child(forecast)
	spirit_timer = _label(14, main.night.MINT)
	spirit_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	timers.add_child(spirit_timer)
	event_hint = _label(16, Color("#ffda83"))
	layer.add_child(event_hint)
	for effect in [Kind.KINDLING, Kind.STILLNESS, Kind.SENTINEL] + DURATIONS.keys():
		var timer := _label(14, COLORS[effect])
		timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		timers.add_child(timer)
		timer.hide()
		timer_labels[effect] = timer
	get_viewport().size_changed.connect(_layout)
	_layout()
	reset()


func _label(font_size: int, color: Color) -> Label:
	var label := preload("res://ui/ui_style.gd").label("", font_size, color)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", 4)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


func _layout() -> void:
	var size := get_viewport_rect().size
	status.position = Vector2(16, size.y - 154)
	event_hint.position = status.position - Vector2(0, 28)
	event_hint.size = Vector2(size.x - 32, 26)
	status.size = Vector2(size.x - 32, 24)
	description.position = status.position + Vector2(0, 25)
	description.size = Vector2(size.x - 32, 46)
	timers.size = Vector2(minf(215, size.x * 0.44), 66)
	timers.position = Vector2(size.x - timers.size.x - 20, 18)
	if main.get_node("TouchLayer/TouchControls").enabled:
		timers.position.y = 82
	# Resizing may move the marker, but never collects it from a menu callback.
	var arena := _spawn_rect()
	pickup_position = pickup_position.clamp(arena.position, arena.end)
	vortex.position = vortex.position.clamp(arena.position, arena.end)
	if bonuses.has(Kind.TWIN):
		twin = twin.clamp(Vector2.ZERO, size)
		twin_retarget_in = 0.0
	if is_instance_valid(sentinel):
		sentinel.position = sentinel.position.clamp(arena.position, arena.end)
	queue_redraw()


func _spawn_rect() -> Rect2:
	var size := get_viewport_rect().size
	# Keep labels clear of the top HUD and bottom brightness/status controls.
	var inset := Vector2(minf(90, size.x * 0.25), minf(180, size.y * 0.3))
	return Rect2(inset, (size - inset * 2.0).max(Vector2.ZERO))


func reset() -> void:
	# A reset can also land in the grace window after the vortex closed.
	_release_vortex(0.0)
	_clear_sentinel()
	stillness_remaining = 0.0
	_thaw_enemies()
	wave_remaining = 0.0
	frost_wave.hide()
	vortex.hide()
	active = false
	remaining = 0.0
	kindling_remaining = 0.0
	bonuses.clear()
	firefly_positions.clear()
	trail.clear()
	charges = 0
	shield_grace = 0
	notice_remaining = 0.0
	next_spawn = FIRST_SPAWN
	explained_kinds.clear()
	explain_current = false
	if is_instance_valid(status):
		status.hide()
		description.hide()
		timers.hide()
		spirit_timer.hide()
		event_hint.hide()
		for label in timer_labels.values():
			label.hide()
	queue_redraw()


func consume_kindling(delta: float) -> float:
	var boosted := minf(delta, kindling_remaining)
	kindling_remaining = maxf(0.0, kindling_remaining - delta)
	return boosted


func _process(delta: float) -> void:
	if main.phase != main.Phase.RUNNING or get_tree().paused:
		return
	var had_visuals := active or not bonuses.is_empty()
	if not bonuses.is_empty():
		_update_bonuses(delta)
		if main.phase != main.Phase.RUNNING:
			return # A Firefly can end the run by defeating the Snuffer.
	if stillness_remaining > 0.0:
		stillness_remaining = maxf(0.0, stillness_remaining - delta)
		if stillness_remaining == 0.0:
			_thaw_enemies()
	if wave_remaining > 0.0:
		wave_remaining = maxf(0.0, wave_remaining - delta)
		frost_wave.visible = wave_remaining > 0.0
		frost_wave.queue_redraw()
	notice_remaining = maxf(0.0, notice_remaining - delta)
	if active:
		remaining = maxf(0.0, remaining - delta)
		if remaining <= 0.0:
			active = false
			notice = "Ember faded"
			notice_remaining = 2.0
		elif main.lantern.position.distance_to(pickup_position) <= COLLECTION_RADIUS:
			_collect()
	elif main.encounter_time() >= next_spawn:
		# No catch-up burst after a long frame, expiry, or viewport too small.
		next_spawn = main.encounter_time() + rng.randf_range(24.0, 34.0) * main.night.pickup_interval
		_spawn()
	_refresh_status()
	# Clear expired visuals once, then leave the empty canvas cached between offers.
	if had_visuals or active:
		queue_redraw()


func _spawn() -> bool:
	var arena := _spawn_rect()
	for attempt in range(24):
		var point := Vector2(rng.randf_range(arena.position.x, arena.end.x), rng.randf_range(arena.position.y, arena.end.y))
		if point.distance_to(main.lantern.position) < MIN_DISTANCE:
			continue
		pickup_position = point
		kind = rng.randi_range(0, Kind.size() - 1) as Kind
		remaining = LIFETIME
		active = true
		explain_current = false
		return true
	return false


func _collect() -> void:
	if not active or main.phase != main.Phase.RUNNING or main.lantern.health <= 0.0:
		return
	active = false
	main.statistics.run_pickups += 1
	_discover(kind)
	# The first strike supplies Thunderstorm's sound.
	if kind != Kind.THUNDER:
		get_node("/root/GameAudio").play(&"pickup", pickup_position)
	if kind == Kind.KINDLING:
		get_node("/root/GameAudio").play(&"kindling")
		# Refresh rather than stack if cadence is shortened for a future experiment.
		kindling_remaining = KINDLING_DURATION
	elif kind == Kind.FLARE:
		get_node("/root/GameAudio").play(&"flare")
		main.get_node("MajorEffects").flare(pickup_position, FLARE_RADIUS)
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if not enemy.is_queued_for_deletion() and enemy.global_position.distance_squared_to(pickup_position) <= FLARE_RADIUS * FLARE_RADIUS:
				enemy.take_damage(FLARE_BOSS_DAMAGE if enemy.is_in_group("bosses") else enemy.health)
		if main.phase != main.Phase.RUNNING:
			# A lethal Flare on the Snuffer has already cleared the run HUD.
			return
		notice = "Flare · nearby enemies hit"
		notice_remaining = 2.5
	elif kind == Kind.SENTINEL:
		_clear_sentinel()
		sentinel = SENTINEL_SCRIPT.new()
		sentinel.pickups = self
		sentinel.z_as_relative = false
		sentinel.effects = main.get_node("CombatEffects")
		sentinel.damage = maxf(4.0, main.turret_damage() * 2.0)
		sentinel.position = pickup_position
		sentinel.track_run(main.defense, main.get_arena_rect().size)
		add_child(sentinel)
	elif kind == Kind.STILLNESS:
		get_node("/root/GameAudio").play(&"stillness")
		stillness_remaining = STILLNESS_DURATION
		_freeze_enemies()
		frost_wave.position = pickup_position
		wave_remaining = FROST_WAVE_TIME
		_refresh_wave()
	else:
		bonuses[kind] = DURATIONS[kind]
		match kind:
			Kind.TWIN:
				twin = pickup_position
				twin_retarget_in = 0.0
			Kind.FIREFLIES:
				firefly_start = main.lantern.elapsed
				firefly_previous_center = main.lantern.position
				firefly_tick = 0
				_sample_firefly_targets(get_tree().get_nodes_in_group("enemies"), 0.0)
			Kind.THUNDER: next_thunder = 0
			Kind.GUARDIAN: charges = 3
			Kind.BLACK_HOLE:
				if vortex.visible:
					_release_vortex(RELEASE_GRACE)
				bonuses[kind] += FORMATION
				vortex.position = pickup_position
			Kind.WILDFIRE: trail.clear()


func _discover(effect: Kind) -> void:
	var key: String = Kind.find_key(effect)
	if key not in discovered:
		discovered.append(key)


func grant_overcharge() -> void:
	_discover(Kind.OVERCHARGE)
	bonuses[Kind.OVERCHARGE] = DURATIONS[Kind.OVERCHARGE]
	get_node("/root/GameAudio").play(&"pickup", main.lantern.position)


func block_hit() -> bool:
	if not is_zero_approx(shield_grace):
		return true
	if charges <= 0:
		return false
	charges -= 1
	# One charge absorbs one contact, not one frame of sustained damage.
	shield_grace = 0.55
	if charges == 0:
		bonuses[Kind.GUARDIAN] = shield_grace
	get_node("/root/GameAudio").play(&"pulse", main.lantern.position)
	return true


func _orbit(index: int, time: float = main.lantern.elapsed, center: Vector2 = main.lantern.position) -> Vector2:
	return center + Vector2.from_angle(time * 3.0 + index * TAU / FIREFLY_COUNT) * FIREFLY_RADIUS


func _sample_firefly_targets(enemies: Array[Node], age: float) -> void:
	firefly_sample_age = age
	firefly_positions.clear()
	for enemy in enemies:
		firefly_positions[enemy.get_instance_id()] = enemy.position


func _advance_fireflies(delta: float) -> void:
	# Sample the orbit at exact tenths of a second, including the last tick
	# on expiry. A late frame must neither shift the orbit nor lose a hit.
	var duration: float = DURATIONS[Kind.FIREFLIES]
	var age: float = duration - bonuses[Kind.FIREFLIES]
	var due := floori(minf(age + delta, duration) * FIREFLY_TICKS_PER_SECOND + 0.000001)
	var center: Vector2 = main.lantern.position
	var previous := firefly_previous_center
	firefly_previous_center = center
	if firefly_tick >= due:
		return
	# Only scan the swarm on hit frames. Interpolate moving targets between
	# samples instead of applying every overdue tick at their final position.
	var enemies := get_tree().get_nodes_in_group("enemies")
	while firefly_tick < due:
		firefly_tick += 1
		var time := float(firefly_tick) / FIREFLY_TICKS_PER_SECOND
		var origin := previous.lerp(center, clampf((time - age) / delta, 0.0, 1.0))
		var weight := clampf((time - firefly_sample_age) / (age + delta - firefly_sample_age), 0.0, 1.0)
		_hit_with_fireflies(firefly_start + time, origin, enemies, weight)
		if main.phase != main.Phase.RUNNING:
			return
	if firefly_tick == duration * FIREFLY_TICKS_PER_SECOND:
		# Avoid an extra frame on the HUD from fractional time left over.
		bonuses[Kind.FIREFLIES] = 0.0
	else:
		_sample_firefly_targets(enemies, age + delta)


func _hit_with_fireflies(time: float, center: Vector2, enemies: Array[Node], weight: float) -> void:
	var lights: Array[Vector2] = []
	for i in FIREFLY_COUNT:
		lights.append(_orbit(i, time, center))
	# Firstlight starts at 1. Fireflies start at 3 and share its Damage upgrades.
	var damage: float = main.turret_damage() + 2.0
	for enemy in enemies:
		if enemy.is_queued_for_deletion():
			continue
		var previous: Vector2 = firefly_positions.get(enemy.get_instance_id(), enemy.position)
		var point := previous.lerp(enemy.position, weight)
		for light in lights:
			if point.distance_squared_to(light) < FIREFLY_HIT_RADIUS * FIREFLY_HIT_RADIUS:
				enemy.take_damage(damage)
				if main.phase != main.Phase.RUNNING:
					return
				break


func _best_twin_position() -> Vector2:
	var towers: Array[Vector2] = []
	for tower in get_tree().get_nodes_in_group("turrets"):
		if tower.can_receive_boost() and not tower.in_boost_range() and tower.afterglow <= 0.0:
			towers.append(tower.global_position)
	if towers.is_empty():
		return twin

	# A group can fit between towers even when no tower covers the others.
	# Check both intersections of each pair of boost circles, just inside
	# the radius to keep floating-point rounding from dropping edge towers.
	const RADIUS := TURRET.BOOST_RADIUS
	var candidates: Array[Vector2] = [twin]
	for i in towers.size():
		candidates.append(towers[i])
		for j in i:
			var half := (towers[i] - towers[j]) * 0.5
			if half.length_squared() > RADIUS * RADIUS:
				continue
			var midpoint := towers[j] + half
			var height := sqrt(maxf(0.0, (RADIUS - 0.001) ** 2 - half.length_squared()))
			var offset := half.orthogonal().normalized() * height
			candidates.append(midpoint + offset)
			candidates.append(midpoint - offset)

	var best := twin
	var most := 0
	var size := get_viewport_rect().size
	for candidate in candidates:
		var point := candidate.clamp(Vector2.ZERO, size)
		var count := 0
		for tower in towers:
			if point.distance_squared_to(tower) <= RADIUS * RADIUS:
				count += 1
		if count > most or (count == most and twin.distance_squared_to(point) < twin.distance_squared_to(best)):
			best = point
			most = count
	return best


func _update_bonuses(delta: float) -> void:
	if bonuses.has(Kind.FIREFLIES) and delta > 0.0:
		_advance_fireflies(delta)
		if main.phase != main.Phase.RUNNING:
			return
	if bonuses.has(Kind.WILDFIRE) or bonuses.has(Kind.BLACK_HOLE):
		var burns := _ticks_left(Kind.WILDFIRE) - _ticks_left(Kind.WILDFIRE, delta)
		var first := _ticks_left(Kind.BLACK_HOLE)
		var pulls := first - _ticks_left(Kind.BLACK_HOLE, delta)
		for i in maxi(burns, pulls):
			# Sample each tenth at its midpoint, even across a long frame.
			var age: float = DURATIONS[Kind.BLACK_HOLE] - (first - i - 0.5) * 0.1
			_tick_area_effects(i < burns, smoothstep(0.0, 1.0, age) if i < pulls else 0.0)
	shield_grace = maxf(0.0, shield_grace - delta)
	for effect in bonuses.keys():
		bonuses[effect] -= delta
		if bonuses[effect] <= 0.000001:
			bonuses.erase(effect)
			_set_timer(effect, 0)
			if effect == Kind.GUARDIAN:
				charges = 0
			if effect == Kind.WILDFIRE:
				trail.clear()
			if effect == Kind.FIREFLIES:
				firefly_positions.clear()
			if effect == Kind.BLACK_HOLE:
				_release_vortex(RELEASE_GRACE)
				vortex.hide()
	if bonuses.has(Kind.BLACK_HOLE):
		# Keep the inward sweeps going for the full pickup, independent of Eclipse's three pulses.
		var duration: float = DURATIONS[Kind.BLACK_HOLE] + FORMATION
		var age: float = duration - bonuses[Kind.BLACK_HOLE]
		var radius := lerpf(9, DISK_RADIUS, smoothstep(0.0, FORMATION, age))
		vortex.pose(radius, age, duration - DISK.FADE, fmod(age / 1.25, 1.0), get_node("/root/DisplaySettings").reduce_effects)
	if bonuses.has(Kind.TWIN):
		twin_retarget_in -= delta
		if twin_retarget_in <= 0.000001:
			twin_target = _best_twin_position()
			twin_retarget_in = TWIN_RETARGET
		twin = twin.move_toward(twin_target, TWIN_SPEED * delta)
	if bonuses.has(Kind.THUNDER):
		next_thunder -= delta
		if next_thunder <= 0:
			main.night.strike()
			next_thunder = 1.2


func _ticks_left(effect: Kind, delta := 0.0) -> int:
	# The formation second never consumes a pull or adds extra damage ticks.
	var left: float = bonuses.get(effect, 0.0)
	return floori(clampf(left - delta, 0.0, DURATIONS[effect]) * 10 + 0.000001)


func _release_vortex(grace: float) -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not enemy is ENEMY:
			continue
		if enemy.black_hole == self:
			enemy.update_capture()
			enemy.black_hole = null
			enemy.release_grace = grace if enemy.captured else 0.0
			enemy.captured = enemy.release_grace > 0
		elif grace == 0 and enemy.release_grace > 0:
			enemy.release_grace = 0.0
			enemy.captured = false


func _pull_strength(enemy: Node2D) -> float:
	if enemy is CINDER:
		return 2.0 if enemy.fragment else 1.0
	if enemy is CHARGER or enemy is BURROWER:
		return 0.5
	if enemy is GIANT:
		return GIANT.VORTEX_RESPONSE
	return 1.0 if enemy.get_script() == ENEMY else 0.0


func _tick_area_effects(burning: bool, pull: float) -> void:
	if burning:
		trail.append(main.lantern.position)
		if trail.size() > 17:
			trail.pop_front()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.is_queued_for_deletion() or enemy.is_in_group("bosses"):
			continue
		var point: Vector2 = enemy.position
		var strength := _pull_strength(enemy) if pull > 0 else 0.0
		if strength > 0 and point.distance_squared_to(vortex.position) < PULL_RADIUS * PULL_RADIUS:
			# Keep the hammer planted on the fracture warning until impact.
			if not enemy.frozen and not (enemy is GIANT and enemy.windup > 0):
				enemy.position = point.move_toward(vortex.position, 16 * pull * strength)
			enemy.release_grace = 0.0
			enemy.black_hole = self
			enemy.update_capture()
			if not enemy.frozen and enemy.position.distance_squared_to(vortex.position) <= CORE_RADIUS * CORE_RADIUS:
				enemy.take_damage(CORE_DAMAGE, false)
		if not burning:
			continue
		for ember in trail:
			if point.distance_squared_to(ember) < 23 * 23:
				enemy.take_damage(1)
				break


func _draw_bonuses() -> void:
	var lamp: Vector2 = main.lantern.position
	if bonuses.has(Kind.BLACK_HOLE):
		var forming: float = bonuses[Kind.BLACK_HOLE] - DURATIONS[Kind.BLACK_HOLE]
		if forming <= 0:
			draw_arc(vortex.position, DISK_RADIUS, 0, TAU, 72, Color("#d9b7ffbf"), 1.6, true)
		elif not get_node("/root/DisplaySettings").reduce_effects:
			for i in 24:
				var t := fmod(forming / FORMATION + i * 0.37, 1.0)
				var ray := Vector2.from_angle(i * 2.4 + t * 1.8)
				var p := vortex.position + ray * (9 + t * DISK_RADIUS)
				draw_line(p, p + (ray + ray.orthogonal()) * 4, Color(DISK.PEARL, sin(t * PI)), 1.7, true)
	if bonuses.has(Kind.TWIN):
		draw_texture_rect(GLOW, Rect2(twin - Vector2(44,44), Vector2(88,88)), false, COLORS[Kind.TWIN])
		draw_texture_rect(preload("res://art/lantern.svg"), Rect2(twin - Vector2(13,13), Vector2(26,26)), false, Color("#ffb4efca"))
	if bonuses.has(Kind.FIREFLIES):
		for i in FIREFLY_COUNT:
			var p := _orbit(i)
			draw_texture_rect(GLOW, Rect2(p - Vector2(21,21), Vector2(42,42)), false, COLORS[Kind.FIREFLIES])
			draw_circle(p, 4, Color("#feffba"), true, -1, true)
	for i in trail.size():
		var opacity := 0.2 + 0.6 * i / trail.size()
		draw_texture_rect(GLOW, Rect2(trail[i] - Vector2(31,31), Vector2(62,62)), false, Color("#ff5d12", opacity))
		draw_circle(trail[i] + Vector2(sin(i*4.3)*6, -i%7), 2, Color("#ffdd75", opacity), true, -1, true)
	for i in charges:
		var start := i * TAU/3 + 0.1
		draw_arc(lamp, 22, start, start + 1.9, 18, COLORS[Kind.GUARDIAN], 2.5, true)


func _clear_sentinel() -> void:
	if is_instance_valid(sentinel):
		sentinel.process_mode = Node.PROCESS_MODE_DISABLED
		sentinel.queue_free()
	sentinel = null


func _freeze_enemies() -> void:
	# Catch arrivals before their first movement without scanning the swarm each frame.
	if not main.child_entered_tree.is_connected(_freeze_arrival):
		main.child_entered_tree.connect(_freeze_arrival)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		_freeze_arrival(enemy)


func _freeze_arrival(enemy: Node) -> void:
	if not enemy is ENEMY or enemy.is_queued_for_deletion():
		return
	var id := enemy.get_instance_id()
	if not frozen_enemies.has(id):
		frozen_enemies[id] = enemy.process_mode
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
		enemy.frozen = true


func _thaw_enemies() -> void:
	if main.child_entered_tree.is_connected(_freeze_arrival):
		main.child_entered_tree.disconnect(_freeze_arrival)
	for instance_id in frozen_enemies:
		var enemy := instance_from_id(instance_id) as Node2D
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			enemy.frozen = false
			enemy.process_mode = frozen_enemies[instance_id]
	frozen_enemies.clear()


func _refresh_wave() -> void:
	if get_node("/root/DisplaySettings").reduce_effects:
		wave_remaining = 0.0
	frost_wave.visible = wave_remaining > 0.0
	frost_wave.queue_redraw()


func _draw_frost_wave() -> void:
	var extent := get_viewport_rect().size
	var reach := frost_wave.position.max(extent - frost_wave.position).length()
	var fade := wave_remaining / FROST_WAVE_TIME
	var radius := lerpf(20, reach, 1 - fade * fade)
	frost_wave.draw_arc(Vector2.ZERO, radius - 10, 0, TAU, 128, Color("#57baff", 0.16 * fade), 20, true)
	frost_wave.draw_arc(Vector2.ZERO, radius, 0, TAU, 128, Color("#cefbff", 0.9 * fade), 2.5, true)
	frost_wave.draw_arc(Vector2.ZERO, radius - 18, 0, TAU, 128, Color("#88cfff", 0.6 * fade), 1, true)


func _set_timer(effect: Kind, seconds: int) -> void:
	var label: Label = timer_labels[effect]
	if label.get_meta("seconds", -1) == seconds and label.visible == (seconds > 0):
		return
	label.set_meta("seconds", seconds)
	label.visible = seconds > 0
	if label.visible:
		if effect == Kind.BLACK_HOLE and seconds > DURATIONS[effect]:
			label.text = "Black Hole · forming"
			return
		var name_text: String = NAMES[effect] + (" · energy ×2" if effect == Kind.KINDLING else "")
		label.text = "%s · %ds" % [name_text, seconds]


func _refresh_status() -> void:
	var night = main.night
	forecast.visible = night.sky >= 0
	if forecast.visible:
		forecast.text = night.NAMES[night.sky]
	spirit_timer.visible = night.companion_left > 0
	if spirit_timer.visible:
		spirit_timer.text = "Healing spirit · %ds" % ceili(night.companion_left)
	event_hint.visible = night.event != night.Event.NONE
	if event_hint.visible:
		event_hint.text = night.HINTS[night.event]
	var has_sentinel := is_instance_valid(sentinel) and not sentinel.is_queued_for_deletion()
	_set_timer(Kind.KINDLING, ceili(kindling_remaining))
	_set_timer(Kind.STILLNESS, ceili(stillness_remaining))
	_set_timer(Kind.SENTINEL, ceili(sentinel.remaining) if has_sentinel else 0)
	for effect in bonuses:
		_set_timer(effect, ceili(bonuses[effect]))
	timers.visible = forecast.visible or spirit_timer.visible or has_sentinel or kindling_remaining > 0 or stillness_remaining > 0 or not bonuses.is_empty()
	if active and not explained_kinds.has(kind):
		explained_kinds[kind] = true
		explain_current = true
		description.text = _explanation()
	description.visible = active and explain_current
	var text := notice if notice_remaining > 0.0 else ""
	if description.visible:
		text = NAMES[kind].to_upper()
	if status.text != text:
		status.text = text
		status.add_theme_color_override("font_color", COLORS[kind])
	status.visible = not text.is_empty()


func _explanation() -> String:
	return HINTS[kind]


func _draw() -> void:
	if not bonuses.is_empty():
		_draw_bonuses()
	if active:
		_draw_marker(kind, pickup_position, remaining)


func _draw_marker(effect: Kind, point: Vector2, seconds: float) -> void:
	var opacity := minf(1.0, seconds / 3.0)
	var color := Color(COLORS[effect], opacity)
	var ink := Color(INK, opacity)
	draw_texture_rect(GLOW, Rect2(point - Vector2(54, 54), Vector2(108, 108)), false, Color(color, 0.55 * opacity))
	draw_circle(point, MARKER_RADIUS + 2, ink, true, -1, true)
	draw_arc(point, MARKER_RADIUS, 0, TAU, 64, Color(color, 0.22 * opacity), 2.5, true)
	draw_arc(point, MARKER_RADIUS, -PI / 2, -PI / 2 + TAU * seconds / LIFETIME, 64, color, 2.5, true)
	var tile := ICONS.get_height()
	draw_texture_rect_region(ICONS, Rect2(point - Vector2(20, 20), Vector2(40, 40)),
		Rect2(effect * tile, 0, tile, tile), Color(Color.WHITE, opacity))
	var caption := "%s · %ds" % [NAMES[effect], ceili(seconds)]
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var baseline := (point + Vector2(-width / 2, 44)).round()
	draw_string_outline(font, baseline, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 4, ink)
	draw_string(font, baseline, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, color)
