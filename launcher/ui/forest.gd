extends Control

const FOREST := preload("res://forest.png")
const LIGHT := preload("res://glow.svg")
const GOLD := Color("#f7c573")
var title := FontVariation.new()
var small := FontVariation.new()
var time := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Georgia", "Liberation Serif", "Times New Roman", "DejaVu Serif"])
	title.base_font = serif
	title.spacing_glyph = 2
	small.base_font = serif
	small.spacing_glyph = 10


func _process(delta: float) -> void:
	time += delta
	queue_redraw()


func _diamond(p: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p + Vector2.UP*r, p + Vector2.RIGHT*r*0.61,
		p + Vector2.DOWN*r, p + Vector2.LEFT*r*0.61]), color)


func _lettering(font: Font, line: String, y: float, px: int, color: Color) -> void:
	var p := Vector2(320 - font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2, y)
	draw_string_outline(font, p + Vector2.DOWN*3, line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color("#03091799"))
	draw_string(font, p + Vector2.DOWN*2, line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("#71462b"))
	draw_string(font, p, line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _draw() -> void:
	draw_texture_rect(FOREST, Rect2(-26, 0, 692, 692), false)
	draw_texture_rect(LIGHT, Rect2(142, 270, 356, 342), false, Color(1, 0.61, 0.13, 0.17 + 0.05*sin(time*3.2)))
	for i in 38:
		var a := fmod(i*0.3891 + time*(0.06 + 0.02*sin(i)), 1.0)
		var pt := Vector2(320 + 255*sin(i*1.89) + 16*sin(time*0.84+i), 517 - 303*a)
		var opacity := (0.6+0.3*sin(time*3+i))*sin(a*PI)
		draw_texture_rect(LIGHT, Rect2(pt - Vector2.ONE*9, Vector2.ONE*18), false, Color(1, 0.51, 0.06, opacity*0.65))
		draw_circle(pt, 1.3+0.6*sin(i), Color(1, 0.86, 0.42, opacity), true, -1, true)
	_lettering(small, "LITTLE", 97, 26, GOLD)
	_lettering(title, "LAST LIGHT", 165, 68, Color("#ffe8ac"))
	if ProjectSettings.get_setting("application/config/name").ends_with(" Alpha Launcher"):
		_lettering(small, "PRIVATE ALPHA", 237, 15, Color("#bce5ff"))
	for side in [-1, 1]:
		draw_line(Vector2(320+side*98,86), Vector2(320+side*156,86), Color("#dea85bad"), 1, true)
		_diamond(Vector2(320+side*93,86), 5, GOLD)
		draw_line(Vector2(320+side*17,194), Vector2(320+side*119,194), Color("#dea85b91"), 1, true)
		_diamond(Vector2(320+side*127,194), 3, GOLD)
	_diamond(Vector2(320,194), 12, GOLD)
	draw_line(Vector2(309,194),Vector2(331,194),GOLD,1.5,true)
	draw_rect(Rect2(640,0,490,692), Color("#0c1825"))
	draw_texture_rect(LIGHT,Rect2(440,-390,780,880),false,Color("#24577e35"))
	draw_line(Vector2(640,0),Vector2(640,692),Color("#926c3c"),1)
	for y in [34,658]:
		_diamond(Vector2(640,y), 9, Color("#eab767"))
		_diamond(Vector2(640,y), 5, Color("#16202e"))
