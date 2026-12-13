extends Node2D

# Visuals run on their own clock so they never consume gameplay randomness or change
# the lantern's time, hitbox, energy rate or boost radius.
const FRAME := preload("res://art/lantern.svg")
const GLOW := preload("res://art/glow.svg")
const RADII := [96.0, 142.0, 200.0]
const COLORS := [Color("#ff8f32"), Color("#ffb538"), Color("#ffda72")]
const OUT_TIME := 0.48
const SPARK_INTERVAL := 0.065
const TOP_MARGIN := 28.0
const HIGH_HOLD := 1.5
const HIGH_SETTLED := 7.0
# The glass matches droplets. The brass rim adds the two pixels used by water
# and contact with a 10 px pursuer. Neither changes with the flame or glow.
const GLASS_RADIUS := preload("res://hazards/enemy_droplet.gd").PLAYER_HIT_RADIUS
const RIM_RADIUS := 10.0

@onready var lantern := get_parent()
@onready var display := get_node("/root/DisplaySettings")
var time := 0.0
var high_seconds := 0.0
var previous_position := Vector2.ZERO
var lean := 0.0
var strength := 1.0
var extinguished := false
var sparks: Array[Vector2] = []
var spark_clock := 0.0
var pool := Sprite2D.new()
var inner_glow := Sprite2D.new()
var rays_below := false


func _ready() -> void:
	# Keep the glass above attack warnings, with the halo under the action.
	z_index = 3
	var highlights := ShaderMaterial.new()
	highlights.shader = preload("res://art/highlights.gdshader")
	material = highlights
	for halo in [pool, inner_glow]:
		halo.texture = GLOW
		halo.z_index = -3
		add_child(halo)
	display.changed.connect(_refresh)
	display.hdr_changed.connect(queue_redraw)
	reset()


func reset() -> void:
	var game := lantern.get_parent()
	extinguished = game.phase == game.Phase.RESULTS and lantern.health <= 0.0
	time = 0.0
	if not extinguished:
		high_seconds = 0.0
	strength = 1.0
	update_ray_direction()
	_refresh()


func update_ray_direction() -> void:
	var below := global_position.y < TOP_MARGIN
	if rays_below != below:
		rays_below = below
		queue_redraw()


func _refresh() -> void:
	previous_position = global_position
	lean = 0.0
	sparks.clear()
	spark_clock = 0.0
	if display.reduce_effects and extinguished:
		strength = 0.0
	var animated: bool = lantern.running and display.quality != display.Quality.LOW
	if lantern.running and lantern.brightness == 2 and (not animated or display.reduce_effects):
		high_seconds = HIGH_SETTLED
	set_process(not display.reduce_effects and (animated or (extinguished and strength > 0)))
	queue_redraw()


func brightness_changed() -> void:
	high_seconds = 0.0 if is_processing() else HIGH_SETTLED
	queue_redraw()


func _high_settle(level: int) -> float:
	if level != 2 or display.hdr_peak <= 0.0:
		return 0.0
	return smoothstep(HIGH_HOLD, HIGH_SETTLED, high_seconds)


func _process(delta: float) -> void:
	time += delta
	if extinguished:
		strength = maxf(0, 1.0 - time / OUT_TIME)
		if strength == 0:
			set_process(false)
	else:
		if lantern.brightness == 2:
			high_seconds = minf(high_seconds + delta, HIGH_SETTLED)
		var speed := (global_position.x - previous_position.x) / maxf(delta, 0.001)
		lean = lerpf(lean, clampf(-speed / maxf(1, lantern.move_speed), -1, 1), 1.0 - exp(-10.0 * delta))
		previous_position = global_position
		_trail(delta)
	queue_redraw()


func _trail(delta: float) -> void:
	# Sample positions at a fixed cadence, leaving a short trail in world space.
	spark_clock += delta
	if spark_clock >= SPARK_INTERVAL:
		spark_clock = fmod(spark_clock, SPARK_INTERVAL)
		sparks.push_front(global_position)
		var limit: int = (3 + 4 * lantern.brightness) * display.quality
		if sparks.size() > limit:
			sparks.resize(limit)


func _draw_sparks() -> void:
	for i in sparks.size():
		var age := spark_clock + i * SPARK_INTERVAL
		var phase := (time - age) * 61.0
		var point := to_local(sparks[i]) + Vector2(sin(phase + age * 4) * (4 + 14 * age), -9 - 39 * age)
		var opacity := maxf(0, 1.0 - age / 1.43) * (0.7 + 0.3 * sin(phase))
		var tint := Color(1, 0.68, 0.21, opacity)
		draw_texture_rect(GLOW, Rect2(point - Vector2.ONE * 5, Vector2.ONE * 10), false, tint)
		draw_texture_rect(GLOW, Rect2(point - Vector2.ONE * 2, Vector2.ONE * 4), false, Color(1, 0.91, 0.51, opacity))


