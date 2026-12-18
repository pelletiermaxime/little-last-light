extends Node2D

enum Skies { MOON, STORM, FIREFLIES, METEORS, SPIRIT_MIST, VEILED_MOON }
enum Event { NONE, SWARM, STAR, ECLIPSE, SPIRIT, BLOOD }
const NAMES := ["Full Moon", "Thunderstorm", "Firefly Season", "Meteor Shower", "Spirit Mist", "Veiled Moon"]
const HINTS := ["", "Follow the fireflies for energy", "Catch the falling star", "Eclipse · double energy, more shadows", "Guard the wandering spirit", "Blood Moon · a swarm approaches"]
const GLOW := preload("res://art/glow.svg")
const GOLD := Color("#ffda72")
const MINT := Color("#91fff0")
const SWARM_RADIUS := 74.0
const EVENT_SECONDS := [0, 14, 10, 30, 17, 20]
const COMPANION_SECONDS := 60.0
const HEAL_INTERVAL := 5.0
const HEAL_FRACTION := 0.03


static func forecast_key(kind: int) -> String:
	return "forecast." + Skies.find_key(kind)


static func event_key(kind: Event) -> String:
	return "event." + Event.find_key(kind)

class Spirit extends Node2D:
	var hp := 60.0
	func take_damage(amount: float) -> void:
		hp = maxf(0, hp - amount)

@onready var game := get_parent()
@onready var display := get_node("/root/DisplaySettings")
var sky := -1
var event := Event.NONE
var next_event := INF
var featured_next := false
var next_bolt := INF
var blood_moon := false
var followers := 0
var event_left := 0.0
var event_length := 0.0
var point := Vector2.ZERO
var destination := Vector2.ZERO
var reverse := false
var spirit := Spirit.new()
var companion_left := 0.0
var companion_position := Vector2.ZERO
var heal_flash := 0.0
var bolt := PackedVector2Array()
var flash := 0.0
var income: float:
	get: return (1.25 if sky == Skies.MOON else 1.0) * (2.0 if event == Event.ECLIPSE else 1.0)
var swarm_rate: float:
	get: return 4.0 * game.forests.rate() if event == Event.SWARM and game.lantern.position.distance_to(point) <= SWARM_RADIUS else 0.0
var pressure: float:
	get: return 2.0 if event == Event.BLOOD else (1.4 if event == Event.ECLIPSE else 1.0)
var health_factor: float:
	get: return 1.15 if sky == Skies.MOON else 1.0
var pickup_interval: float:
	get: return 0.8 if sky == Skies.FIREFLIES else 1.0


func _ready() -> void:
	add_child(spirit)
	reset()


func begin(forecast: int) -> void:
	reset()
	sky = forecast
	if sky < 0:
		return
	if game.phase == game.Phase.RUNNING:
		game.encounters.seen[forecast_key(sky)] = true
	next_bolt = 9.0
	blood_moon = randf() < 0.05
	if sky in [Skies.SPIRIT_MIST, Skies.VEILED_MOON]:
		featured_next = true
		next_event = randf_range(25, 35)
	else:
		next_event = randf_range(42, 82) if sky != Skies.METEORS else randf_range(16, 31)
	set_process(true)


