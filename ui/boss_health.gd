extends Control

const DRENCHER := Color("#51eed2")
const RAINKEEPER := Color("#83caff")
const RAINKEEPER_ENRAGED := Color("#efbcff")
const SNUFFER := Color("#d8a0ff")
const DESPERATE := Color("#ff9849")
const INK := Color("#07111def")
const FILL_TIME := 0.62
const DRAIN_TIME := 0.68

var tint := DRENCHER
var fraction := 1.0
var trail := 1.0
var fill := 0.0
var hold := 0.0


static func color_for(boss: Node) -> Color:
	if boss.has_method("boss_color"):
		return boss.boss_color()
	if boss.is_in_group("final_bosses"):
		return DESPERATE if boss.desperate else SNUFFER
	if boss.is_in_group("rainkeepers"):
		return RAINKEEPER_ENRAGED if boss.enraged else RAINKEEPER
	return DRENCHER


static func draw_overhead(boss: Node2D, offset: float) -> void:
	# Corner spawns can leave less than a body radius above the boss.
	var arena := boss.get_viewport_rect().size
	var center := boss.global_position - Vector2(0, offset)
	if center.y < 5.0:
		center.y = boss.global_position.y + offset
	center.x = clampf(center.x, 40.0, arena.x - 40.0)
	var start := (center - boss.global_position).round() - Vector2(36, 2)
	boss.draw_rect(Rect2(start - Vector2.ONE, Vector2(74, 6)), INK)
	boss.draw_rect(Rect2(start, Vector2(72.0 * boss.health / boss.max_health, 4)), color_for(boss))


func track(boss: Node, fresh: bool, reduced: bool) -> void:
	var hp: float = boss.health / boss.max_health
	var color := color_for(boss)
	if fresh or reduced:
		fill = 1.0 if reduced or boss.arrival_remaining <= 0.0 else 0.0
		trail = hp
		hold = 0.0
		modulate.a = 1.0
	elif hp < fraction and hold <= 0.0 and trail == fraction:
		# A continuous stream of hits must not keep restarting the delay.
		hold = 0.18
	if fresh or reduced or hp != fraction or color != tint:
		tint = color
		fraction = hp
		queue_redraw()


func advance(delta: float, reduced: bool) -> void:
	if fill == 1.0 and trail == fraction:
		return
	fill = 1.0 if reduced else minf(1.0, fill + delta / FILL_TIME)
	hold = maxf(0.0, hold - delta)
	if reduced or hold <= 0.0:
		trail = fraction if reduced else move_toward(trail, fraction, delta * 0.75)
	queue_redraw()


func drain(age: float, delta: float, reduced: bool) -> void:
	if reduced or age >= DRAIN_TIME:
		hide()
		return
	fraction = 0.0
	trail = move_toward(trail, 0.0, delta * 3.0)
	modulate.a = 1.0 - smoothstep(0.28, DRAIN_TIME, age)
	queue_redraw()


func _draw() -> void:
	var left := Vector2(9, size.y * 0.5)
	var span := Vector2(size.x - 18, 0)
	var end := left + span
	var reveal := smoothstep(0.0, 1.0, fill)
	var tip := left + span * fraction * reveal
	draw_line(left, end, INK, 10.0)
	draw_line(left, end, Color("#253243"), 6.0)
	if trail > fraction:
		draw_line(left, left + span * trail * reveal, Color("#fff0ce"), 6.0)
	if tip.x > left.x:
		for width in range(18, 7, -2):
			draw_line(left, tip, Color(tint, 0.012 * (20 - width)), width)
		draw_line(left, tip, tint, 6.0)
		draw_line(left - Vector2(0, 2), tip - Vector2(0, 2), Color(Color.WHITE, 0.43), 1.0)
		draw_line(tip - Vector2(0, 3), tip + Vector2(0, 3), Color.WHITE, 1.5)
	for i in range(1, 4):
		var tick := left + span * (0.25 * i)
		draw_line(tick - Vector2(0, 3), tick + Vector2(0, 3), Color("#09132677"), 1.0)
	for point in [left, end]:
		draw_set_transform(point, PI / 4)
		draw_rect(Rect2(-5, -5, 10, 10), INK)
		draw_rect(Rect2(-3, -3, 6, 6), tint)
		draw_rect(Rect2(-1.5, -1.5, 3, 3), INK)
