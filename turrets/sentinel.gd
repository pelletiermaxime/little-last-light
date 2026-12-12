extends "res://turrets/turret.gd"

const DURATION := 15.0
var remaining := DURATION

func _init() -> void:
	# Intentionally outside the permanent turrets group: no saving, refunds,
	# layout budget, upgrades or proximity bonus for this temporary helper.
	turret_type = "sentinel"
	attack_range = 260.0
	fire_interval = 0.35

func _process(delta: float) -> void:
	remaining = maxf(0.0, remaining - delta)
	if remaining <= 0.0:
		if effects and not is_queued_for_deletion():
			effects.dissolve(global_position)
		process_mode = Node.PROCESS_MODE_DISABLED
		queue_free()
		return
	super._process(delta)
	queue_redraw()

func _draw() -> void:
	super._draw()
	# The HUD already shows remaining seconds. Keep the in-world timer compact.
	draw_arc(Vector2.ZERO, 20, -PI / 2, -PI / 2 + TAU * remaining / DURATION, 40, Color("#ffe0a0"), 2, true)
