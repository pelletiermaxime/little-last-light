extends Control
## A silent illustration. No game entities, random rolls, or changes to the save.
const MENU = preload("res://ui/night_menu.gd")
const WOODS = preload("res://art/clearing.png")
const LANTERN = preload("res://art/lantern.svg")
const ENEMY = preload("res://enemies/enemy.gd")
const WATER = preload("res://art/drencher.gd")
const TIDE := preload("res://turrets/tidecaller.gd")
const PORTRAIT = preload("res://ui/codex_portrait.gd")
const HALF := 3.3
const TOWER_POSITION := Vector2(-130, 0)

var workshop
var game
var kind := ""
var title := ""
var tint := MENU.GOLD
var hint := ""
var clock := 0.0
var motion_time := 0.0
var tab_portrait: PORTRAIT
var pass_duration := HALF
var capped := false
var rank := -1
var current_trim := 0
var next_trim := 0
var face := MENU.serif()
var font := ThemeDB.fallback_font
var frame := MENU.box(Color.TRANSPARENT, Color("#38516a"))
const ECLIPSE := preload("res://turrets/eclipse.gd")
const COIL := preload("res://turrets/cindercoil.gd")
const SPARK_OFFSETS := [Vector2(36, 0), Vector2(32, -44), Vector2(47, 49)]
var pet := COIL.PET.new()
var solar := preload("res://art/sunspire.gd").new()
var ribbon := Node2D.new()
var route := Curve2D.new()
var vortex := ECLIPSE.DISK.new()
var pack := Node2D.new()
var pack_points := PackedVector2Array()
var storm_preview := preload("res://art/stormcloud.gd").new()
var portrait := PORTRAIT.new("damage", MENU.GOLD)
var sparks := preload("res://art/wandering_sparks.gd").new()
@onready var display := get_node("/root/DisplaySettings")


func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	portrait.revealed = true
	ribbon.material = ShaderMaterial.new()
	ribbon.material.shader = preload("res://art/smolder_fire.gdshader")
	ribbon.material.set_shader_parameter("smoke", preload("res://art/canopy_noise.tres"))
	ribbon.draw.connect(_draw_ribbon)
	add_child(ribbon)
	add_child(pet)
	add_child(solar)
	solar.z_index = 0
	solar.hide()
	add_child(portrait)
	portrait.add_child(sparks)
	vortex.material.set_shader_parameter("illustration", 1.0)
	add_child(vortex)
	add_child(pack)
	pack.draw.connect(_draw_pack)
	pack.hide()
	add_child(storm_preview)
	storm_preview.z_index = 0
	storm_preview.hide()
	resized.connect(_layout)
	visibility_changed.connect(_sync)
	display.changed.connect(_sync)
	_sync()


func _sync() -> void:
	set_process(is_visible_in_tree() and not display.reduce_effects)
	queue_redraw()


func configure(panel, heading: String, accent: Color, description: String) -> void:
	var specialist: bool = panel.category not in ["lantern", "all"]
	var tower: String = panel.category if specialist else "damage"
	current_trim = panel.UPGRADES.trim_tier(tower, panel.levels)
	next_trim = panel.UPGRADES.trim_tier(tower, panel.levels, 1) if specialist else current_trim
	if kind == panel.selected and rank == panel.levels[kind]:
		queue_redraw()
		return
	workshop = panel
	game = panel.game
	title = heading
	tint = accent
	hint = description
	kind = panel.selected
	if tab_portrait:
		tab_portrait.pose()
	tab_portrait = workshop.portraits.get(panel.category)
	pet.visible = tower == "cindercoil"
	solar.visible = tower == "sunspire"
	ribbon.visible = pet.visible
	if pet.visible:
		pet.rest()
	storm_preview.hide()
	vortex.hide()
	pack.hide()
	rank = panel.levels[kind]
	capped = rank == game.upgrade_cap(kind)
	pass_duration = game.eclipse_stat("singularity") + 0.8 if tower == "eclipse" else HALF
	if solar.visible:
		pass_duration = 5.4
	clock = 0.0
	portrait.entry = tower
	portrait.visible = panel.category != "lantern" or kind == "proximity"
	portrait.color = tint
	portrait.queue_redraw()
	_layout()
	queue_redraw()


func _scale_factor() -> float:
	return minf(size.x / 560.0, (size.y - 64.0) / 140.0)


