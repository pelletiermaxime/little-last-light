extends Node2D
## Presentation only. All poses use the owner's clocks, including boost and pause.

const PARTS := preload("res://art/turret_parts.svg")
const WATER := preload("res://art/drencher.gd")
enum Tile { BASE, ROTOR, LAMP, GLOW, SOCKET, RING, GEM, ORBIT, TRIPOD, SCOPE, LENS, SHUTTER,
	FEET, FLAME, BOWL, HANDLE, SPIRIT, WING, INLAY, STAR }

@onready var turret := get_parent()
@onready var display := get_node("/root/DisplaySettings")
var head: Node2D
var core: Sprite2D
var left: Sprite2D
var right: Sprite2D
var glow: Sprite2D
var star: Sprite2D
var trim: Sprite2D
var boost_marker: Node2D
var boost_phase := 0.0
var motion := false
var reduced := false
var clock := 0.0
var direction := -PI / 6.0


func _part(tile: Tile, parent: Node2D = self) -> Sprite2D:
	var part := Sprite2D.new()
	part.texture = PARTS
	part.hframes = 4
	part.vframes = 5
	part.frame = tile
	part.scale = Vector2.ONE * 0.25
	parent.add_child(part)
	return part


func _ready() -> void:
	glow = _part(Tile.GLOW)
	match turret.turret_type:
		"damage":
			_part(Tile.BASE)
			core = _part(Tile.ROTOR)
			head = _part(Tile.LAMP)
			glow.modulate = Color("#ffb23a")
		"pulse":
			_part(Tile.SOCKET)
			left = _part(Tile.RING)
			core = _part(Tile.GEM)
			right = _part(Tile.ORBIT)
			glow.modulate = Color("#41ffcb")
		"sniper":
			_part(Tile.TRIPOD)
			head = Node2D.new()
			add_child(head)
			_part(Tile.SCOPE, head)
			core = _part(Tile.LENS, head)
			left = _part(Tile.SHUTTER, head)
			right = _part(Tile.SHUTTER, head)
			right.flip_v = true
			glow.modulate = Color("#75caff")
		"ember":
			_part(Tile.FEET)
			core = _part(Tile.FLAME)
			_part(Tile.BOWL)
			left = _part(Tile.HANDLE)
			left.flip_h = true
			right = _part(Tile.HANDLE)
			glow.modulate = Color("#ff6728")
		"tidecaller":
			_part(Tile.SOCKET)
			left = _part(Tile.RING)
			right = _part(Tile.ORBIT)
			var crest := Sprite2D.new()
			crest.texture = WATER.ATLAS
			crest.region_enabled = true
			crest.region_rect = WATER.region(WATER.Tile.BREAKER)
			crest.scale = Vector2.ONE * 0.09
			var water := ShaderMaterial.new()
			water.shader = preload("res://art/drencher.gdshader")
			crest.material = water
			add_child(crest)
			head = crest
			core = Sprite2D.new()
			core.texture = WATER.ATLAS
			core.region_enabled = true
			core.region_rect = WATER.region(WATER.Tile.HEART)
			add_child(core)
			glow.modulate = Color("#56ffe8")
		"sentinel":
			left = _part(Tile.WING)
			left.flip_h = true
			right = _part(Tile.WING)
			core = _part(Tile.SPIRIT)
			glow.modulate = Color("#9872ff")
	if turret.turret_type != "sentinel":
		trim = _part(Tile.INLAY)
	star = _part(Tile.STAR)
	boost_marker = Node2D.new()
	boost_marker.name = "BoostMarker"
	boost_marker.hide()
	boost_marker.draw.connect(_draw_boost_marker)
	add_child(boost_marker)
	reset()


func _draw_boost_marker() -> void:
	# Cache the ring separately from the moving link and firing animation.
	var ink := Color("#211328")
	var gold := Color("#ffbf38")
	for i in 4:
		var angle := i * PI / 2.0
		boost_marker.draw_arc(Vector2.ZERO, 23, angle + 0.10, angle + PI / 2.0 - 0.10, 16, ink, 5, true)
		boost_marker.draw_arc(Vector2.ZERO, 23, angle + 0.13, angle + PI / 2.0 - 0.13, 16, gold, 2.8, true)


func reset() -> void:
	clock = 0.0
	direction = -PI / 6.0
	refresh()


func refresh() -> void:
	reduced = display.reduce_effects
	motion = not reduced and display.quality != display.Quality.LOW
	glow.visible = motion and display.quality == display.Quality.HIGH
	if trim:
		var rank: int = turret.visual_level
		trim.visible = rank > 0
		trim.scale = Vector2(0.14 + 0.022 * rank, 0.25)
		trim.modulate = Color("#c88c6d").lerp(Color.WHITE, rank / 5.0)
	advance(0.0)


