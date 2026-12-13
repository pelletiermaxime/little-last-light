extends Control
## A small, static engraving over each heading.
const MENU := preload("res://ui/night_menu.gd")
enum Motif { MOON, DAWN, EMBER, SETTINGS, BOOK, MEDAL, CRYSTAL }
var motif := Motif.MOON


func _draw() -> void:
	var c := MENU.GOLD if motif in [Motif.DAWN, Motif.MEDAL] else MENU.ICE
	var half := minf(152.0, size.x * 0.45)
	draw_set_transform(size / 2)
	draw_texture_rect(MENU.GLOW, Rect2(-90, -70, 180, 140), false, Color(c, 0.14))
	for side in [-1, 1]:
		draw_line(Vector2(side * 53, 0), Vector2(side * half, 0), Color(c, 0.48), 1, true)
		MENU.diamond(self, Vector2(side * 47, 0), 4, c)
		MENU.diamond(self, Vector2(side * half, 0), 2.5, c)
	match motif:
		Motif.SETTINGS:
			for i in 3:
				var y := (i - 1) * 14.0
				var knob := Vector2([-9, 8, -3][i], y)
				draw_line(Vector2(-21, y), Vector2(21, y), c, 1.8, true)
				draw_circle(knob, 5, Color("#081627"), true, -1, true)
				draw_circle(knob, 4.5, MENU.GOLD, false, 2, true)
		Motif.BOOK:
			for side in [-1.0, 1.0]:
				draw_polyline(PackedVector2Array([Vector2(0, 17), Vector2(11 * side, 13), Vector2(26 * side, 13),
					Vector2(26 * side, -13), Vector2(21 * side, -13)]), c, 1.7, true)
				draw_polyline(PackedVector2Array([Vector2(0, 14), Vector2(8 * side, 8), Vector2(21 * side, 6),
					Vector2(21 * side, -19), Vector2(9 * side, -17), Vector2(0, -11), Vector2(0, 14)]), c, 1.7, true)
			MENU.diamond(self, Vector2(0, -18), 6, MENU.GOLD)
		Motif.MEDAL:
			for side in [-1.0, 1.0]:
				draw_set_transform(size / 2, 0, Vector2(side, 1))
				draw_arc(Vector2(0, -6), 24, -0.28, 1.44, 32, c, 1.6, true)
				for i in 5:
					var angle := i * 0.32 - 0.13
					var stem := Vector2(0, -6) + Vector2.from_angle(angle) * 24
					var v := Vector2.from_angle(angle - 0.83)
					draw_colored_polygon(PackedVector2Array([stem, stem + v.rotated(0.4) * 6, stem + v * 11, stem + v.rotated(-0.4) * 6]), c)
			draw_set_transform(size / 2)
			MENU.diamond(self, Vector2(0, -4), 17, MENU.PALE)
			MENU.diamond(self, Vector2(0, -4), 9, Color("#60472e"))
			MENU.diamond(self, Vector2(0, -4), 5, MENU.GOLD)
		Motif.CRYSTAL:
			MENU.diamond(self, Vector2.ZERO, 22, c)
			MENU.diamond(self, Vector2.ZERO, 17, Color("#0b1c32"))
			MENU.diamond(self, Vector2.ZERO, 10, MENU.GOLD)
			for side in [-1.0, 1.0]:
				draw_polyline(PackedVector2Array([Vector2(side * 13, -15), Vector2(side * 22, 0), Vector2(side * 13, 15)]), c, 1.8, true)
		Motif.DAWN:
			var origin := Vector2(0, 10)
			for i in 13:
				var v := Vector2.from_angle(-PI * i / 12.0)
				draw_line(origin + v * 18, origin + v * (34 if i % 2 == 0 else 25), c, 1.6, true)
			draw_arc(origin, 13, -PI, 0, 36, c, 2.0, true)
			for i in 3:
				var w := 35.0 - i * 10.0
				draw_line(Vector2(-w, 11 + 5 * i), Vector2(w, 11 + 5 * i), c, 1.4, true)
			MENU.diamond(self, Vector2(0, -29), 4, MENU.PALE)
		Motif.MOON:
			var crescent := PackedVector2Array()
			# Two equal circles separated by one radius meet at +/-60 degrees.
			var axis := -0.54
			for i in 49:
				crescent.append(Vector2.from_angle(axis - PI / 3.0 - i * PI / 36.0) * 22)
			for i in range(1, 24):
				crescent.append((Vector2.from_angle(axis) + Vector2.from_angle(axis + 2 * PI / 3.0 + i * PI / 36.0)) * 22)
			draw_colored_polygon(crescent, c)
			MENU.diamond(self, Vector2(10, -9), 10, MENU.PALE)
			draw_line(Vector2(2, -9), Vector2(18, -9), MENU.PALE, 1.5, true)
			MENU.diamond(self, Vector2(24, 1), 4, MENU.GOLD)
		Motif.EMBER:
			for side in [-1, 1]:
				var s := float(side)
				draw_polyline(PackedVector2Array([Vector2(0, -12), Vector2(8*s,-12), Vector2(17*s,-6),
					Vector2(13*s,-6), Vector2(10*s,12), Vector2(14*s,18), Vector2(0,18)]), c, 1.8, true)
				draw_line(Vector2(0,-6), Vector2(14*s,-6), c, 1.4, true)
				draw_line(Vector2(0,12), Vector2(10*s,12), c, 1.5, true)
			draw_arc(Vector2(0,-18), 8, 2.39, TAU + 0.75, 30, c, 1.8, true)
			draw_texture_rect(MENU.GLOW, Rect2(-16,-9,32,32), false, Color("#ff784d99"))
			MENU.diamond(self, Vector2(0,7), 4, Color("#ff9760"))