func _layout() -> void:
	var factor := maxf(_scale_factor(), 0.1)
	portrait.size = Vector2.ONE * 80 * factor
	portrait.position = size / 2 + TOWER_POSITION * factor - portrait.size / 2
	sparks.position = portrait.size * 0.5 + Vector2(0, 47) * factor
	sparks.scale = Vector2.ONE * factor / sparks.SCALE


func _process(delta: float) -> void:
	clock = fmod(clock + delta, pass_duration * 2)
	motion_time += delta
	queue_redraw()


func _pose(loaded: float, flash: float, angle := 0.0) -> void:
	# The sidebar shows the owned tier even during the next-level preview.
	portrait.pose(motion_time, loaded, flash, angle)
	if tab_portrait:
		tab_portrait.pose(motion_time, loaded, flash, angle)


func _draw() -> void:
	if kind.is_empty() or size.y < 100:
		return
	var extra := int(not capped and (display.reduce_effects or clock >= pass_duration))
	sparks.tier = next_trim if extra else current_trim
	var t := 0.49 if display.reduce_effects else fmod(clock, pass_duration)
	var value: float = workshop.value(kind, extra)
	var area := Rect2(Vector2.ZERO, size)
	draw_texture_rect(WOODS, area, false, Color("#b4cede"))
	draw_rect(area, Color("#03102148"))
	var scale_factor := _scale_factor()
	draw_set_transform(size / 2, 0, Vector2.ONE * scale_factor)
	for i in 18:
		var drift := Vector2(sin(t + i), cos(t * 1.5 + i)) * 3
		var p := Vector2((i * 137) % 490 - 245, (i * 61) % 108 - 54) + drift
		draw_circle(p, 1, Color(MENU.GOLD, 0.52))
	if workshop.category == "lantern":
		_lantern(t, value)
	elif workshop.category == "pulse":
		_pulse(t, extra)
	elif workshop.category == "ember":
		_coal(t, extra)
	elif workshop.category == "tidecaller":
		_wave(1.02 if display.reduce_effects and kind == "undertow" else t, extra)
	elif workshop.category == "cindercoil":
		_coil(t, extra)
	elif workshop.category == "sunspire":
		_sunspire(t, extra)
	elif workshop.category == "eclipse":
		_eclipse(t, extra)
	elif workshop.category == "stormglass":
		_storm(t, extra)
	else:
		_shot(t, extra)
	draw_set_transform(Vector2.ZERO)
	var small := size.x < 530
	draw_rect(Rect2(0, 0, size.x, 40), Color("#041121b8"))
	draw_string(face, Vector2(16, 28), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20 if small else 25, tint)
	var label := "Max" if capped else ("Next level" if extra else "Current")
	label += "   ·   " + workshop._stat(kind, extra)
	var ink := MENU.GOLD if extra else MENU.SILVER
	draw_string(font, Vector2(0, 26), label, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 16, 14 if small else 16, ink)
	if not capped and not display.reduce_effects:
		draw_line(Vector2(0, 39), Vector2(size.x * t / pass_duration, 39), Color(ink, 0.48), 1.5)
	var bottom := 50 if small else 36
	draw_rect(Rect2(0, size.y - bottom, size.x, bottom), Color("#041121d8"))
	draw_multiline_string(font, Vector2(8, size.y - bottom + 22), hint, HORIZONTAL_ALIGNMENT_CENTER, size.x - 16, 14 if small else 16, 2, MENU.SILVER)
	draw_style_box(frame, area)


