extends Control

# The workshop can pose these portraits without spawning combat entities.
const MENU := preload("res://ui/night_menu.gd")
const ENEMY := preload("res://enemies/enemy.gd")
const CHARGER := preload("res://enemies/charger.gd")
const DRENCHER := preload("res://art/drencher.gd")
const KEEPER := preload("res://art/rainkeeper.gd")
const SNUFFER := preload("res://art/snuffer.gd")
const FORECAST := preload("res://ui/forecast_picker.gd")
const NIGHT := preload("res://game/forest_night.gd")
const ART := preload("res://turrets/turret_art.gd")
const TILE := ART.Tile

var figure: Node2D
var entry: String
var color: Color
var tinted_lock := false
var clock := 0.0
var charge := 1.0
var flash := 0.0
var aim := -PI / 6
var revealed := false:
	set(value):
		if value != revealed:
			revealed = value
			queue_redraw()


func _init(key: String, tint: Color) -> void:
	entry = key
	color = tint
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	if entry == "sunspire":
		figure = preload("res://art/sunspire.gd").new()
	elif entry == "cindercoil":
		figure = preload("res://art/cindercoil.gd").new()
		figure.set_process(false)
	elif entry == "smolder":
		figure = preload("res://ashen/smolder_art.gd").new()
		figure.portrait = true
	if figure:
		figure.hide()
		add_child(figure)


func pose(time := 0.0, loaded := 1.0, burst := 0.0, angle := -PI / 6) -> void:
	clock = time
	charge = loaded
	flash = burst
	aim = angle
	queue_redraw()


