extends Control
## Static portraits use the same painted layers as the moving creatures.
const MENU := preload("res://ui/night_menu.gd")
const TOWER := preload("res://turrets/turret_art.gd")
const DRENCHER := preload("res://art/drencher.gd")
const KEEPER := preload("res://art/rainkeeper.gd")
const SNUFFER := preload("res://art/snuffer.gd")

var achievement: String
var earned := false


func _init(id: String) -> void:
	achievement = id
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(60, 60)


func _draw() -> void:
	var center := size / 2
	var edge := MENU.GOLD if earned else Color("#52708b")
	draw_circle(center, 26, Color("#050f20"), true, -1, true)
	draw_circle(center, 26, edge, false, 1.4, true)
	draw_texture_rect(MENU.GLOW, Rect2(center - Vector2.ONE * 36, Vector2.ONE * 72), false, Color(edge, 0.24))
	MENU.diamond(self, center + Vector2.DOWN * 26, 4, edge)
	match achievement:
		"first_tower":
			for part in [TOWER.Tile.BASE, TOWER.Tile.ROTOR, TOWER.Tile.LAMP]:
				_paint(TOWER.PARTS, Rect2(part * 192, 0, 192, 192), 48)
		"defeat_drencher":
			_paint(DRENCHER.ATLAS, DRENCHER.region(DRENCHER.Tile.BREAKER), 60)
			_paint(DRENCHER.ATLAS, DRENCHER.region(DRENCHER.Tile.EYES), 55, 4)
		"defeat_rainkeeper":
			_paint(KEEPER.ATLAS, KEEPER.HOOD, 50, 5)
			_paint(KEEPER.ATLAS, KEEPER.EYES, 50, 5)
			_paint(KEEPER.ATLAS, KEEPER.CROWN, 46, -6)
		"defeat_snuffer":
			_paint(SNUFFER.ATLAS, SNUFFER.CORE, 53)
			_paint(SNUFFER.ATLAS, SNUFFER.SHELL, 53)
			_paint(SNUFFER.ATLAS, SNUFFER.SHELL, 53, 0, true)
			_paint(SNUFFER.ATLAS, SNUFFER.EYE, 53)
			_paint(SNUFFER.ATLAS, SNUFFER.PUPIL, 53)


func _paint(texture: Texture2D, tile: Rect2, diameter: float, y := 0.0, mirror := false) -> void:
	draw_set_transform(size / 2 + Vector2.DOWN * y, 0, Vector2(-1 if mirror else 1, 1))
	var bounds := Rect2(Vector2.ONE * (-diameter / 2), Vector2.ONE * diameter)
	draw_texture_rect_region(texture, bounds, tile, Color.WHITE if earned else Color("#b6c9e8"))