func _sunspire(t: float, extra: int) -> void:
	var speed: float = game.sun_stat("convergence", extra if kind == "convergence" else 0)
	var peak: float = game.sun_stat("radiance", extra if kind == "radiance" else 0)
	var retain: float = game.sun_stat("afterglow", extra if kind == "afterglow" else 0)
	var duration: float = 4.0 / (speed * game.fire_rate_multiplier())
	var first := Vector2(104, -21 if kind == "afterglow" else 0)
	var second := Vector2(59, 28)
	var point := first
	var focus := minf(1, t / duration)
	var opened := smoothstep(0, 0.26, t)
	if kind == "afterglow":
		_shadow(second, 1.0 - clampf(t - 4.35, 0, 1) * 0.42)
		if t >= 4:
			point = second
			focus = minf(1, retain + maxf(0, t - 4.35) / duration)
			opened = smoothstep(4.35, 4.52, t)
	_shadow(first, maxf(0, 1 - t / 4) if kind == "afterglow" else maxf(0.05, 1 - focus * peak * 0.24))
	var factor := _scale_factor()
	solar.scale = Vector2.ONE * factor * 1.5
	solar.position = size / 2 + TOWER_POSITION * factor
	solar.motion = not display.reduce_effects
	solar.power = peak / 2.8
	solar.pose(motion_time, focus, opened, (point - TOWER_POSITION) / 1.5 if opened > 0 else Vector2.INF)
	_pose(focus, 0)
	draw_string(font, Vector2(-84, 56), "%d%% focus   ·   ×%.2f damage" % [roundi(focus * 100), lerpf(0.4, peak, focus)], HORIZONTAL_ALIGNMENT_CENTER, 310, 16, tint)


func _shadow(point: Vector2, hp := 1.0, flash := 0.0) -> void:
	if hp <= 0:
		for i in 9:
			var p := point + Vector2.from_angle(i * 2.4) * (1.1 - flash) * (22 + i)
			MENU.diamond(self, p, 4, Color(MENU.GOLD, flash))
		return
	draw_texture_rect_region(ENEMY.PURSUER_ATLAS, Rect2(point - Vector2(19, 16), Vector2(38, 32)), ENEMY.BODY_REGIONS[1], Color.WHITE * (1 + flash * 1.7))
	draw_rect(Rect2(point + Vector2(-14, -22), Vector2(28, 3)), Color("#050f20"))
	draw_rect(Rect2(point + Vector2(-14, -22), Vector2(28 * hp, 3)), Color("#ffb16a"))


func _lantern(t: float, value: float) -> void:
	var point := Vector2(-58, 0) if kind == "proximity" else Vector2.ZERO
	if kind == "fleetfoot":
		# The faint lantern follows the same route at the original speed.
		var base: float = game.BASE_SPEED
		var distance := base * pass_duration / 2
		var elapsed := fmod(t, pass_duration / 2)
		var direction := 1.0 if t < pass_duration / 2 else -1.0
		point.x = direction * (minf(distance, elapsed * value) - distance / 2)
		var ghost := Vector2(direction * (elapsed * base - distance / 2), 0)
		draw_line(Vector2(-distance / 2, 0), Vector2(distance / 2, 0), Color(MENU.GOLD, 0.35), 2)
		draw_texture_rect(LANTERN, Rect2(ghost - Vector2.ONE * 28, Vector2.ONE * 56), false, Color(1, 1, 1, 0.32))
		draw_string(font, Vector2(-120, 54), "+%d%% movement speed" % roundi((value / base - 1) * 100), HORIZONTAL_ALIGNMENT_CENTER, 240, 15, MENU.PALE)
	var extent := Vector2.ONE * (154 + 9 * sin(t * 4))
	draw_texture_rect(MENU.GLOW, Rect2(point - extent / 2, extent), false, Color("#ffac45ac"))
	draw_texture_rect(LANTERN, Rect2(point - Vector2.ONE * 28, Vector2.ONE * 56), false)
	match kind:
		"health":
			var hits := floorf(t / 0.85)
			var hp := maxf(value - hits * 10, 0)
			_shadow(Vector2(42 + 115 * (1.0 - fmod(t, 0.85) / 0.85), 0))
			draw_rect(Rect2(-80, 36, 160, 6), Color("#0d1623"))
			draw_rect(Rect2(-80, 36, 160 * hp / value, 6), MENU.GOLD)
			draw_string(font, Vector2(-80, -35), "%d / %d HP" % [hp, value], HORIZONTAL_ALIGNMENT_CENTER, 160, 14, MENU.PALE)
		"energy":
			for i in 12:
				var p := Vector2.from_angle(i * 2.4) * lerpf(122, 22, fmod(t * (1 + value / 100) * 0.36 + i * 0.15, 1.0))
				MENU.diamond(self, p, 4, MENU.GOLD)
			draw_string(font, Vector2(-120, 52), "+%d per 100 energy" % value, HORIZONTAL_ALIGNMENT_CENTER, 240, 15, MENU.PALE)
		"proximity":
			draw_line(Vector2(-130, 0), point, MENU.GOLD, 2, true)
			MENU.diamond(self, Vector2(-96, 0), 6, MENU.PALE)
			var delay: float = 1.0 / (game.turret_shots_per_second() * value)
			var flash := maxf(0, 1 - fmod(t, delay) * 5)
			var target := Vector2(84, -36)
			_pose(fmod(t, delay) / delay, flash, TOWER_POSITION.angle_to_point(target))
			draw_line(Vector2(-130, 0), target, Color(MENU.GOLD, flash), 3, true)
			_shadow(target, 1 - fmod((1 + floorf(t / delay)) * value, 10) / 10, flash)


