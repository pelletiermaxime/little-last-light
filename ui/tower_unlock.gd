extends Node2D

const WATER = preload("res://art/drencher.gd")
const KEEPER = preload("res://art/rainkeeper.gd")
var kind: String
var tint := Color("#99fff3")
const MENU = preload("res://ui/night_menu.gd")
var game: Node2D
var origin: Vector2
var age := 0.0
var title := MENU.serif()
var arrived := false
var relic: Node2D


func begin(scene: Node2D, tower: String, point: Vector2) -> void:
	game = scene
	kind = tower
	if kind == "stormglass":
		tint = Color("#afceff")
	elif kind in ["sunspire", "cindercoil"]:
		tint = Color("#ffdb77") if kind == "sunspire" else Color("#ffac64")
		relic = preload("res://art/sunspire.gd").new() if kind == "sunspire" else preload("res://art/cindercoil.gd").new()
		relic.position = point
		relic.scale = Vector2.ONE * (1.2 if kind == "sunspire" else 0.82)
		add_child(relic)
		if kind == "sunspire":
			relic.pose(0, 1, 1)
		else:
			relic.sleeping(1.0)
		relic.visible = not get_node("/root/DisplaySettings").reduce_effects
	origin = point
	name = kind.capitalize() + "Unlock"
	z_index = 8


func _process(delta: float) -> void:
	age += delta
	if game.phase != game.Phase.RUNNING or kind not in game.earned_towers or age > 6.5:
		queue_free()
		return
	if relic and relic.visible:
		relic.position = _point(smoothstep(0.35, 2.2, age))
		relic.visible = age < 2.2
		if kind == "sunspire":
			relic.pose(age, 1, 1)
	if not arrived and age >= 2.2:
		arrived = true
		get_node("/root/GameAudio").play(&"upgrade" if kind == "sunspire" else (&"coil_rumble" if relic else &"drip"), game.lantern.position)
	queue_redraw()


func _point(t: float) -> Vector2:
	return origin.lerp(game.lantern.position, t) + Vector2.UP * sin(PI * t) * minf(origin.y, 92.0)


func _draw() -> void:
	var t := smoothstep(0.35, 2.2, age)
	var reduced: bool = get_node("/root/DisplaySettings").reduce_effects
	if not reduced and age < 2.2:
		for i in 10:
			var p := _point(maxf(0, t - i * 0.019))
			draw_circle(p, 4.0 - i * 0.34, Color(tint, 0.62 - i * 0.06))
		var point := _point(t)
		var rect := Rect2(point - Vector2.ONE * 40, Vector2.ONE * 80)
		if kind == "stormglass":
			draw_texture_rect_region(KEEPER.ATLAS, rect, KEEPER.CROWN)
		elif not relic:
			draw_texture_rect_region(WATER.ATLAS, rect, WATER.region(WATER.Tile.HEART))
	if age < 2.2:
		return
	var alpha := smoothstep(2.2, 2.7, age) * (1.0 - smoothstep(5.6, 6.5, age))
	var width := minf(316, get_viewport_rect().size.x - 20)
	var center := get_viewport_rect().size.x * 0.5
	var pos := Vector2(center, game.get_node("GameHUD").timer_group.position.y + 120)
	draw_set_transform(pos, 0)
	var panel := MENU.box(Color("#071d2b", 0.87 * alpha), Color(tint, 0.65 * alpha))
	draw_style_box(panel, Rect2(-width/2, -29, width, 64))
	for side in [-1,1]:
		MENU.diamond(self, Vector2(side * 92, -8), 4, Color(MENU.GOLD, alpha))
	draw_string(title, Vector2(-width/2, 0), kind.capitalize(), HORIZONTAL_ALIGNMENT_CENTER, width, 26, Color(tint, alpha))
	draw_string(ThemeDB.fallback_font, Vector2(-width/2, 23), "Tower unlocked at the refuge", HORIZONTAL_ALIGNMENT_CENTER, width, 14, Color(MENU.PALE, alpha))
