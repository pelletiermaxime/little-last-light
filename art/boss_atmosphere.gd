extends Node2D

# The backdrop follows living bosses, including those left over from an
# earlier encounter. Keep only three references, never scan the swarm.
const HAZE := preload("res://art/glow.svg")
const NAMES := [&"drencher", &"rainkeeper", &"snuffer"]
@onready var clearing := get_parent()
@onready var sky: ShaderMaterial = clearing.sky
@onready var display := get_node("/root/DisplaySettings")
var bosses: Array[Node2D] = [null, null, null]
var fields := [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
var halo := 1.0
var time := 0.0


func _ready() -> void:
	display.changed.connect(_refresh)
	reset()


func arrive(boss: Node2D) -> void:
	var index := 2 if boss.is_in_group("final_bosses") else (1 if boss.is_in_group("rainkeepers") else 0)
	bosses[index] = boss
	if index == 1:
		clearing.weather.strike(boss.position.x / get_viewport_rect().size.x)
	_refresh()


func reset() -> void:
	bosses.fill(null)
	_refresh()


func _refresh() -> void:
	if not display.reduce_effects and display.quality != display.Quality.LOW and bosses.any(_alive):
		set_process(true)
		return
	set_process(false)
	hide()
	halo = 1.0
	time = 0.0
	fields.fill(Vector4.ZERO)
	for key in NAMES:
		sky.set_shader_parameter(key, Vector4.ZERO)


func _alive(boss) -> bool:
	return is_instance_valid(boss) and not boss.is_queued_for_deletion() and boss.health > 0.0


func _process(delta: float) -> void:
	time += delta
	sky.set_shader_parameter("boss_time", time)
	var active := false
	# The last stretch of silence belongs to the Snuffer, even if an earlier
	# boss is still attacking. Blend out the old light without hiding its tells.
	var remaining := 1.0 - smoothstep(3.65, 3.9, clearing.stage)
	for i in [2, 1, 0]:
		var boss = bosses[i]
		var field: Vector4 = fields[i]
		var target := 0.0
		if _alive(boss):
			active = true
			field.x = boss.position.x
			field.y = boss.position.y
			target = 1.0 if i == 2 else remaining
			if i == 2:
				var fury := 1.0 if boss.desperate else (0.5 if boss.enraged else 0.0)
				field.w = move_toward(field.w, fury, delta * 0.65)
			else:
				field.w = boss.arrival_remaining / 3.0
		else:
			bosses[i] = null
		field.z = move_toward(field.z, target, delta * 0.82)
		remaining *= 1.0 - field.z
		if field != fields[i]:
			fields[i] = field
			sky.set_shader_parameter(NAMES[i], field)
		active = active or field.z > 0.0
	var shadow: Vector4 = fields[2]
	halo = 1.0 - shadow.z * (0.30 + shadow.w * 0.18 + 0.055 * sin(time * 5.3))
	visible = shadow.z > 0.0
	if visible:
		queue_redraw()
	set_process(active)


func _draw() -> void:
	# Flecks of warm light curl into the dark, below all attack warnings.
	var shadow: Vector4 = fields[2]
	var center := Vector2(shadow.x, shadow.y)
	var count := 22 if display.quality == display.Quality.HIGH else 10
	for i in count:
		var t := fposmod(i * 0.414214 + time * (0.17 + 0.027 * (i % 5)), 1.0)
		var a := i * 2.39996 + t * t * 0.85
		var point := center + Vector2.from_angle(a) * (44.0 + (1.0 - t) * (76 + i % 7 * 10))
		var alpha := shadow.z * sin(t * PI) * 0.78
		var color := Color("#ffc268").lerp(Color("#bb72ff"), t)
		draw_set_transform(point, a - 0.72 * t)
		draw_texture_rect(HAZE, Rect2(-7, -2, 14, 4), false, Color(color, alpha))
	draw_set_transform(Vector2.ZERO)
