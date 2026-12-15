extends Node2D
## One pausable canvas for short-lived effects. Never retain dead enemies, run
## a timer per particle, or consume the encounter director's random sequence.

signal ember_burst(point: Vector2, radius: float)

const GLOW := preload("res://art/glow.svg")
const FLASH_TIME := 0.085
const MAX_FLASHES := 32
const MAX_BURSTS := 48
const MAX_DEATHS := 12
const MAX_RIPPLES := 12

enum Kind { GOLD, BEAM, BOLT, EMBERS, SMOKE, RIPPLE, SPIRIT }

class Burst:
	var kind: Kind
	var point: Vector2
	var origin: Vector2
	var age := 0.0
	var duration: float
	var radius: float
	var travel: float
	var target: Node2D
	var phase: float
	var ember_shell := false

@onready var display := get_node("/root/DisplaySettings")
@onready var audio := get_node("/root/GameAudio")
var bursts: Array[Burst] = []
var flashes: Dictionary[int, float] = {}
var deaths := 0
var ripples := 0
var limit := 0


func _ready() -> void:
	display.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	limit = [0, 24, MAX_BURSTS][display.quality]
	if display.reduce_effects:
		limit = 0
	if bursts.size() > limit or display.reduce_effects:
		reset()
	set_process(not bursts.is_empty() or not flashes.is_empty())


func reset() -> void:
	for id in flashes:
		_clear_flash(id)
	flashes.clear()
	bursts.clear()
	deaths = 0
	ripples = 0
	set_process(false)
	queue_redraw()


func _clear_flash(id: int) -> void:
	var enemy := instance_from_id(id) as Node2D
	if is_instance_valid(enemy):
		enemy.set_hit_flash(false)


func on_damage(enemy: Node2D, play_hit_sound := true) -> void:
	if enemy.health > 0:
		if play_hit_sound:
			audio.play(&"hit", enemy.global_position)
	elif not enemy.is_in_group("bosses"):
		audio.play(&"pop", enemy.global_position)
	if display.reduce_effects:
		return
	if enemy.health <= 0:
		if enemy.is_in_group("bosses"):
			get_node("../MajorEffects").collapse(enemy)
			return
		if deaths < MAX_DEATHS:
			var smoke := _add(Kind.SMOKE, enemy.global_position, 0.49)
			if smoke:
				smoke.ember_shell = enemy.is_in_group("chargers")
				deaths += 1
		return
	var id := enemy.get_instance_id()
	if flashes.size() < MAX_FLASHES or flashes.has(id):
		flashes[id] = FLASH_TIME
		enemy.set_hit_flash(true)
		set_process(true)


func _add(kind: Kind, point: Vector2, duration: float) -> Burst:
	if bursts.size() >= limit:
		return null
	var burst := Burst.new()
	burst.kind = kind
	burst.point = to_local(point)
	burst.duration = duration
	burst.phase = fmod(point.x * 0.13 + point.y * 0.07, TAU)
	bursts.append(burst)
	set_process(true)
	queue_redraw()
	return burst


func shot(kind: String, origin: Vector2, point: Vector2) -> void:
	var burst: Burst
	match kind:
		"sniper": burst = _add(Kind.BEAM, point, 0.32)
		"sentinel": burst = _add(Kind.BOLT, point, 0.27)
		_: burst = _add(Kind.GOLD, point, 0.22)
	if burst:
		burst.origin = to_local(origin)


func explode(point: Vector2, radius: float) -> void:
	var burst := _add(Kind.EMBERS, point, 0.54)
	if burst:
		burst.radius = radius
		ember_burst.emit(point, radius)


func dissolve(point: Vector2) -> void:
	_add(Kind.SPIRIT, point, 0.72)


func ripple(origin: Vector2, enemy: Node2D, radius: float, travel: float) -> void:
	if ripples >= MAX_RIPPLES:
		return
	var burst := _add(Kind.RIPPLE, enemy.global_position, 0.19)
	if burst:
		ripples += 1
		burst.target = enemy
		burst.origin = to_local(origin)
		burst.radius = radius
		# Track the expanding front without delaying the actual slow.
		burst.travel = travel
		burst.age = -travel


func _process(delta: float) -> void:
	for id in flashes.keys():
		flashes[id] -= delta
		if flashes[id] <= 0.0:
			_clear_flash(id)
			flashes.erase(id)
	if not bursts.is_empty():
		queue_redraw()
	for i in range(bursts.size() - 1, -1, -1):
		var b := bursts[i]
		b.age += delta
		if b.kind == Kind.RIPPLE and b.travel > 0.0:
			if not is_instance_valid(b.target) or b.target.is_queued_for_deletion():
				b.age = b.duration
			else:
				b.point = to_local(b.target.global_position)
				if b.age >= 0.0 or b.origin.distance_to(b.point) <= lerpf(15.0, b.radius, 1.0 + b.age / b.travel):
					b.target = null
					b.travel = 0.0
					b.age = 0.0
		if b.age >= b.duration:
			if b.kind == Kind.SMOKE:
				deaths -= 1
			elif b.kind == Kind.RIPPLE:
				ripples -= 1
			bursts.remove_at(i)
	if bursts.is_empty() and flashes.is_empty():
		set_process(false)