func _shot(t: float, extra: int) -> void:
	var sniper: bool = workshop.category == "sniper"
	var reach: float = game.specialist_stat("long_lens" if sniper else "reach", extra if kind in ["long_lens", "reach"] else 0)
	var interval: float
	if sniper:
		interval = game.watchlight_interval(extra if kind == "reload" else 0)
	else:
		var speed: float = 1 + game.specialist_stat("quickfire", extra if kind == "quickfire" else 0)
		interval = 1.0 / (game.turret_shots_per_second(extra if kind == "fire_rate" else 0) * speed)
	var bonus: float = game.specialist_stat("far_sight" if sniper else "close_guard", extra if kind in ["close_guard", "far_sight"] else 0)
	var damage: float = game.turret_damage(extra if kind == "damage" else 0) * (game.WATCHLIGHT.DAMAGE_MULTIPLIER if sniper else 1)
	var origin := Vector2(-130, 0)
	var factor := 0.76 if sniper else 1.0
	var start := 100.0 if kind == "close_guard" else reach + 12
	if sniper:
		# Speed up both Watchlight passes so its long reload fits in the comparison.
		t *= 2.0
	if kind in ["reach", "long_lens"]:
		start = workshop.value(kind) + 30
	var distance := maxf(60, start - t * (16 if sniper else 32))
	var target := origin + Vector2.RIGHT * distance * factor
	draw_arc(origin, reach * factor, -0.24, 0.24, 28, Color(tint, 0.66), 1.5, true)
	var elapsed := t - maxf(0, start - reach) / (16 if sniper else 32)
	var hits := maxf(0, 1 + floorf(elapsed / interval))
	if (sniper and distance >= 240) or (not sniper and distance <= 110):
		damage *= 1 + bonus
	var since := fmod(elapsed, interval)
	var flash := maxf(0, 1 - since * 4) if elapsed >= 0 else 0.0
	_pose(since / interval if elapsed >= 0 else 1.0, flash)
	var hp: float = game.turret_damage() * (5 if sniper else 2.5)
	var hits_per_kill := ceilf(hp / damage)
	var remaining := 1.0 - fmod(hits, hits_per_kill) * damage / hp
	if hits > 0 and remaining == 1.0 and since < 0.28:
		remaining = 0.0
	if flash > 0:
		draw_line(origin, target, Color(tint, flash), 5, true)
		draw_line(origin, target, Color(Color.WHITE, flash), 1.6, true)
	_shadow(target, remaining, flash)
	if hits > 0 and since < 0.8:
		draw_string(font, target + Vector2(-50, -30 - since * 18), "−%s" % String.num(damage, 2), HORIZONTAL_ALIGNMENT_CENTER, 100, 16, Color(MENU.PALE, 1 - since / 0.8))


func _pulse(t: float, extra: int) -> void:
	var interval: float = game.slow_interval(extra if kind == "slow_rate" else 0)
	var duration: float = game.slow_duration(extra if kind == "slow_duration" else 0)
	var strength: float = game.slow_strength(extra if kind == "slow_strength" else 0)
	var age := fmod(t, interval)
	_pose(age / interval, maxf(0, 1 - age * 4))
	var radius := minf(175, age * 600)
	draw_circle(Vector2(-130, 0), radius, Color(tint, 0.12 if age < duration else 0.03))
	draw_circle(Vector2(-130, 0), radius, Color(tint, maxf(0, 1 - age)), false, 2, true)
	var slowed := floorf(t / interval) * duration + minf(age, duration)
	for i in 3:
		var p := Vector2(28 - 52 * (t - slowed * strength) - i * 16, (i - 1) * 42)
		if age < duration:
			draw_circle(p, 20, Color(tint, 0.5), false, 2, true)
		_shadow(p)


