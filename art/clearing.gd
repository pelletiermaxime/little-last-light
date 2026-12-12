extends Node2D

# The edge artwork is scenery. Arena bounds and enemy spawns still use the full viewport.
const FOREST := preload("res://art/clearing.png")
const HAZE := preload("res://art/glow.svg")
@onready var display := get_node("/root/DisplaySettings")
var time := 0.0
var banks: Array[Sprite2D] = []


func _ready() -> void:
	z_index = -10
	for i in range(6):
		var bank := Sprite2D.new()
		bank.texture = HAZE
		bank.modulate = Color(0.50, 0.72, 0.94, 0.095)
		bank.rotation = 0.09 * sin(i * 4.0)
		add_child(bank)
		banks.append(bank)
	get_viewport().size_changed.connect(_refresh)
	display.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var count: int = 0 if display.reduce_effects else [0, 3, 6][display.quality]
	for i in banks.size():
		banks[i].visible = i < count
		banks[i].scale = get_viewport_rect().size * Vector2(0.84, 0.16 + 0.05 * cos(i)) / HAZE.get_size()
	set_process(count > 0)
	_process(0)
	queue_redraw()


func _process(delta: float) -> void:
	time += delta
	var size := get_viewport_rect().size
	for i in banks.size():
		if banks[i].visible:
			var drift := sin(time * 0.072 + i * 2.3)
			var height := fmod(i * 0.38 + 0.12, 1.0)
			banks[i].position = size * Vector2(0.5 + 0.44 * drift, height + 0.03 * sin(time * 0.13 + i))


func _draw() -> void:
	var size := get_viewport_rect().size
	# Turn the clearing on portrait displays to preserve the framing around the playfield.
	if size.y > size.x:
		draw_set_transform(Vector2(size.x, 0), PI / 2)
		size = Vector2(size.y, size.x)
	# Cover the edges during the two-pixel impact kick.
	draw_texture_rect(FOREST, Rect2(Vector2.ZERO, size).grow(3), false, Color(0.81, 0.86, 0.92))
