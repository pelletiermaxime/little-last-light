extends Control
## Render the current state only. No lighting, animation, particles or physics in the viewer.
const MENU = preload("res://ui/night_menu.gd")
const FOREST = preload("res://art/clearing.png")
const LAMP = preload("res://art/lantern.svg")
const PARTS = preload("res://art/turret_parts.svg")
const ENEMY = preload("res://enemies/enemy.gd")
const CHARGER = preload("res://enemies/charger.gd")
const PICKUPS = preload("res://game/run_pickups.gd")
const DRENCHER = preload("res://art/drencher.gd")
const KEEPER = preload("res://art/rainkeeper.gd")
const SNUFFER = preload("res://art/snuffer.gd")
const PART_IDS := {"damage":[0,1,2], "pulse":[4,5,6], "sniper":[8,9,10], "ember":[12,13,14], "sentinel":[16]}
const COLORS := [Color("#87d8ff"), Color("#ffcc86"), Color("#8ce6c7"), Color("#d0acff")]
var lane := 0
var caption := ""
var frame: Dictionary = {}
var stats := Button.new()


func _ready() -> void:
	clip_contents = true
	add_child(stats)
	MENU.option(stats, 8)
	stats.text = "Stats"
	stats.position = Vector2(484, 40)
	stats.hide()


func update(data: Dictionary) -> void:
	frame = data
	stats.visible = frame.has("run")
	queue_redraw()


func _text(x: float, y: float, value: String, tint: Color, px := 14) -> void:
	draw_string(get_theme_default_font(), Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)


func _draw() -> void:
	var color: Color = COLORS[lane]
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0e2031"))
	if frame.is_empty():
		_text(12, 21, caption, color, 15)
		_text(220, 152, "Preparing defenses…", MENU.NOTE)
		return
	var field := Rect2(0, 33, size.x, size.y - 61)
	draw_texture_rect(FOREST, field, false, Color(0.77, 0.86, 0.98))
	var scale_xy := field.size / Vector2(1152, 648)
	# Positions map directly from the simulation arena. Icons stay round.
	for zone in frame.zones:
		var tint: Color = [MENU.ICE, Color("#378fd9"), Color("#ca8df6")][zone[2]]
		draw_circle(field.position + zone[0] * scale_xy, zone[1] * scale_xy.x, Color(tint, 0.27))
		draw_circle(field.position + zone[0] * scale_xy, zone[1] * scale_xy.x, tint, false, 1)
	for line in frame.lines:
		draw_line(field.position + line[0] * scale_xy, field.position + line[1] * scale_xy, MENU.WARNING, 2)
	for tower in frame.towers:
		var p: Vector2 = field.position + tower[0] * scale_xy
		if tower[2]:
			draw_circle(p, 12, MENU.GOLD, false, 1.2, true)
		for tile in PART_IDS[tower[1]]:
			draw_texture_rect_region(PARTS, Rect2(p - Vector2.ONE * 13, Vector2.ONE * 26), Rect2((tile % 4) * 192, floorf(tile / 4.0) * 192, 192, 192))
	for enemy in frame.enemies:
		var p: Vector2 = field.position + enemy[0] * scale_xy
		match enemy[1]:
			0, 1, 2:
				draw_set_transform(p, enemy[2])
				draw_texture_rect_region(ENEMY.PURSUER_ATLAS, Rect2(-11,-9,22,18), ENEMY.BODY_REGIONS[enemy[1]])
			3:
				draw_set_transform(p, enemy[2])
				draw_texture_rect_region(ENEMY.PURSUER_ATLAS, Rect2(-11,-10,22,20), CHARGER.CARAPACE)
			4:
				draw_set_transform(p, enemy[2] - PI/2)
				for tile in [DRENCHER.Tile.BREAKER,DRENCHER.Tile.EYES]:
					draw_texture_rect_region(DRENCHER.ATLAS, Rect2(-26,-26,52,52), DRENCHER.region(tile))
			5:
				draw_set_transform(p)
				for part in [KEEPER.HOOD, KEEPER.EYES]:
					draw_texture_rect_region(KEEPER.ATLAS, Rect2(-26,-26,52,52), part)
				draw_texture_rect_region(KEEPER.ATLAS, Rect2(-25,-36,50,50), KEEPER.CROWN)
			6:
				draw_set_transform(p)
				for part in [SNUFFER.CORE, SNUFFER.SHELL, SNUFFER.EYE, SNUFFER.PUPIL]:
					draw_texture_rect_region(SNUFFER.ATLAS, Rect2(-30,-30,60,60), part)
	draw_set_transform(Vector2.ZERO)
	for drop in frame.drops:
		draw_circle(field.position + drop * scale_xy, 3, MENU.ICE)
	if frame.pickup >= 0:
		var tile := PICKUPS.ICONS.get_height()
		var loc: Vector2 = field.position + frame.location * scale_xy
		draw_texture_rect_region(PICKUPS.ICONS, Rect2(loc - Vector2.ONE * 12, Vector2.ONE * 24), Rect2(frame.pickup * tile, 0, tile, tile))
	var lamp: Vector2 = field.position + frame.point * scale_xy
	draw_circle(lamp, 15, Color("#4b2c17"))
	draw_circle(lamp, 15, MENU.PALE, false, 1.6, true)
	draw_texture_rect(LAMP, Rect2(lamp - Vector2.ONE * 15, Vector2.ONE * 30), false)
	MENU.diamond(self, lamp - Vector2(0, 20), 3.5, MENU.PALE)
	# Cover offscreen spawns before drawing labels and the health bar.
	draw_rect(Rect2(0, 0, size.x, 33), Color("#0e2031"))
	draw_rect(Rect2(0, size.y - 28, size.x, 28), Color("#0e2031"))
	draw_rect(Rect2(0, 0, 4, 30), color)
	draw_rect(Rect2(0, 30, size.x * frame.hp / frame.max_hp, 3), color)
	_text(12, 21, caption, color, 15)
	_text(366, 21, "%02d:%02d" % [int(frame.seconds / 60), int(frame.seconds) % 60], MENU.SILVER)
	_text(435, 21, "+%d energy" % int(frame.energy), MENU.GOLD)
	var detail: String = frame.boss if frame.boss else frame.action
	if frame.outcome:
		detail = {"victory":"Dawn", "death":"Light out", "limit":"Ended"}[frame.outcome]
	_text(10, size.y - 9, "%d/%d HP   ·   %s" % [ceili(frame.hp), frame.max_hp, ["Low","Med","High"][frame.light]], MENU.SILVER, 13)
	_text(148, size.y - 9, detail, color, 13)
	_text(360, size.y - 9, "%d total   ·   %d %s" % [frame.total, frame.wins, "win" if frame.wins == 1 else "wins"], MENU.PALE, 13)
