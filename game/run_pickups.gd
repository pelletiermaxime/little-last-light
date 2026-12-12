extends Node2D

enum Kind { KINDLING, FLARE, SENTINEL, STILLNESS }

const NAMES := ["Kindling", "Flare", "Sentinel", "Stillness"]
const SENTINEL_SCRIPT = preload("res://turrets/sentinel.gd")
const STILLNESS_DURATION := 5.0
const FROST_WAVE_TIME := 0.62
const ENEMY := preload("res://enemies/enemy.gd")

const FIRST_SPAWN := 12.0
const LIFETIME := 18.0
const KINDLING_DURATION := 12.0
const COLLECTION_RADIUS := 28.0
const MARKER_RADIUS := 20.0
const MIN_DISTANCE := 160.0
const FLARE_RADIUS := 240.0
const FLARE_DAMAGE := 16.0

var next_spawn := FIRST_SPAWN
var active := false
var kind: Kind = Kind.KINDLING
var pickup_position := Vector2.ZERO
var remaining := 0.0
var kindling_remaining := 0.0
var notice_remaining := 0.0
var notice := ""
var explained_kinds: Dictionary = {}
var explain_current := false
var sentinel: Node2D
var stillness_remaining := 0.0
var frost_wave := Node2D.new()
var wave_remaining := 0.0
# Object keys can break dictionary iteration after death and later insertions.
# Instance IDs stay stable until we discard the saved processing mode.
var frozen_enemies: Dictionary[int, int] = {}
var status: Label
var timers: Label
var displayed_seconds := Vector3i.ZERO
var rng := RandomNumberGenerator.new()
@onready var main: Node2D = get_parent()


func _ready() -> void:
	rng.randomize()
	# Pickups stay above ordinary enemies but below warnings and droplets.
	z_index = 1
	frost_wave.z_as_relative = false
	frost_wave.z_index = -2
	frost_wave.draw.connect(_draw_frost_wave)
	add_child(frost_wave)
	get_node("/root/DisplaySettings").changed.connect(_refresh_wave)
	var layer := CanvasLayer.new()
	add_child(layer)
	status = preload("res://ui/ui_style.gd").label("", 16, Color("#ffe0a0"))
	status.add_theme_color_override("font_outline_color", Color("#08112bd9"))
	status.add_theme_constant_override("outline_size", 3)
	status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(status)
	timers = preload("res://ui/ui_style.gd").label("", 14, Color("#fff1c9"))
	timers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timers.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	timers.add_theme_color_override("font_outline_color", Color("#08112bd9"))
	timers.add_theme_constant_override("outline_size", 3)
	timers.add_theme_color_override("font_shadow_color", Color("#080d13"))
	timers.add_theme_constant_override("shadow_offset_y", 2)
	layer.add_child(timers)
	get_viewport().size_changed.connect(_layout)
	_layout()
	reset()


func _layout() -> void:
	var size := get_viewport_rect().size
	status.position = Vector2(16, size.y - 154)
	status.size = Vector2(size.x - 32, 60)
	timers.size = Vector2(minf(215, size.x * 0.44), 66)
	timers.position = Vector2(size.x - timers.size.x - 20, 18)
	# Resizing may move the marker, but never collects it from a menu callback.
	var arena := _spawn_rect()
	pickup_position = pickup_position.clamp(arena.position, arena.end)
	if is_instance_valid(sentinel):
		sentinel.position = sentinel.position.clamp(arena.position, arena.end)
	queue_redraw()


func _spawn_rect() -> Rect2:
	var size := get_viewport_rect().size
	# Keep labels clear of the top HUD and bottom brightness/status controls.
	var inset := Vector2(minf(90, size.x * 0.25), minf(180, size.y * 0.3))
	return Rect2(inset, (size - inset * 2.0).max(Vector2.ZERO))


func reset() -> void:
	_clear_sentinel()
	stillness_remaining = 0.0
	_thaw_enemies()
	wave_remaining = 0.0
	frost_wave.hide()
	active = false
	remaining = 0.0
	kindling_remaining = 0.0
	notice_remaining = 0.0
	next_spawn = FIRST_SPAWN
	explained_kinds.clear()
	explain_current = false
	if is_instance_valid(status):
		status.hide()
		timers.hide()
		displayed_seconds = Vector3i.ZERO
		timers.text = ""
	queue_redraw()


func consume_kindling(delta: float) -> float:
	var boosted := minf(delta, kindling_remaining)
	kindling_remaining = maxf(0.0, kindling_remaining - delta)
	return boosted