func _coal(t: float, extra: int) -> void:
	var flight: float = game.specialist_stat("lob", extra if kind == "lob" else 0)
	var radius: float = game.splash_radius(extra if kind == "splash" else 0)
	var core: float = game.specialist_stat("hot_core", extra if kind == "hot_core" else 0)
	var age := fmod(t, HALF * 0.5) - 0.25
	_pose(smoothstep(0, HALF * 0.5 - 0.25, age) if age >= 0 else 1.0, 0)
	var point := Vector2(62, 10)
	var f := clampf(age / flight, 0, 1)
	var coal := Vector2(-130, 0).lerp(point, f) + Vector2.UP * 54 * sin(f * PI)
	draw_circle(point, radius, Color(tint, 0.16 if f == 1 else 0.06))
	draw_circle(point, radius, Color(tint, 0.75), false, 1.5, true)
	if f < 1:
		draw_texture_rect(MENU.GLOW, Rect2(coal - Vector2.ONE * 28, Vector2.ONE * 56), false, Color("#ff8833"))
		draw_circle(coal, 6, MENU.GOLD, true, -1, true)
	else:
		draw_circle(point, radius * 0.5, Color(tint, 0.2 + core * 0.5))
	var flash := maxf(0, 1 - (age - flight) * 3) if f == 1 else 0.0
	if flash > 0:
		for i in 16:
			var spark := point + Vector2.from_angle(i * 2.4) * (1.15 - flash) * radius
			MENU.diamond(self, spark, 4, Color(MENU.GOLD, flash))
	for i in 4:
		var offset := Vector2(i * 38 - 46 - 55 * minf(age, flight), 20 if i % 2 else -20)
		if kind == "splash" and i == 3:
			# Keep one shadow just outside the current radius in both passes.
			offset = Vector2.RIGHT * (game.splash_radius() + 3)
		var hit := f == 1 and offset.length() <= radius
		var damage := 0.6 * (1.0 + core if offset.length() <= radius * 0.5 else 1.0)
		_shadow(point + offset, 1 - damage if hit else 1.0, flash if hit else 0.0)


func _coil(t: float, extra: int) -> void:
	var level: int = game.coil_levels.longcoil + (extra if kind == "longcoil" else 0)
	route.clear_points()
	COIL._curve(route, Vector2(250 + level * 14, 0), 1, level)
	var factor := _scale_factor()
	pet.position = size / 2 + TOWER_POSITION * factor
	pet.scale = Vector2.ONE * factor
	ribbon.position = pet.position
	ribbon.scale = pet.scale
	ribbon.material.set_shader_parameter("seconds", t)
	ribbon.queue_redraw()
	if display.reduce_effects:
		t = 1.65
	var charge := clampf((t - COIL.WINDUP - COIL.FLIGHT) / (HALF - COIL.WINDUP - COIL.FLIGHT), 0, 1)
	_pose(charge if t > COIL.WINDUP + COIL.FLIGHT else 1.0, 0)
	if t < COIL.WINDUP:
		pet.wake(_coil_point(0.04), t / COIL.WINDUP)
	elif t < COIL.WINDUP + COIL.FLIGHT:
		var progress := (t - COIL.WINDUP) / COIL.FLIGHT
		pet.fly(_coil_point(progress), progress)
		if display.reduce_effects:
			pet.rest()
			pet.sleeping(1.0)
		elif progress > 0.96:
			pet.fly(Vector2.ZERO, 1)
	else:
		pet.sleeping(charge)
	var death := smoothstep(1.12, 1.65, t)
	_shadow(TOWER_POSITION + _coil_point(0.5) + Vector2(38 * death, 0), 1 - death, 1 - smoothstep(1.65, 2.1, t) if t > 1.12 else 0)
	if kind == "wildfire":
		var level_now: int = game.coil_levels.wildfire + extra
		var origin := TOWER_POSITION + _coil_point(0.5) + Vector2(38, 0)
		var age := 0.24 if display.reduce_effects else t - 1.65
		var reach := COIL.spread_radius(level_now)
		if age >= 0 and reach > 0:
			draw_arc(origin, reach, 0, TAU, 48, Color(tint, 0.36), 1.5, true)
		for i in 3:
			var point: Vector2 = origin + SPARK_OFFSETS[i]
			var hit := i < COIL.spread_count(level_now) and age >= 0
			_shadow(point, 1.0 - 0.7 * smoothstep(0.18, 1.18, age) if hit else 1.0, 0)
			if hit and age < 0.25:
				COIL.draw_spark(self, origin, point, age / 0.25)


