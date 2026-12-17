extends Node2D

const ATLAS := preload("res://art/drencher.svg")
enum Tile { BREAKER, ARM, HEART, EYES, DROP, POOL }

@onready var boss := get_parent()
@onready var display := get_node("/root/DisplaySettings")
var water := ShaderMaterial.new()
var clock := 0.0
var lag := 0.0
var ripple := 0.0
var fury := 0.0
var animated := false


func _ready() -> void:
	water.shader = preload("res://art/drencher.gdshader")
	material = water
	display.changed.connect(_settings)
	_settings()


func _settings() -> void:
	animated = not display.reduce_effects and display.quality != display.Quality.LOW
	if not animated:
		lag = 0.0
		ripple = 0.0
	water.set_shader_parameter("animated", animated)
	water.set_shader_parameter("impact", ripple)
	queue_redraw()


func set_rime(cold: float) -> void:
	water.set_shader_parameter("cold", cold)


func hit() -> void:
	# Let the ripple travel through rapid hits.
	if animated and ripple < 0.32:
		ripple = 1.0
		water.set_shader_parameter("impact", ripple)
	queue_redraw()


func advance(delta: float, turn: float) -> void:
	fury = 1.0 - smoothstep(0.0, 0.45, boss.health / boss.max_health)
	water.set_shader_parameter("fury", fury)
	if not animated:
		return
	clock += delta * (1.0 + 0.57 * fury)
	lag = clampf((lag - turn) * exp(-delta * 3.4), -0.24, 0.24)
	ripple = maxf(0.0, ripple - delta / 0.32)
	water.set_shader_parameter("flow", clock)
	water.set_shader_parameter("impact", ripple)
	queue_redraw()


static func region(tile: Tile) -> Rect2:
	return Rect2((tile % 3) * 384, floori(tile / 3.0) * 384, 384, 384)


func _part(tile: Tile, point: Vector2, angle: float, size: Vector2, flip := false) -> void:
	# The atlas faces down. Enemy headings use positive X.
	draw_set_transform(point.rotated(-PI / 2.0), angle - PI / 2.0, Vector2(-1 if flip else 1, 1))
	draw_texture_rect_region(ATLAS, Rect2(-size * 0.5, size), region(tile))


func _draw() -> void:
	var t := clock if animated else 0.0
	var step := sin(t * 3.4) if animated else 0.0
	var rise := 1.0 - smoothstep(1.7, 3.0, boss.arrival_remaining) if animated else 1.0
	var swell := 0.82 + 0.18 * rise + 0.04 * step
	var lean := lag * 32.0
	var center := Vector2(lean, -2.0 + step * 1.3)
	for side in [-1.0, 1.0]:
		var reach: float = step * side
		var shoulder := Vector2(side * (20.0 + 2.0 * rise) + lean * 0.38, reach * 4.0 - 1.0)
		var tilt: float = lag + side * (0.18 - 0.12 * reach)
		_part(Tile.ARM, shoulder, tilt, Vector2(84, 95 + 7 * reach) * swell, side > 0)
		if animated:
			_drip(shoulder, side, t)
	_part(Tile.BREAKER, center, lag, Vector2(97 - step * 3, 95 + step * 3) * swell)
	# Keep the gaze on the heading even when the crest lags behind a turn.
	_part(Tile.EYES, Vector2(lean * 0.45, 7.0 + step), 0.0, Vector2(91, 87))


func _drip(shoulder: Vector2, side: float, t: float) -> void:
	var count := 2 if fury > 0.25 else 1
	for i in count:
		var age := fposmod(t * (0.83 + i * 0.14) + i * 0.37 + side * 0.18, 1.0)
		var point := shoulder + Vector2(side * (8.0 + 9.0 * age), 5.0 - age * (26.0 + 7.0 * fury))
		var diameter := (7.0 + 3.0 * fury - i * 0.8) * sin(PI * age)
		_part(Tile.DROP, point, side * 0.3, Vector2(0.83, 1.24) * diameter)