func _draw() -> void:
	for b in bursts:
		if b.age < 0.0:
			continue
		var t := b.age / b.duration
		match b.kind:
			Kind.SMOKE: _smoke(b, t)
			Kind.GOLD, Kind.BEAM, Kind.BOLT: _strike(b, t)
			Kind.EMBERS: _embers(b, t)
			Kind.SPIRIT: _spirit(b, t)
			Kind.RIPPLE:
				draw_arc(b.point, 9 + 12 * t, 0, TAU, 24, Color("#91ffdf", 0.84 * (1 - t)), 2, true)


func _glow(point: Vector2, radius: float, color: Color) -> void:
	var size := Vector2.ONE * radius
	draw_texture_rect(GLOW, Rect2(point - size, size * 2), false, color)


func _strike(b: Burst, t: float) -> void:
	var fade := 1.0 - t
	var axis := b.origin.direction_to(b.point)
	var tint := Color("#ffbf42")
	if b.kind == Kind.BEAM:
		tint = Color("#70caff")
		draw_line(b.origin, b.point, Color(tint, 0.36 * fade), 7 * fade + 1, true)
		draw_line(b.origin, b.point, Color("#b1faff", fade), 1.3, true)
		var ray := axis.orthogonal() * 18 * fade
		draw_line(b.point - ray, b.point + ray, Color("#e3ffff", fade), 2 * fade, true)
	elif b.kind == Kind.BOLT:
		tint = Color("#bf98ff")
		var path := PackedVector2Array([b.origin])
		for i in range(1, 9):
			var u := i / 8.0
			var offset := sin(u * TAU * 1.5 - t * 5) * sin(u * PI) * 6.0
			path.append(b.origin.lerp(b.point, u) + axis.orthogonal() * offset)
		draw_polyline(path, Color(tint, fade), 1.6, true)
	_glow(b.point, 29 * fade + 8, Color(tint, fade))
	var count := 6 if display.quality == display.Quality.HIGH else 3
	var sparks := PackedVector2Array()
	var tips := PackedVector2Array()
	for i in count:
		var direction := axis.rotated(sin(b.phase + i * 2.4) * 1.12)
		var reach := 21 + 11 * cos(i * 4.0 + b.phase)
		var tip := b.point + direction * (6 + reach * (1 - fade * fade)) + Vector2.DOWN * t * t * 8
		sparks.append(tip - direction * (1 + 7 * fade))
		sparks.append(tip)
		tips.append(tip)
		tips.append(tip + direction * 2 * fade)
	draw_multiline(sparks, Color(tint, fade), 2, true)
	draw_multiline(tips, Color("#fffbe1", fade), 2, true)


func _smoke(b: Burst, t: float) -> void:
	var fade := 1.0 - t
	var glow := Color("#ff662e" if b.ember_shell else "#8357be", fade * 0.58)
	var flecks := Color("#ffdf87" if b.ember_shell else "#d1aeff", fade)
	var shards := PackedVector2Array()
	for i in 4:
		var angle := b.phase + i * 2.4
		var drift := Vector2.from_angle(angle + t * 1.2) * (4 + 12 * t)
		var point := b.point + drift + Vector2.UP * t * (14 + i * 3)
		_glow(point + Vector2.UP * 3, 17 + t * 12, glow)
		_glow(point, 18 + t * 13, Color("#060321", fade))
		var shard := b.point + Vector2.from_angle(angle) * (5 + 25 * sqrt(t)) + Vector2.UP * t * 11
		shards.append(shard)
		shards.append(shard + drift.normalized() * 4 * fade)
	draw_multiline(shards, flecks, 2, true)


func _embers(b: Burst, t: float) -> void:
	var fade := 1.0 - t
	_glow(b.point, b.radius * 1.5, Color("#ff661c", fade * fade))
	_glow(b.point, b.radius * fade, Color("#ffd14b", fade))
	var count := 16 if display.quality == display.Quality.HIGH else 8
	var sparks := PackedVector2Array()
	var tips := PackedVector2Array()
	for i in count:
		var angle := b.phase + i * 2.4
		var reach := b.radius * (0.65 + 0.3 * sin(i * 1.7))
		var drift := Vector2.from_angle(angle) * reach
		var point := b.point + drift * (1 - fade * fade) + Vector2.UP * 84 * t * fade
		var direction := drift.normalized()
		sparks.append(point - direction * 9 * fade)
		sparks.append(point)
		tips.append(point)
		tips.append(point + direction * 2.5 * fade)
	var tint := Color("#ffe68a").lerp(Color("#ff4718"), t)
	draw_multiline(sparks, Color(tint, fade), 2.5, true)
	draw_multiline(tips, Color("#fffbc2", fade), 2.5, true)


func _spirit(b: Burst, t: float) -> void:
	for side in [-1, 1]:
		for i in 6:
			var spread := 5 + i * 2 + (12 + i * 3) * t + sin(i * 4.2 + t * 6) * 6
			var lift := i * 1.4 + (32 + cos(i * 3.7) * 17) * t + sin(t * 5 + i) * 4
			var point := b.point + Vector2(side * spread, -lift)
			var wing := Vector2(side * 3, -4).rotated(side * t * sin(i * 4.0)) * (1 - t)
			_glow(point, 10, Color("#aa82ff", (1 - t) * 0.65))
			draw_line(point - wing, point + wing, Color("#c7afff", 1 - t), 2.4, true)
			draw_circle(point, 1.6 * (1 - t), Color("#cbffff", 1 - t))