func advance(delta: float) -> void:
	if boost_marker.visible != turret.boosted:
		boost_marker.visible = turret.boosted
		boost_phase = 0.0
	if turret.boosted and motion:
		boost_phase = fmod(boost_phase + delta * 1.5, 1.0)
	# Leave idle lamps cached once the final frame of recoil has settled.
	if delta > 0 and turret.turret_type == "damage" and turret.shot_time <= 0 and not star.visible:
		return
	if motion:
		clock += delta
	var flash: float = 0.0 if reduced else clampf(turret.shot_time / turret.SHOT_DURATION, 0.0, 1.0)
	var shine := flash
	var tip := Vector2.ZERO
	match turret.turret_type:
		"damage":
			if turret.shot_time > 0:
				direction = turret.to_local(turret.shot_endpoint).angle()
			var recoil := sin(PI * sqrt(1.0 - flash)) if motion and flash > 0 else 0.0
			head.rotation = direction
			head.position = Vector2.from_angle(direction) * (-4.0 * recoil)
			core.rotation = -flash * TAU / 6.0 if motion else 0.0
			tip = head.position + Vector2.from_angle(direction) * 18.0
		"pulse":
			shine = 0.0 if reduced else turret.shot_time / turret.FLASH_DURATION
			var bob := sin(clock * 2.8) if motion else 0.0
			core.position.y = -4.0 + bob * 1.6
			core.scale = Vector2.ONE * (0.25 + (0.065 * shine if motion else 0.0))
			left.rotation = clock * (0.85 + turret.visual_level * 0.09) - shine * PI if motion else 0.0
			left.position.y = -2.0
			right.rotation = -bob * 0.46
			right.position.y = -2.0 + bob
			tip = core.position
		"sniper":
			var charge := clampf(1.0 - turret.cooldown / turret.fire_interval, 0.0, 1.0)
			if turret.cooldown <= turret.IDLE_SEARCH_INTERVAL:
				charge = 1.0
			head.rotation = turret.aim_angle
			var axis := Vector2.from_angle(head.rotation)
			head.position = -axis * 3.0 * flash if motion else Vector2.ZERO
			left.position.y = -0.6 - 3.4 * charge if motion else -3.0
			right.position.y = -left.position.y
			core.modulate = Color("#243755").lerp(Color.WHITE, maxf(charge, flash))
			tip = head.position + axis * 16.0
		"ember":
			var lift: float = turret.pending_time / turret.flight_time
			shine = lift * lift if not reduced else 0.0
			var flicker := sin(clock * 11.0) * 0.07 + sin(clock * 18.0) * 0.04
			core.scale.y = 0.25 * (1.0 + flicker - lift * 0.64) if motion else 0.25
			core.rotation = sin(clock * 7.0) * 0.12 if motion else 0.0
			left.rotation = shine * 0.64 if motion else 0.0
			right.rotation = -left.rotation
			tip = Vector2(0, -9)
		"tidecaller":
			var swell := 1.0 - clampf(turret.cooldown / turret.fire_interval, 0, 1)
			var bob := sin(clock * 3.6) if motion else 0.0
			left.rotation = clock * 0.85
			right.rotation = -clock * 0.62
			head.material.set_shader_parameter("animated", motion)
			head.material.set_shader_parameter("flow", clock)
			head.material.set_shader_parameter("impact", flash)
			head.scale = Vector2.ONE * (0.082 + swell * 0.017)
			core.position.y = -3.0 + bob * 1.5 - swell * 2.0
			core.scale = Vector2.ONE * (0.153 + 0.033 * flash)
			core.modulate = Color(1.1, 1.4, 1.3)
			tip = core.position
		"sentinel":
			var fade := clampf(turret.remaining / 2.0, 0.0, 1.0) if motion else 1.0
			var wing := sin(clock * 4.0) * 0.16 + flash * 0.42 if motion else 0.0
			left.rotation = wing
			right.rotation = -wing
			core.position.y = sin(clock * 3.0) * 1.8 if motion else 0.0
			left.position = Vector2(-6, -8) * (1.0 - fade)
			right.position = Vector2(6, -8) * (1.0 - fade)
			modulate.a = sqrt(fade)
			left.modulate.a = modulate.a
			right.modulate.a = modulate.a
	glow.modulate.a = 0.36 + 0.4 * shine
	glow.scale = Vector2.ONE * (0.33 + 0.12 * shine)
	star.visible = shine > 0.0
	if star.visible:
		star.position = tip
		star.scale = Vector2.ONE * (0.12 + 0.16 * shine)
		star.modulate.a = shine
