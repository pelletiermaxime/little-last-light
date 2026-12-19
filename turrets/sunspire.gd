extends "res://turrets/turret.gd"

# A concentrated beam pays the Giant's armor cost twice per second.
const TICK := 0.5
const FOCUS_TIME := 4.0
var lock: Node2D
var focus := 0.0
var opening := 0.0
var tick_left := TICK
var pending := 0.0
var charge_speed := 1.0
var peak := 2.8
var retention := 0.0
var retained := 0.0
var remaining := 0.0
@onready var crown := preload("res://art/sunspire.gd").new()
@onready var draft := AudioStreamPlayer2D.new()
@onready var audio := get_node("/root/GameAudio")


func _init() -> void:
	turret_type = "sunspire"
	attack_range = 200
	range_color = Color("#ffb54f38")


func _ready() -> void:
	super._ready()
	visual.glow.modulate = Color("#ff9e32")
	add_child(crown)
	crown.refresh()
	draft.stream = preload("res://audio/night/solar_lance.ogg").duplicate()
	draft.stream.loop = true
	draft.attenuation = 0.0
	draft.panning_strength = 0.72
	add_child(draft)


func can_receive_boost() -> bool:
	return true


func reset_attack() -> void:
	super.reset_attack()
	_release(false)
	cooldown = 0
	opening = 0
	_stop_audio()
	crown.refresh()


func _release(vent := true) -> void:
	if vent and focus >= 0.5:
		audio.play(&"solar_vent", global_position)
	retained = focus * retention if vent else 0.0
	remaining = 1.0 if retained > 0 else 0.0
	lock = null
	focus = 0
	pending = 0
	tick_left = TICK
	cooldown = 0.38


func _in_range(enemy: Node2D) -> bool:
	return is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and enemy.is_in_group("enemies") \
		and enemy.health > 0 and position.distance_squared_to(enemy.position) <= attack_range * attack_range \
		and (not "arrival_remaining" in enemy or enemy.arrival_remaining <= 0)


func _find_target() -> Node2D:
	var best: Node2D
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if _in_range(enemy) and (not best or enemy.health > best.health):
			best = enemy
	return best


func _attack(delta: float) -> void:
	var speed := _advance_cooldown(delta)
	remaining = maxf(0, remaining - delta)
	if remaining <= 0:
		retained = 0
	if focus > 0 and (not is_instance_valid(lock) or not _in_range(lock)):
		_release()
	if not is_instance_valid(lock) and cooldown <= 0:
		lock = _find_target()
		if lock:
			focus = retained
			remaining = 0
			retained = 0
		else:
			cooldown = IDLE_SEARCH_INTERVAL
	if is_instance_valid(lock):
		_channel(_cooldown_step(delta), speed * charge_speed)
	opening = move_toward(opening, 1.0 if is_instance_valid(lock) else 0.0, delta * 3.8)
	crown.refresh()
	if opening <= 0 or audio.muted:
		_stop_audio()
	elif AudioServer.get_driver_name() != "Dummy":
		if not draft.playing:
			add_to_group("solar_beams")
			draft.play()
		var gain: float = audio.gain(&"effects") * (0.5 if audio.duck_left > 0 else 1.0)
		draft.volume_linear = gain * opening * (0.065 + focus * 0.18) / get_tree().get_node_count_in_group("solar_beams")
		draft.pitch_scale = 0.73 + 0.41 * focus


func _stop_audio() -> void:
	if is_in_group("solar_beams"):
		remove_from_group("solar_beams")
		draft.stop()


func _channel(delta: float, speed: float) -> void:
	# Integrate the ramp, then apply fixed hits so armor is independent of FPS.
	var slope := speed / FOCUS_TIME
	var dps := damage / fire_interval
	while delta > 0:
		var step := minf(delta, tick_left)
		var rising := minf(step, (1.0 - focus) / slope)
		var area := rising * (focus + slope * rising * 0.5) + (step - rising)
		pending += dps * (0.4 * step + (peak - 0.4) * area)
		focus = minf(1, focus + step * slope)
		delta -= step
		tick_left -= step
		if tick_left <= 0.000001:
			# A lethal hit on the Snuffer resets every tower before take_damage returns.
			var target := lock
			var before: float = target.health
			target.take_damage(pending * (1.35 if target.brittle else 1.0), false)
			record_hit(before - target.health)
			if lock == null:
				return
			tick_left = TICK
			pending = 0
			if not _in_range(lock):
				_release()
				break
