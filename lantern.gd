extends Node2D

signal died

const BRIGHTNESS_NAMES: Array[String] = ["Low", "Medium", "High"]
const ENERGY_RATES: Array[float] = [0.6, 1.2, 2.4]
const MOVE_DEADZONE := 0.25
const HIT_DURATION := 0.32
const CONTACT_HOLD := 0.14

const BASE_SPEED := 220.0
var move_speed := BASE_SPEED
@export var max_health: float = 25.0

var health: float
var damage_taken: Dictionary
var running: bool = false:
	set(value):
		running = value
		hit_remaining = 0.0
		$Ambience.refresh()
		$Light.reset()
		queue_redraw()
var touch_direction := Vector2.ZERO
var hit_remaining := 0.0
var hit_flash: float:
	get:
		if hit_remaining <= 0.0 or get_node("/root/DisplaySettings").reduce_effects:
			return 0.0
		return hit_remaining / HIT_DURATION
var projectile_grace_remaining: float = 0.0

var elapsed: float = 0.0
var brightness: int = 0
var energy: float = 0.0


func _ready() -> void:
	health = max_health
	get_viewport().size_changed.connect(_keep_inside_viewport)
	_center_in_viewport()


func _process(delta: float) -> void:
	if not running:
		return
	if hit_remaining > 0.0:
		hit_remaining = maxf(0.0, hit_remaining - delta)
		$Light.queue_redraw()
	projectile_grace_remaining = maxf(0.0, projectile_grace_remaining - delta)
	# Split the expiry frame: Kindling doubles only its remaining active seconds.
	energy += base_energy_rate() * (delta + get_parent().pickups.consume_kindling(delta))
	elapsed += delta


func base_energy_rate() -> float:
	var game := get_parent()
	return ENERGY_RATES[brightness] * game.energy_multiplier() * game.night.income


func current_energy_rate() -> float:
	var bonus := 2.0 if is_instance_valid(get_parent().pickups) and get_parent().pickups.kindling_remaining > 0.0 else 1.0
	return base_energy_rate() * bonus + get_parent().night.swarm_rate


func reset_damage_stats() -> void:
	# Give each run its own snapshot, including in the headless simulator.
	damage_taken = {"lost": 0.0, "healed": 0.0, "blocked": 0.0, "sources": {}, "fatal": {}}


func heal(amount: float) -> void:
	if not running or health <= 0 or amount <= 0:
		return
	var before := health
	health = minf(max_health, health + amount)
	damage_taken.healed += health - before


func take_projectile_damage(amount: float, attack := "Aimed volley") -> void:
	if not running or health <= 0.0 or amount <= 0.0 or not is_zero_approx(projectile_grace_remaining):
		return
	# Overlapping droplets cost one hit, with time to move out of the pattern.
	projectile_grace_remaining = 0.35
	take_damage(amount, "snuffer", attack)


func take_damage(amount: float, source := "other", attack := "Body contact") -> void:
	if not running or health <= 0.0 or amount <= 0.0:
		return
	amount *= get_parent().damage_taken_factor
	if amount <= 0.0:
		return
	if get_parent().pickups.block_hit():
		damage_taken.blocked += amount
		return
	var before := health
	health = maxf(0.0, health - amount)
	# Record actual HP before died emits synchronously, including the last fraction.
	var lost := before - health
	if lost <= 0.0:
		return
	if not damage_taken.sources.has(source):
		damage_taken.sources[source] = {"lost": 0.0, "attacks": {}}
	var row: Dictionary = damage_taken.sources[source]
	row.lost += lost
	row.attacks[attack] = row.attacks.get(attack, 0.0) + lost
	damage_taken.lost += lost
	if health <= 0.0:
		damage_taken.fatal = {"source": source, "attack": attack, "time": elapsed}
	# Contact can tick many times per frame. Hold one warning until clear.
	if hit_remaining <= 0.0:
		hit_remaining = HIT_DURATION
		$Light.queue_redraw()
	else:
		hit_remaining = maxf(hit_remaining, CONTACT_HOLD)
	get_node("/root/GameAudio").play(&"damage")
	# The HUD samples health at 10 Hz. A crowd must not rebuild the entire UI
	# once per contact per frame; death still refreshes immediately via end_run.
	if health <= 0.0:
		died.emit()


func _physics_process(delta: float) -> void:
	if not running:
		return
	# get_vector keeps diagonal movement the same speed as straight movement.
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down", MOVE_DEADZONE)
	if touch_direction.length_squared() > direction.length_squared():
		direction = touch_direction
	position += direction * move_speed * delta
	_keep_inside_viewport()


func _keep_inside_viewport() -> void:
	var screen_size: Vector2 = get_parent().get_arena_rect().size
	var margin := Vector2.ONE * 16.0
	position = position.clamp(margin, (screen_size - margin).max(margin))
	$Light.update_ray_direction()


func _unhandled_input(event: InputEvent) -> void:
	if not running:
		return
	if event.is_action_pressed("cycle_brightness"):
		set_brightness((brightness + 1) % BRIGHTNESS_NAMES.size())
		get_viewport().set_input_as_handled()


func _center_in_viewport() -> void:
	position = get_parent().get_arena_rect().get_center()


func set_brightness(level: int) -> void:
	if not running or level < 0 or level >= BRIGHTNESS_NAMES.size() or level == brightness:
		return
	brightness = level
	$Ambience.refresh()
	get_node("/root/GameAudio").play(&"brightness")
	_update_status()
	$Light.brightness_changed()


func _update_status() -> void:
	var hud := get_parent().get_node_or_null("GameHUD")
	if hud != null and hud.is_node_ready():
		hud.refresh()


func _draw() -> void:
	if running:
		draw_arc(Vector2.ZERO, 110.0, 0.0, TAU, 64, Color(1.0, 0.75, 0.3, 0.22), 1.0, true)