func _draw() -> void:
	if figure:
		figure.visible = revealed
	var center := size * 0.5
	if revealed and entry.begins_with("forecast."):
		var sky: int = NIGHT.Skies[entry.get_slice(".", 1)]
		var extent := Vector2(1, 0.5) * minf(size.x - 6, size.y * 1.7)
		var scene := Rect2(center - extent / 2, extent)
		FORECAST.draw_sky(self, scene, sky)
		draw_rect(scene, Color(color, 0.5), false, 1, true)
		return
	var radius := minf(size.x, size.y) * 0.42
	var ink := color if revealed or tinted_lock else MENU.NOTE
	var glow := 0.4 if revealed else (0.28 if tinted_lock else 0.08)
	draw_texture_rect(MENU.GLOW, Rect2(center - Vector2.ONE * radius * 1.5, Vector2.ONE * radius * 3), false, Color(ink, glow))
	draw_circle(center, radius, Color(ink, 0.23), false, 1, true)
	for side in [-1, 1]:
		MENU.diamond(self, center + Vector2(side * radius, 0), 5, ink)
	if not revealed:
		draw_string(ThemeDB.fallback_font, center + Vector2(-15, 10), "?", HORIZONTAL_ALIGNMENT_CENTER, 30, 28, ink)
		return
	if entry.begins_with("event."):
		draw_set_transform(center, 0, Vector2.ONE * radius / 36)
		_draw_event(NIGHT.Event[entry.get_slice(".", 1)])
		return
	match entry:
		"fissure", "shadow_strike":
			for i in 6:
				var ray := Vector2.from_angle(i * TAU / 6) * radius
				draw_polyline([center, center + ray * 0.4, center + ray.rotated(0.31) * 0.62, center + ray * 0.92], ink, 1.7, true)
			MENU.diamond(self, center, radius * 0.42, MENU.PALE)
		"furnace":
			for i in 9:
				var ray := Vector2.from_angle(i * TAU / 9) * radius
				draw_line(center + ray * 0.32, center + ray.rotated(0.25) * 0.87, ink, 3, true)
			draw_circle(center, radius * 0.46, MENU.PALE, true, -1, true)
		"other":
			MENU.diamond(self, center, radius * 0.6, ink)
		"damage":
			_tower_part(TILE.BASE)
			_tower_part(TILE.ROTOR, (charge - 1) * TAU / 6)
			_tower_part(TILE.LAMP, aim, Vector2.from_angle(aim) * (charge - 1) * 12)
		"pulse":
			_tower_part(TILE.SOCKET)
			_tower_part(TILE.RING, clock * 0.85 - flash * PI)
			_tower_part(TILE.GEM, 0, Vector2(0, lerpf(8, -8, charge)), Vector2.ONE * (0.65 + charge * 0.35 + flash * 0.45))
			_tower_part(TILE.ORBIT, -sin(clock * 2.8) * 0.46)
		"sniper":
			var recoil := Vector2.from_angle(aim) * (-7 * flash)
			_tower_part(TILE.TRIPOD)
			_tower_part(TILE.SCOPE, aim, recoil)
			_tower_part(TILE.LENS, aim, recoil)
			for side in [-1, 1]:
				var offset := Vector2(0, side * (1 + 5 * charge)).rotated(aim)
				_tower_part(TILE.SHUTTER, aim, recoil + offset, Vector2(1, -side))
		"ember":
			_tower_part(TILE.FEET)
			var flame := 0.3 + charge * (0.7 + sin(clock * 11) * 0.09)
			_tower_part(TILE.FLAME, sin(clock * 7) * 0.12, Vector2.ZERO, Vector2(1, flame))
			_tower_part(TILE.BOWL)
			for side in [-1, 1]:
				_tower_part(TILE.HANDLE, side * (charge - 1) * 0.64, Vector2.ZERO, Vector2(side, 1))
		"eclipse":
			const EYE := preload("res://art/eclipse.gd")
			var gaze := Vector2.from_angle(aim) * charge if clock > 0 else Vector2.ZERO
			EYE.draw_eye(self, center, radius / 22.0, clock, charge * 0.8, charge, flash, gaze)
		"stormglass":
			_tower_part(TILE.SOCKET)
			draw_set_transform(center, 0, Vector2.ONE * radius / 22)
			const STORM := preload("res://art/stormglass.gd")
			STORM.draw_glass(self, clock, charge * 0.85, flash)
			draw_set_transform(center, 0, Vector2.ONE * radius / 28 * (0.15 + 0.85 * charge))
			STORM.crystal(self)
		"tidecaller":
			_tower_part(TILE.SOCKET)
			_tower_part(TILE.RING, clock * 0.85)
			_tower_part(TILE.ORBIT, -clock * 0.62)
			_part(DRENCHER.ATLAS, DRENCHER.region(DRENCHER.Tile.BREAKER), Vector2.ZERO, Vector2.ONE * (46 + 34 * charge))
			var pearl := Vector2(0, lerpf(10, -9, charge) + sin(clock * 3.6))
			_part(DRENCHER.ATLAS, DRENCHER.region(DRENCHER.Tile.HEART), pearl, Vector2.ONE * (94 + 52 * charge + 30 * flash))
		"sunspire":
			if figure:
				figure.position = center
				figure.scale = Vector2.ONE * radius / 21
				figure.pose(clock, charge, 0.75)
		"cindercoil", "smolder":
			if figure:
				figure.position = center
				figure.scale = Vector2.ONE * radius / (29 if entry == "cindercoil" else 76)
				if entry == "cindercoil":
					figure.sleeping(charge)
		"cinder", "burrower":
			var texture := preload("res://ashen/cinder.svg") if entry == "cinder" else preload("res://ashen/burrower.svg")
			_part(texture, Rect2(Vector2.ZERO, texture.get_size()), Vector2.ZERO, Vector2(100, 82), PI / 2)
		"giant":
			const GIANT := preload("res://ashen/giant.gd")
			_part(GIANT.ATLAS, Rect2(320, 0, 320, 320), Vector2(0, 12), Vector2(85, 85))
			for side in [-1, 1]:
				_part(GIANT.ATLAS, Rect2(640, 0, 320, 320), Vector2(side * 28, -3), Vector2(-65 * side, 65))
			_part(GIANT.ATLAS, Rect2(640, 320, 320, 320), Vector2(0, -15), Vector2(92, 92))
		"pursuer":
			_part(ENEMY.PURSUER_ATLAS, ENEMY.BODY_REGIONS[2], Vector2.ZERO, Vector2(96, 84), PI / 2)
		"charger":
			for side in [-1, 1]:
				_part(ENEMY.PURSUER_ATLAS, CHARGER.WING, Vector2(21 * side, -5), Vector2(54, 43 * side), PI / 2 + side * 0.45)
			_part(ENEMY.PURSUER_ATLAS, CHARGER.CARAPACE, Vector2.ZERO, Vector2(96, 90), PI / 2)
		"drencher":
			for side in [-1, 1]:
				_part(DRENCHER.ATLAS, DRENCHER.region(DRENCHER.Tile.ARM), Vector2(side * 22, -1), Vector2(-84 * side, 95), side * 0.18)
			_part(DRENCHER.ATLAS, DRENCHER.region(DRENCHER.Tile.BREAKER), Vector2(0, -2), Vector2(97, 95))
			_part(DRENCHER.ATLAS, DRENCHER.region(DRENCHER.Tile.EYES), Vector2(0, 7), Vector2(91, 87))
		"rainkeeper":
			for side in [-1, 1]:
				_part(KEEPER.ATLAS, KEEPER.SLEEVE, Vector2(14 * side, -6), Vector2(-81 * side, 85), side * 0.16)
			_part(KEEPER.ATLAS, KEEPER.HOOD)
			_part(KEEPER.ATLAS, KEEPER.EYES)
			_part(KEEPER.ATLAS, KEEPER.CROWN, Vector2(0, -20), Vector2(88, 88))
		"snuffer":
			for i in 6:
				_part(SNUFFER.ATLAS, SNUFFER.ARC, Vector2.ZERO, Vector2(96, 96), i * TAU / 6, SNUFFER.VIOLET)
			_part(SNUFFER.ATLAS, SNUFFER.CORE)
			for side in [-1, 1]:
				_part(SNUFFER.ATLAS, SNUFFER.SHELL, Vector2.ZERO, Vector2(-96 * side, 96))
			_part(SNUFFER.ATLAS, SNUFFER.EYE, Vector2.ZERO, Vector2(96, 96), 0, color)
			_part(SNUFFER.ATLAS, SNUFFER.PUPIL, Vector2.ZERO, Vector2(96, 76))


