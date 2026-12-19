extends Node2D

# One canvas for the whole defense. Draw only the small patches touched by attacks.
const CLOUD := preload("res://art/stormcloud.gd")
const QUAD := preload("res://art/glow.svg")
var towers: Array[Node] = []
var paint := ShaderMaterial.new()
@onready var game := get_parent()
@onready var display := get_node("/root/DisplaySettings")


func _ready() -> void:
	paint.shader = preload("res://art/elemental.gdshader")
	paint.set_shader_parameter("canopy", preload("res://art/canopy_noise.tres"))
	material = paint
	z_index = -1
	display.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	visible = not display.reduce_effects and display.quality != display.Quality.LOW
	set_process(visible)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var wet: float = game.clearing.weather.wet if game.clearing.visible else 0.0
	paint.set_shader_parameter("wet", wet)
	paint.set_shader_parameter("seconds", game.lantern.elapsed)
	var wakes := false
	for tower in towers:
		if not is_instance_valid(tower) or not tower.visible:
			continue
		match tower.turret_type:
			"tidecaller":
				for pool in tower.pools:
					var age: float = tower.pool_duration - pool.life
					var height := 46.0 + 12.0 * sin(pool.point.x + pool.point.y)
					_steam(tower.position + pool.point, height, minf(1, pool.life * 2) * smoothstep(0, 0.22, age))
			"stormglass":
				for storm in tower.storms:
					if storm.age < 0 or not storm.art:
						continue
					# Follow a few real raindrop landings, staggered across the cloud.
					var cloud: CLOUD = storm.art
					for i in range(2, cloud.drop_count(), 5):
						var t := fposmod(cloud.drop_cycle(i) - cloud.LANDING, 1)
						if cloud.age * cloud.RAIN_SPEED >= t:
							_steam(cloud.global_position + cloud.landing_point(i), 20 + 22 * t, sin(t * PI) * cloud.modulate.a)
			"cindercoil":
				wakes = true
			"sunspire":
				if wet > 0 and is_instance_valid(tower.lock):
					var end: Vector2 = tower.lock.global_position
					var start: Vector2 = tower.position + tower.crown.core
					var axis := end - start
					var glow: float = tower.opening * (0.4 + 0.6 * tower.focus)
					draw_set_transform(start + Vector2(0, 26), axis.angle())
					draw_texture_rect(QUAD, Rect2(0, -17, axis.length(), 34), false, Color(1, 0, 0, glow))
					draw_set_transform(Vector2.ZERO)
					_steam(end, 66, glow * wet)
	if wakes and wet > 0:
		for trail in get_tree().get_nodes_in_group("coil_wakes"):
			if trail.is_queued_for_deletion():
				continue
			for i in range(0, trail.points.size(), 2):
				var age: float = trail.clock - trail.born[i]
				if age < 1.3:
					_steam(trail.points[i], 94, sin(PI * age / 1.3), true)


func _steam(point: Vector2, height: float, opacity: float, puddles_only := false) -> void:
	var size := Vector2(0.89, 1) * height
	var tint := Color(0, 1, 0, opacity) if puddles_only else Color(0, 0, 1, opacity)
	draw_texture_rect(QUAD, Rect2(point - size * Vector2(0.5, 0.94), size), false, tint)
