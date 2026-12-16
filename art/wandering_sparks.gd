extends Sprite2D
## One sprite per tower. Each frame packs the four tiers next to each other.
const ATLAS := preload("res://art/wandering_sparks.png")
const EDGES := [0, 22, 55, 99, 153]
const FPS := 30
const FRAMES := 240
const SCALE := 3.0
static var blend: CanvasItemMaterial

var tier := 0:
	set(value):
		if tier == value:
			return
		tier = value
		visible = tier > 0
		if visible:
			_show_frame()

var frame_index := 0
var elapsed := 0.0
var align_left: bool
@onready var display := get_node("/root/DisplaySettings")


func _init(left := false) -> void:
	align_left = left
	if not blend:
		blend = CanvasItemMaterial.new()
		blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	material = blend
	texture = ATLAS
	region_enabled = true
	scale = Vector2.ONE / SCALE
	# Keep tower timing independent without drawing from the gameplay RNG.
	frame_index = posmod(hash(get_instance_id()), FRAMES)
	hide()


func _ready() -> void:
	visibility_changed.connect(_sync)
	display.changed.connect(_sync)
	_sync()


func _sync() -> void:
	set_process(is_visible_in_tree() and not display.reduce_effects and display.quality != display.Quality.LOW)


func _process(delta: float) -> void:
	elapsed += delta * FPS
	var steps := floori(elapsed)
	if steps > 0:
		elapsed -= steps
		frame_index = (frame_index + steps) % FRAMES
		_show_frame()


func _show_frame() -> void:
	var x: int = EDGES[tier - 1]
	var width: int = EDGES[tier] - x
	region_rect = Rect2((frame_index % 8 * 153 + x) * SCALE, frame_index / 8 * 24 * SCALE, width * SCALE, 24 * SCALE)
	if align_left:
		offset.x = (width * 0.5 - 6) * SCALE