func _coil_point(progress: float) -> Vector2:
	return route.sample_baked(progress * route.get_baked_length()) * Vector2(1, 0.32)


func _draw_ribbon() -> void:
	if not ribbon.visible or route.point_count == 0:
		return
	var t := 1.95 if display.reduce_effects else fmod(clock, pass_duration)
	var extra := int(not capped and (display.reduce_effects or clock >= pass_duration))
	var inferno: int = game.coil_levels.inferno + (extra if kind == "inferno" else 0)
	for i in range(3, 49):
		var u := i / 56.0
		var age := t - COIL.WINDUP - u * COIL.FLIGHT
		if age < 0:
			break
		var life := COIL.trail_lifetime(inferno) * 0.55
		var width := (10 + inferno * 1.35) * (1 - smoothstep(life - 0.4, life, age))
		_flame(_coil_point(u), width)
	if kind == "wildfire" and t > 1.9:
		for i in COIL.spread_count(game.coil_levels.wildfire + extra):
			_flame(_coil_point(0.5) + Vector2(38, 0) + SPARK_OFFSETS[i], 13 * (1 - smoothstep(2.6, 2.9, t)))


func _flame(point: Vector2, radius: float) -> void:
	if radius > 0.1:
		ribbon.draw_texture_rect(MENU.GLOW, Rect2(point - Vector2(1.8, 3) * radius, Vector2(3.6, 4.8) * radius), false)


func _eclipse(t: float, extra: int) -> void:
	var duration: float = game.eclipse_stat("singularity", extra if kind == "singularity" else 0)
	var radius: float = game.eclipse_stat("event_horizon", extra if kind == "event_horizon" else 0)
	var strength: float = game.eclipse_stat("gravity", extra if kind == "gravity" else 0)
	var center := Vector2(54, 0)
	var factor := _scale_factor()
	# Keep the same framing and tempo on both sides of the comparison.
	var zoom := minf(0.82 * factor, (size.y * 0.5 - 50) / (game.eclipse_stat("event_horizon") + 10))
	var beat := minf(t / ECLIPSE.INTERVAL, 3.0)
	var phase := beat - floorf(beat)
	var opened := smoothstep(0, 0.18, t) * (1.0 - smoothstep(duration, duration + ECLIPSE.DISK.FADE, t))
	_pose(opened, sin(phase * PI) ** 2)
	if t < ECLIPSE.DURATION and not display.reduce_effects:
		var origin := TOWER_POSITION + Vector2(0, -5)
		var spark := origin.lerp(center, phase)
		draw_line(origin, center, Color(ECLIPSE.DISK.PEARL, 0.38), 1.2, true)
		draw_texture_rect(MENU.GLOW, Rect2(spark - Vector2(20, 20), Vector2(40, 40)), false, tint)
		draw_circle(spark, 2.8, ECLIPSE.DISK.PEARL)
	vortex.position = size / 2 + center * factor
	vortex.pose(radius * zoom, t, duration, beat, display.reduce_effects)
	pack.position = vortex.position
	pack.scale = Vector2.ONE * zoom
	pack.show()
	pack_points.clear()
	var active := minf(t, duration)
	var release := maxf(0.0, t - duration)
	# Emphasize the three contractions, then coast during Singularity's extra hold.
	var pulls := floorf(beat) + smoothstep(0.1, 0.9, phase)
	var turn := active * 0.65 + pulls * 1.22
	for i in 5:
		var start := 92.0
		if i == 0 and kind == "event_horizon":
			start = game.eclipse_stat(kind) + 3.5
		var angle := i * TAU / 5
		var point := Vector2.from_angle(angle) * start
		if start <= radius:
			var distance := lerpf(27.0, start, pow(1.0 - pulls / 3.0, strength))
			point = Vector2.from_angle(angle + turn) * distance + Vector2.LEFT * release * 118
		pack_points.append(point)
	pack.queue_redraw()


func _draw_pack() -> void:
	for point in pack_points:
		pack.draw_texture_rect_region(ENEMY.PURSUER_ATLAS, Rect2(point - Vector2(20, 17), Vector2(40, 34)), ENEMY.BODY_REGIONS[1])