func reset() -> void:
	_finish_event()
	sky = -1
	next_event = INF
	featured_next = false
	next_bolt = INF
	flash = 0.0
	companion_left = 0.0
	heal_flash = 0.0
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	if get_tree().paused or game.phase != game.Phase.RUNNING:
		return
	var t: float = game.encounter_time()
	var redraw := flash > 0 or event != Event.NONE or companion_left > 0 or heal_flash > 0
	flash = maxf(0, flash - delta)
	heal_flash = maxf(0, heal_flash - delta)
	# A rescued spirit stays through other events and boss arrivals.
	if companion_left > 0:
		_advance_companion(delta)
	if redraw:
		queue_redraw()
	if sky < 0 and flash <= 0 and companion_left <= 0 and heal_flash <= 0:
		set_process(false)
		return
	if event == Event.NONE and t < next_event and game.lantern.elapsed < next_bolt:
		return
	# Respect the quiet after a late boss defeat even on a short night.
	var rest: float = 12.0 / game.night_scale()
	if (t >= game.clearing.drencher_end and t < game.clearing.drencher_end + rest) or (t >= game.clearing.rainkeeper_end and t < game.clearing.rainkeeper_end + rest):
		_finish_event()
		return
	if sky == Skies.STORM and game.lantern.elapsed >= next_bolt and (t < 885 or t >= 900):
		next_bolt = game.lantern.elapsed + randf_range(10, 16)
		strike()
	# Leave boss arrivals, their aftermath and the final hush alone.
	var safe := t < 295 or (t > 315 and t < 595) or (t > 615 and t < 780)
	safe = safe and not get_tree().has_group("bosses")
	if not safe:
		_finish_event()
	elif event != Event.NONE:
		_advance_event(delta)
	elif t >= next_event and (t < 230 or (t > 375 and t < 530) or (t > 665 and t < 715)):
		var roll := randf()
		if featured_next:
			start_event(Event.SPIRIT if sky == Skies.SPIRIT_MIST else Event.ECLIPSE)
		elif sky == Skies.METEORS and (t < 40 or roll < 0.7):
			start_event(Event.STAR)
		elif blood_moon:
			blood_moon = false
			start_event(Event.BLOOD)
		elif sky == Skies.FIREFLIES and roll < 0.6:
			start_event(Event.SWARM)
		else:
			start_event(randi_range(Event.SWARM, Event.SPIRIT) as Event)
		if sky in [Skies.SPIRIT_MIST, Skies.VEILED_MOON]:
			# Alternate guaranteed encounters with normal rolls, outside boss windows.
			featured_next = not featured_next
			next_event = t + randf_range(86, 95)
		else:
			next_event = t + (randf_range(52, 82) if sky == Skies.METEORS else randf_range(145, 210))


func start_event(kind: Event) -> void:
	_finish_event()
	if kind == Event.NONE:
		return
	event = kind
	if game.phase == game.Phase.RUNNING:
		game.encounters.seen[event_key(kind)] = true
	event_length = EVENT_SECONDS[kind]
	event_left = event_length
	reverse = randf() < 0.5
	destination = Vector2(randf_range(0.2, 0.8), randf_range(0.32, 0.68))
	spirit.hp = 60.0
	get_node("/root/GameAudio").play(&"charge" if kind in [Event.BLOOD, Event.ECLIPSE] else &"kindling")
	if event == Event.SPIRIT:
		followers = 0
		for enemy in get_tree().get_nodes_in_group("enemies"):
			_follow_spirit(enemy)
		game.child_entered_tree.connect(_follow_spirit)
	_advance_event(0.0)
	queue_redraw()


func _follow_spirit(enemy: Node) -> void:
	if enemy.get_script() in [preload("res://enemies/enemy.gd"), preload("res://ashen/cinder.gd")]:
		if followers % 3 == 0:
			enemy.target = spirit
		followers += 1


func _finish_event() -> void:
	if event == Event.SPIRIT:
		game.child_entered_tree.disconnect(_follow_spirit)
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy.target == spirit:
				enemy.target = game.lantern
	event = Event.NONE
	event_left = 0


func _advance_event(delta: float) -> void:
	delta = minf(delta, event_left)
	event_left -= delta
	var progress := 1.0 - event_left / event_length
	var size := get_viewport_rect().size
	point = size * Vector2(lerpf(0.08, 0.92, 1.0 - progress if reverse else progress), destination.y + 0.1 * sin(TAU * progress))
	if event == Event.SPIRIT:
		spirit.position = point
		if spirit.hp <= 0:
			_finish_event()
		elif event_left <= 0:
			game.lantern.energy += 60.0 * game.forests.rate()
			companion_position = point
			companion_left = COMPANION_SECONDS
			set_process(true)
			get_node("/root/GameAudio").play(&"upgrade")
	elif event == Event.SWARM:
		game.lantern.energy += swarm_rate * delta
	elif event == Event.STAR:
		point = destination * size
		if event_left > 0 and event_length - event_left >= 0.8 and game.lantern.position.distance_to(point) <= 34:
			game.pickups.grant_overcharge()
			_finish_event()
	if event_left <= 0:
		_finish_event()


func _advance_companion(delta: float) -> void:
	var lamp = game.lantern
	var offset := Vector2(38 if lamp.position.x < 68 else -38, 38 if lamp.position.y < 68 else -38)
	companion_position = companion_position.lerp(lamp.position + offset, 1.0 - exp(-10.0 * delta))
	# Count every interval crossed, including the last pulse at expiry.
	var previous := ceili((companion_left - 0.000001) / HEAL_INTERVAL)
	companion_left = maxf(0, companion_left - delta)
	if companion_left < 0.000001:
		companion_left = 0.0
	var pulses := previous - ceili((companion_left - 0.000001) / HEAL_INTERVAL)
	if pulses > 0 and lamp.health > 0 and lamp.health < lamp.max_health:
		lamp.health = minf(lamp.max_health, lamp.health + pulses * HEAL_FRACTION * lamp.max_health)
		heal_flash = 0.65


