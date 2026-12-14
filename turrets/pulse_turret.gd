extends "res://turrets/turret.gd"

const PULSE_INTERVAL: float = 3.0
const PULSE_RANGE: float = 175.0
const SLOW_FACTOR: float = 0.55
const SLOW_DURATION: float = 1.3
const FLASH_DURATION: float = 0.45
var slow_factor: float = SLOW_FACTOR
var slow_duration: float = SLOW_DURATION
var effect := ""
var pulses := 0


func reset_attack() -> void:
	pulses = 0
	super.reset_attack()


func _init() -> void:
	turret_type = "pulse"
	range_color = Color(0.4, 1.0, 0.75, 0.18)
	attack_range = PULSE_RANGE
	fire_interval = PULSE_INTERVAL
	damage = 0.0


func _attack(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - _cooldown_step(delta))
	var was_pulsing := shot_time > 0.0
	shot_time = maxf(0.0, shot_time - delta)
	if cooldown <= 0.0:
		var hit := false
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy.is_queued_for_deletion() or enemy.health <= 0.0:
				continue
			if global_position.distance_squared_to(enemy.global_position) <= attack_range * attack_range:
				enemy.apply_pulse(self, (pulses + 1) % 5 == 0)
				record_hit(0.0)
				if effects and visual.motion:
					effects.ripple(global_position, enemy, attack_range, FLASH_DURATION)
				hit = true
		cooldown = fire_interval if hit else IDLE_SEARCH_INTERVAL
		if hit:
			pulses += 1
			shot_time = FLASH_DURATION
			get_node("/root/GameAudio").play(&"pulse", global_position)
	if was_pulsing or shot_time > 0.0:
		queue_redraw()


func _draw() -> void:
	if shot_time > 0.0 and not get_node("/root/DisplaySettings").reduce_effects:
		var progress := 1.0 - shot_time / FLASH_DURATION
		var radius := lerpf(15.0, attack_range, progress)
		var fade := 1.0 - progress
		if visual.motion:
			draw_arc(Vector2.ZERO, radius - 5, 0.0, TAU, 64, Color("#42ebb1", 0.18 * fade), 10, true)
			for i in 6:
				var angle := TAU * i / 6 + progress * 0.7
				draw_arc(Vector2.ZERO, radius - 11, angle, angle + 0.74, 12, Color("#64ffd1", fade * 0.7), 1.5, true)
		var tint := Color("#a2ffdd")
		if effect == "freeze" and pulses % 5 == 0:
			tint = Color("#b2deff")
			draw_arc(Vector2.ZERO, radius - 4, 0.0, TAU, 64, Color(tint, fade * 0.45), 6, true)
		elif effect == "brittle":
			tint = Color("#ffdc8e")
		elif effect == "frostbite":
			tint = Color("#d5b2ff")
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, Color(tint, fade), 2.5, true)