func _process(delta: float) -> void:
	if main.phase != main.Phase.RUNNING or get_tree().paused:
		return
	var had_visuals := active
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
		next_spawn = main.encounter_time() + rng.randf_range(24.0, 34.0)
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
				enemy.take_damage(FLARE_DAMAGE)
		if main.phase != main.Phase.RUNNING:
			# A lethal Flare on the Snuffer has already cleared the run HUD.
			return
		notice = "Flare · nearby enemies hit"
		notice_remaining = 2.5
	elif kind == Kind.SENTINEL:
		_clear_sentinel()
		sentinel = SENTINEL_SCRIPT.new()
		sentinel.z_as_relative = false
		sentinel.effects = main.get_node("CombatEffects")
		sentinel.damage = maxf(4.0, main.turret_damage() * 2.0)
		sentinel.position = pickup_position
		add_child(sentinel)
	else:
		get_node("/root/GameAudio").play(&"stillness")
		stillness_remaining = STILLNESS_DURATION
		_freeze_enemies()
		frost_wave.position = pickup_position
		wave_remaining = FROST_WAVE_TIME
		_refresh_wave()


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


func _refresh_status() -> void:
	var seconds := Vector3i(ceili(kindling_remaining), ceili(stillness_remaining), 0)
	if is_instance_valid(sentinel) and not sentinel.is_queued_for_deletion():
		seconds.z = ceili(sentinel.remaining)
	if displayed_seconds != seconds:
		displayed_seconds = seconds
		var effects: Array[String] = []
		if seconds.x > 0:
			effects.append("Kindling · energy ×2 · %ds" % seconds.x)
		if seconds.y > 0:
			effects.append("Stillness · %ds" % seconds.y)
		if seconds.z > 0:
			effects.append("Sentinel · %ds" % seconds.z)
		timers.text = "\n".join(effects)
		timers.add_theme_color_override("font_color", Color("#bcecff") if seconds.y > 0 else Color("#ffe0a0"))
		timers.visible = not effects.is_empty()
	var text := notice if notice_remaining > 0.0 else ""
	if active:
		if not explained_kinds.has(kind):
			explained_kinds[kind] = true
			explain_current = true
		if explain_current:
			text = _explanation()
	if status.text != text:
		status.text = text
	status.visible = not text.is_empty()


func _explanation() -> String:
	match kind:
		Kind.KINDLING:
			return "Kindling · Walk into the diamond before it fades.\nDoubles passive energy for %d seconds, including Energy Gain upgrades.\nBoss rewards stay unchanged." % int(KINDLING_DURATION)
		Kind.FLARE:
			return "Flare · Walk into the spark before it fades.\nUnleashes a powerful burst that damages enemies in a wide area.\nEnemy shots and pools of water remain dangerous."
		Kind.SENTINEL:
			return "Sentinel · Walk into the square before it fades.\nCreates a turret here for %ds: %d damage every 0.35s, 260-pixel range.\nDouble your turret damage (minimum 4); no proximity bonus." % [int(SENTINEL_SCRIPT.DURATION), int(maxf(4.0, main.turret_damage() * 2.0))]
		_:
			return "Stillness · Walk into the pause symbol before it fades.\nFreezes enemy movement and attacks across the arena for %d seconds.\nYou and turrets keep moving and firing; existing water and shots remain dangerous." % int(STILLNESS_DURATION)


func _draw() -> void:
	var color := Color("#ffbd59")
	if active:
		var point := pickup_position
		var opacity := minf(1.0, remaining / 3.0)
		color.a = opacity
		draw_circle(point, 26, Color(1.0, 0.65, 0.2, 0.1 * opacity))
		draw_arc(point, MARKER_RADIUS, -PI / 2, -PI / 2 + TAU * remaining / LIFETIME, 48, color, 2, true)
		if kind == Kind.KINDLING:
			draw_colored_polygon(PackedVector2Array([point + Vector2(0, -9), point + Vector2(6, 0), point + Vector2(0, 9), point + Vector2(-6, 0)]), color)
		elif kind == Kind.FLARE:
			for ray in range(8):
				var direction := Vector2.from_angle(ray * TAU / 8.0)
				draw_line(point + direction * 4, point + direction * 10, color, 2, true)
		elif kind == Kind.SENTINEL:
			draw_rect(Rect2(point - Vector2(8, 8), Vector2(16, 16)), color, false, 2)
			draw_circle(point, 3, color)
		else:
			draw_line(point + Vector2(-4, -9), point + Vector2(-4, 9), color, 3, true)
			draw_line(point + Vector2(4, -9), point + Vector2(4, 9), color, 3, true)
		var caption := "%s · %ds" % [NAMES[kind], ceili(remaining)]
		var font := ThemeDB.fallback_font
		var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(font, point + Vector2(-width / 2, 37), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, color)