func strike() -> void:
	var enemies := get_tree().get_nodes_in_group("enemies").filter(func(e):
		return not e.is_in_group("bosses") and not e.is_queued_for_deletion())
	if enemies.is_empty():
		return
	var impact: Vector2 = enemies.pick_random().position
	bolt.clear()
	for i in 11:
		bolt.append(impact + Vector2(randf_range(-20, 20) if i < 10 else 0.0, -impact.y * (1.0 - i * 0.1)))
	flash = 0.38
	set_process(true)
	get_node("/root/GameAudio").play(&"lightning", impact)
	for enemy in enemies:
		if enemy.position.distance_squared_to(impact) <= 88 * 88:
			enemy.take_damage(18)
	queue_redraw()


func _draw() -> void:
	var size := get_viewport_rect().size
	var reduced: bool = display.reduce_effects
	if flash > 0:
		var impact := bolt[-1]
		if not reduced:
			draw_polyline(bolt, Color("#84a7ff66"), flash * 17, true)
			draw_polyline(bolt, Color("#e8faff"), flash * 5, true)
		draw_arc(impact, 88.0 * (1 - flash), 0, TAU, 32, Color(MINT, flash), 2, true)
	var t: float = 0.0 if reduced else game.lantern.elapsed
	if companion_left > 0:
		_draw_spirit(companion_position + Vector2(0, 3 * sin(t * 3)), t, 0.72)
	if heal_flash > 0:
		var lamp: Vector2 = game.lantern.position
		var fade := heal_flash / 0.65
		var plus := lamp + Vector2(0, -29 if lamp.y > 55 else 29)
		if not reduced:
			draw_arc(lamp, 20 + 21 * (1 - fade), 0, TAU, 40, Color(MINT, fade * 0.8), 2, true)
			plus.y -= 12 * (1 - fade)
		for axis in [Vector2.UP, Vector2.RIGHT]:
			draw_line(plus - axis * 5, plus + axis * 5, Color(MINT, fade), 3, true)
	match event:
		Event.ECLIPSE, Event.BLOOD:
			var tint := Color("#a71325") if event == Event.BLOOD else Color("#070322")
			draw_rect(Rect2(Vector2.ZERO, size), Color(tint, 0.14 * minf(1, minf(event_left, event_length - event_left))))
		Event.SWARM:
			draw_arc(point, SWARM_RADIUS, 0, TAU, 60, Color(GOLD, 0.35), 1, true)
			for i in 26:
				var p := point + Vector2.from_angle(i * 2.4 + t * 0.6) * (16 + i * 2 + 6 * sin(t * 3 + i))
				draw_texture_rect(GLOW, Rect2(p - Vector2(14,14), Vector2(28,28)), false, GOLD)
				draw_circle(p, 1.6, Color.WHITE, true, -1, true)
		Event.STAR:
			var dir := Vector2(-0.65, -1.0)
			var drop := maxf(0.0, 0.8 - (event_length - event_left)) if not reduced else 0.0
			var p := point + dir * drop * size.y
			if drop > 0:
				draw_line(p, p + dir * 98, GOLD, 3, true)
			draw_texture_rect(GLOW, Rect2(p - Vector2(50,50), Vector2(100,100)), false, GOLD)
			draw_arc(point, 33, -PI/2, TAU * event_left/event_length - PI/2, 44, GOLD, 2, true)
			for i in 4:
				var v := Vector2.from_angle(i * PI/2)
				draw_colored_polygon(PackedVector2Array([p + v * 22, p + v.orthogonal()*6, p - v.orthogonal()*6]), Color("#fffbd1"))
		Event.SPIRIT:
			_draw_spirit(point, t, 1.0)
			draw_arc(point, 26, -PI/2, -PI/2 + TAU * spirit.hp/60.0, 44, MINT, 2, true)


func _draw_spirit(at: Vector2, t: float, factor: float) -> void:
	var half_size := Vector2(48, 48) * factor
	draw_texture_rect(GLOW, Rect2(at - half_size, half_size * 2), false, MINT)
	for side in [-1, 1]:
		draw_set_transform(at, side * (0.88 + 0.25 * sin(t * 6)), Vector2(0.5, 1) * factor)
		draw_circle(Vector2(0, -12), 13, MINT, true, -1, true)
	draw_set_transform(Vector2.ZERO)
	draw_circle(at, 7 * factor, Color.WHITE, true, -1, true)
