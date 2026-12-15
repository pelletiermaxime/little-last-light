extends Control

# Compose still portraits from the combat atlases without spawning live enemies.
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

var entry: String
var color: Color
var tinted_lock := false
var trim_tier := 0:
	set(value):
		if trim_tier != value:
			trim_tier = value
			queue_redraw()
var revealed := false:
	set(value):
		if value != revealed:
			revealed = value
			queue_redraw()


func _init(key: String, tint: Color) -> void:
	entry = key
	color = tint
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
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
		"damage":
			_tower_part(TILE.BASE)
			_tower_part(TILE.ROTOR)
			_draw_trim()
			_tower_part(TILE.LAMP, -PI / 6)
		"pulse":
			_tower_part(TILE.SOCKET)
			_tower_part(TILE.RING)
			_tower_part(TILE.GEM, 0, Vector2(0, -8))
			_tower_part(TILE.ORBIT)
		"sniper":
			_tower_part(TILE.TRIPOD)
			_draw_trim(PI / 3)
			_tower_part(TILE.SCOPE, -PI / 6)
			_tower_part(TILE.LENS, -PI / 6)
			for side in [-1, 1]:
				_tower_part(TILE.SHUTTER, -PI / 6, Vector2(0, side * 6).rotated(-PI / 6), Vector2(1, -side))
		"ember":
			_tower_part(TILE.FEET)
			_tower_part(TILE.FLAME)
			_tower_part(TILE.BOWL)
			for side in [-1, 1]:
				_tower_part(TILE.HANDLE, 0, Vector2.ZERO, Vector2(side, 1))
		"stormglass":
			_tower_part(TILE.SOCKET)
			draw_set_transform(center, 0, Vector2.ONE * radius / 22)
			const STORM := preload("res://art/stormglass.gd")
			STORM.draw_glass(self, 0, 0.65, 0.0)
			draw_set_transform(center, 0, Vector2.ONE * radius / 28)
			STORM.crystal(self)
			draw_set_transform(center, 0, Vector2.ONE * radius / 22)
		"tidecaller":
			_tower_part(TILE.SOCKET)
			_tower_part(TILE.RING)
			_tower_part(TILE.ORBIT)
			_part(DRENCHER.ATLAS, DRENCHER.region(DRENCHER.Tile.BREAKER), Vector2.ZERO, Vector2(80, 80))
			_part(DRENCHER.ATLAS, DRENCHER.region(DRENCHER.Tile.HEART), Vector2(0, -9), Vector2(146, 146))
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
	if entry not in ["damage", "sniper"]:
		_draw_trim()


func _draw_trim(angle := 0.0) -> void:
	if trim_tier > 0:
		var width := ART.TRIM.get_width() / 4
		var extent := Vector2(97 if entry == "sniper" else 115, 115)
		_part(ART.TRIM, Rect2((trim_tier - 1) * width, 0, width, width), Vector2.ZERO, extent, angle)


func _tower_part(index: int, angle := 0.0, offset := Vector2.ZERO, flip := Vector2.ONE) -> void:
	var tile := ART.PARTS.get_size() / Vector2(4, 5)
	var source := Rect2(Vector2(index % 4, index / 4) * tile, tile)
	_part(ART.PARTS, source, offset, flip * 115, angle)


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