func _draw() -> void:
	var level: int = lantern.brightness if lantern.running or extinguished else 0
	var critical: bool = lantern.running and lantern.health <= lantern.max_health * 0.25
	var motion: bool = not display.reduce_effects and display.quality != display.Quality.LOW
	var flicker := 0.0
	if motion:
		flicker = 0.055 * sin(time * 8) + 0.035 * sin(time * 17)
		if critical:
			flicker -= 0.46 * pow(maxf(0, sin(time * 12)), 4)
	var light := strength * (1.0 + flicker)
	var color: Color = Color("#ff603a") if critical else COLORS[level]
	# Only the decorative pool recedes. The glass, flame and boost ring stay put.
	var radius: float = RADII[level] * light * lantern.get_parent().clearing.atmosphere.halo
	if not motion:
		radius *= 0.74
	var settle := _high_settle(level)
	# Warm the white highlights as the halo fades. Leave damage cues at full contrast.
	var warmth := Color.WHITE.lerp(Color("#efbf87"), settle)
	pool.visible = light > 0
	pool.modulate = Color(color, lerpf(0.43, 0.22, settle) * strength)
	pool.scale = Vector2.ONE * (radius * 2 / GLOW.get_width())
	inner_glow.visible = light > 0 and motion and display.quality == display.Quality.HIGH
	inner_glow.modulate = Color(1, 0.56, 0.1, lerpf(0.67, 0.38, settle) * strength)
	inner_glow.scale = Vector2.ONE * (104 * light / GLOW.get_width())
	_draw_sparks()

	var tint := Color("#373348").lerp(Color.WHITE, strength)
	# The Wayland window icon shares this frame and needs a square canvas.
	draw_texture_rect(FRAME, Rect2(-18, -18, 36, 36), false, tint * warmth)
	var hit: float = lantern.hit_flash
	draw_circle(Vector2.ZERO, RIM_RADIUS, Color("#251624"), true, -1, true)
	var glass := (Color("#ff972b") * warmth).lerp(Color("#fff8db"), hit)
	draw_circle(Vector2.ZERO, GLASS_RADIUS, glass * tint, true, -1, true)
	draw_arc(Vector2.ZERO, GLASS_RADIUS, 0, TAU, 36, Color("#fff6ba") * tint * warmth, 1.4, true)
	if light > 0:
		var bend := 2.4 * lean + 0.85 * sin(time * 11) if motion else 0.0
		_draw_flame(light, level, bend, warmth)
	if lantern.running:
		var up := PI / 2 if rays_below else -PI / 2
		for i in range(level + 1):
			var ray := Vector2.from_angle(up + (i - level / 2.0) * 0.45)
			draw_line(ray * 20, ray * 26, Color("#ffeed1") * warmth, 2.4, true)
		if critical:
			draw_arc(Vector2.ZERO, RIM_RADIUS, 0, TAU, 36, Color("#ff563e"), 2, true)
		if lantern.hit_remaining > 0:
			_draw_hit(hit)


func _draw_hit(hit: float) -> void:
	# Four broken accents keep the center and the brightness rays unobstructed.
	# Reduced effects keeps just the stationary marks, without the flash or motion.
	var amount := 1.0 if display.reduce_effects else minf(1.0, hit * 3.0)
	var radius := 19.0 if display.reduce_effects else 17.0 + 12.0 * (1.0 - hit)
	for i in 4:
		var axis := Vector2.from_angle(PI / 4 + i * PI / 2)
		var side := axis.orthogonal() * 6
		var tip := axis * radius
		var base := tip + axis * 5
		var points := PackedVector2Array([base - side, tip, base + side])
		draw_polyline(points, Color(0.24, 0.035, 0.06, amount), 6, true)
		draw_polyline(points, Color(1, 0.27, 0.18, amount), 4, true)
		draw_polyline(points, Color(1, 0.95, 0.81, amount), 1.5, true)


func _draw_flame(light: float, level: int, bend: float, warmth: Color) -> void:
	var height := (8.0 + 1.7 * level) * light
	draw_set_transform(Vector2(0, 5), 0, Vector2((0.77 + 0.12 * level) * strength, 1))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-2, 0), Vector2(-4, -height * 0.24), Vector2(-4, -height * 0.56),
		Vector2(-2, -height * 0.47), Vector2(bend, -height), Vector2(3, -height * 0.58),
		Vector2(4, -height * 0.31), Vector2(3, -height * 0.09), Vector2(1, 0)
	]), Color("#ffed77") * warmth)
	draw_circle(Vector2(0, -height * 0.26), minf(2.2 + level * 0.5, height * 0.28), Color("#fffce1") * warmth)
	draw_set_transform(Vector2.ZERO)