func _storm(t: float, extra: int) -> void:
	const STORM := preload("res://turrets/stormglass.gd")
	const ZOOM := 0.65
	var center := Vector2(58, 15)
	var jumps := int(game.storm_stat("conduction", extra if kind == "conduction" else 0))
	var radius: float = game.storm_stat("downpour", extra if kind == "downpour" else 0)
	var life: float = game.storm_stat("thunderhead", extra if kind == "thunderhead" else 0)
	# Both halves run at the same speed so Thunderhead gets one more bolt.
	var age := lerpf(-STORM.CLOUD.FLIGHT, game.storm_stat("thunderhead") + 0.7, t / HALF)
	if display.reduce_effects:
		age = STORM.FIRST_BOLT + 0.04
	var launched := age + STORM.CLOUD.FLIGHT
	_pose(smoothstep(0, STORM.INTERVAL, launched), maxf(0, 1 - launched * 5))
	var bolts := maxi(0, 1 + floori((minf(age, life) - STORM.FIRST_BOLT) / STORM.BOLT_INTERVAL))
	var since := age - STORM.FIRST_BOLT - (bolts - 1) * STORM.BOLT_INTERVAL
	var path := PackedVector2Array()
	storm_preview.position = size / 2 + center * _scale_factor()
	storm_preview.scale = Vector2.ONE * ZOOM * _scale_factor()
	draw_set_transform(storm_preview.position, 0, storm_preview.scale)
	var count := int(game.storm_stat("conduction")) + 2 if kind == "conduction" else 3
	for i in count:
		var p := Vector2.RIGHT.rotated(TAU * i / count) * 54
		if kind == "downpour" and i == 0:
			p.x = game.storm_stat(kind) + 3
		var hit := bolts > 0 and i <= jumps and p.length() <= radius
		if hit:
			path.append(p)
		_shadow(p, 1.0 - bolts * 0.09 if hit else 1.0, maxf(0, 1 - since * 6) if hit else 0.0)
	storm_preview.visible = age < life
	storm_preview.pose((TOWER_POSITION - center) / ZOOM, age, radius, life, path, since)


func _wave(t: float, extra: int) -> void:
	var width: float = game.tide_stat("high_tide", extra if kind == "high_tide" else 0)
	var ratio: float = game.tide_stat("undertow", extra if kind == "undertow" else 0) / 100.0
	var duration: float = game.tide_stat("rising_waters", extra if kind == "rising_waters" else 0)
	var front := t * 320
	_pose(smoothstep(0, HALF - 0.3, t), maxf(0, 1 - t * 4))
	for i in range(40, 241, 40):
		var fade := clampf((duration - (front - i) / 320) * 3, 0, 1)
		if i <= front:
			draw_texture_rect_region(WATER.ATLAS, Rect2(-169 + i, -28, 78, 56), WATER.region(WATER.Tile.POOL), Color(0.55, 1.4, 1.1, fade * 0.5))
	var returning := ratio > 0 and front >= 240
	var distance := 480.0 - front if returning else front
	if distance > 0 and distance < 240:
		var crest := PackedVector2Array()
		for i in 25:
			var h := i / 12.0 - 1
			var arc := h * h * 17 * (1 if returning else -1)
			crest.append(Vector2(distance - 130 + arc + sin(i + t * 16) * 2, h * width * 0.5))
		draw_polyline(crest, MENU.GOLD if returning else Color(tint, 0.6), 9, true)
		draw_polyline(crest, Color.WHITE, 2, true)
	for i in 3:
		var y: float = (i - 1) * (game.tide_stat("high_tide") * 0.5 + 3 if kind == "high_tide" else 38)
		var hit := front >= 150 and absf(y) <= width / 2
		var shift := TIDE.PUSH_DISTANCE * smoothstep(150, 210, front) if hit else 0.0
		var hp := 0.55 if hit else 1.0
		var flash := 0.0
		if hit and returning and distance <= 150 + shift - t * 16:
			hp -= 0.45 * ratio
			flash = clampf(1.0 - (150 + shift - t * 16 - distance) / 50.0, 0, 1)
		if i == 1:
			hp -= 0.10 * floorf(clampf(t - 0.47, 0, duration) / 0.5)
		_shadow(Vector2(20 + shift - t * 16, y), hp, flash)