func _tower_part(index: int, angle := 0.0, offset := Vector2.ZERO, stretch := Vector2.ONE) -> void:
	var tile := ART.PARTS.get_size() / Vector2(4, 5)
	var source := Rect2(Vector2(index % 4, index / 4) * tile, tile)
	_part(ART.PARTS, source, offset, stretch * 115, angle)


func _draw_event(kind: NIGHT.Event) -> void:
	match kind:
		NIGHT.Event.SWARM:
			for i in 17:
				var point := Vector2.from_angle(i * 2.4) * (6 + i * 1.3)
				draw_texture_rect(MENU.GLOW, Rect2(point - Vector2(10, 10), Vector2(20, 20)), false, color)
				draw_circle(point, 1.8 if i % 3 else 2.7, MENU.PALE, true, -1, true)
		NIGHT.Event.STAR:
			var star := Vector2(-9, 8)
			for i in 3:
				var start := star + Vector2(i * 6, (i - 2) * 6)
				draw_line(start, Vector2(13 + i * 5, -23 + i * 5), color, 3 if i == 1 else 1.3, true)
			for i in 4:
				var v := Vector2.from_angle(i * PI / 2)
				draw_colored_polygon(PackedVector2Array([star + v * 16, star + v.orthogonal() * 5, star - v.orthogonal() * 5]), MENU.PALE)
		NIGHT.Event.SPIRIT:
			for side in [-1, 1]:
				var wing := Vector2(side * 12, -8)
				draw_line(Vector2(0, 6), wing, color, 12, true)
				draw_circle(wing, 6, color, true, -1, true)
			draw_circle(Vector2(0, 6), 8, Color.WHITE, true, -1, true)
			draw_arc(Vector2.ZERO, 26, -PI/2, TAU - PI/2, 60, color, 2, true)
		NIGHT.Event.ECLIPSE:
			draw_circle(Vector2.ZERO, 22, color, true, -1, true)
			draw_circle(Vector2(4, -2), 21, Color("#0c0d23"), true, -1, true)
			MENU.diamond(self, Vector2(-16, 16), 7, Color.WHITE)
		NIGHT.Event.BLOOD:
			draw_circle(Vector2.ZERO, 22, Color("#c52b3c"), true, -1, true)
			draw_circle(Vector2(-3, 3), 18, Color("#88142b"), true, -1, true)
			draw_arc(Vector2.ZERO, 22, -PI, 0.6, 42, color, 2, true)
			for i in 3:
				MENU.diamond(self, Vector2((i - 1) * 10, 19 if i == 1 else 15), 9, color)


func _part(atlas: Texture2D, source: Rect2, offset := Vector2.ZERO, extent := Vector2(96, 96), angle := 0.0, tint := Color.WHITE) -> void:
	var factor := minf(size.x, size.y) / 124.0
	draw_set_transform(size * 0.5 + offset * factor, angle, extent.sign() * factor)
	draw_texture_rect_region(atlas, Rect2(-extent.abs() * 0.5, extent.abs()), source, tint)
