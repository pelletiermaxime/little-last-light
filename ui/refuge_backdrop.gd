extends TextureRect
const MENU := preload("res://ui/night_menu.gd")
const PAINTING := preload("res://art/refuge.png")
const ART := preload("res://art/refuge.gdshader")
const COLUMN := 424.0
var art := ShaderMaterial.new()
var clock := 0.0
var origin := Vector2.ZERO
var scale_factor := 1.0
var home := false
var narrow := false
var title := FontVariation.new()
var small := FontVariation.new()
var lettering := Control.new()
var seals: Array = []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	expand_mode = EXPAND_IGNORE_SIZE
	texture = PAINTING
	art.shader = ART
	material = art
	title.base_font = MENU.serif()
	title.spacing_glyph = 2
	small.base_font = title.base_font
	small.spacing_glyph = 9
	lettering.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(lettering)
	lettering.draw.connect(_paint_home)
	visibility_changed.connect(_sync_motion)
	get_node("/root/DisplaySettings").changed.connect(_sync_motion)
	_sync_motion()


func _sync_motion() -> void:
	set_process(home and not narrow and is_visible_in_tree() and not get_node("/root/DisplaySettings").reduce_effects)


func _process(delta: float) -> void:
	clock += delta
	lettering.queue_redraw()


func configure(is_home: bool, victory := false, defeat := false) -> void:
	home = is_home
	lettering.visible = home
	art.set_shader_parameter("dawn", victory)
	art.set_shader_parameter("extinguished", defeat)
	_sync_motion()


func is_narrow(bounds: Vector2) -> bool:
	return bounds.x < 940.0 or bounds.x < bounds.y * 1.2


func arrange(viewport_size: Vector2, card: Control) -> void:
	size = viewport_size
	narrow = is_narrow(size)
	_sync_motion()
	if not narrow:
		card.position.x = round(size.x * 0.75 - card.size.x * card.scale.x / 2.0)
	var area := card.get_global_rect()
	scale_factor = minf(size.x * 0.59 / 668.0, size.y / 648.0)
	if narrow:
		scale_factor = maxf(size.x, size.y) / 668.0
	origin = Vector2(size.x * (0.5 if narrow else 0.264), size.y * 0.5) - Vector2(334, 324) * scale_factor
	art.set_shader_parameter("viewport_size", size)
	art.set_shader_parameter("menu_center", area.get_center().x)
	art.set_shader_parameter("menu_width", area.size.x)
	art.set_shader_parameter("painting_origin", origin)
	art.set_shader_parameter("painting_size", 668.0 * scale_factor)
	art.set_shader_parameter("narrow", narrow)
	lettering.queue_redraw()


func _letter(font: Font, line: String, y: int, px: int, color: Color) -> void:
	var point := Vector2(334 - font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x / 2, y)
	lettering.draw_string_outline(font, point + Vector2.DOWN * 3, line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color("#02071380"))
	lettering.draw_string(font, point + Vector2.DOWN * 2, line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("#71462b"))
	lettering.draw_string(font, point, line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _paint_home() -> void:
	if narrow:
		return
	var version := "v" + str(ProjectSettings.get_setting("application/config/version"))
	lettering.draw_string(ThemeDB.fallback_font, size - Vector2(115, 20), version, HORIZONTAL_ALIGNMENT_RIGHT, 90, 13, Color("#8ba0b5"))
	lettering.draw_set_transform(origin, 0.0, Vector2.ONE * scale_factor)
	lettering.draw_texture_rect(MENU.GLOW, Rect2(140, 240, 388, 362), false, Color(1, 0.55, 0.1, 0.16 + 0.04 * sin(clock * 3.0)))
	for i in 36:
		var age := fmod(i * 0.3891 + clock * (0.06 + 0.02 * sin(i)), 1.0)
		var pt := Vector2(334 + 232 * sin(i * 1.89) + 14 * sin(clock * 0.84 + i), 501 - 289 * age)
		var opacity := (0.65 + 0.3 * sin(clock * 3 + i)) * sin(age * PI)
		lettering.draw_texture_rect(MENU.GLOW, Rect2(pt - Vector2.ONE * 9, Vector2.ONE * 18), false, Color(1, 0.52, 0.07, opacity * 0.72))
		lettering.draw_circle(pt, 1.25 + 0.45 * sin(i), Color(1, 0.85, 0.4, opacity), true, -1, true)
	_letter(small, "LITTLE", 92, 24, MENU.GOLD)
	_letter(title, "LAST LIGHT", 154, 62, Color("#ffe8ac"))
	for s in [-1, 1]:
		lettering.draw_line(Vector2(334 + s * 91, 83), Vector2(334 + s * 145, 83), Color("#ce9f5bba"), 1, true)
		MENU.diamond(lettering, Vector2(334 + s * 86, 83), 4, MENU.GOLD)
		lettering.draw_line(Vector2(334 + s * 16, 183), Vector2(334 + s * 115, 183), Color("#ce9f5bba"), 1, true)
		MENU.diamond(lettering, Vector2(334 + s * 121, 183), 3, MENU.GOLD)
	MENU.diamond(lettering, Vector2(334,183), 11, MENU.GOLD)
	lettering.draw_line(Vector2(324, 183), Vector2(344, 183), MENU.GOLD, 1.4, true)
	for i in seals.size():
		var p := Vector2(334 + 48 * (i - (seals.size() - 1) * 0.5), 218)
		var tint: Color = MENU.FOREST_COLORS[seals[i]]
		lettering.draw_texture_rect(MENU.GLOW, Rect2(p - Vector2.ONE * 35, Vector2.ONE * 70), false, Color(tint, 0.5))
		MENU.seal(lettering, p, tint)
