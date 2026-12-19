extends "res://ashen/grove_enemy.gd"

signal split(point: Vector2, direction: Vector2)

const SHELL := preload("res://ashen/cinder.svg")
const GLOW := preload("res://art/glow.svg")
var fragment := false
var tail := Sprite2D.new()


func _ready() -> void:
	contact_source = "cinder"
	contact_attack = "Fragment" if fragment else "Body contact"
	rime_radius = 11.0 if fragment else 19.0
	speed = 155.0 if fragment else 126.0
	turn_speed = 4.6 if fragment else 2.2
	contact_damage_per_second = 6.0 if fragment else 13.0
	super._ready()
	tail.texture = GLOW
	tail.show_behind_parent = true
	tail.modulate = Color(1.0, 0.18, 0.04, 0.85)
	_update_tail()
	body.add_child(tail)


func _process(delta: float) -> void:
	super._process(delta)
	if frozen or freeze_left > 0.0 or is_queued_for_deletion():
		return
	_update_tail()


func _update_tail() -> void:
	var beat := sin(get_parent().lantern.elapsed * 19.0 + get_instance_id() % 33)
	tail.position.x = (-14.0 + 3.0 * beat) * (0.6 if fragment else 1.0)
	tail.scale = Vector2(0.24 + 0.05 * beat, 0.13) * (0.6 if fragment else 1.0)


func _draw_body() -> void:
	var size := 0.56 if fragment else 0.87
	body.draw_texture_rect(SHELL, Rect2(Vector2(-30, -19.5) * size, Vector2(50, 39) * size), false)


func take_damage(amount: float, play_hit_sound := true) -> void:
	var alive := health > 0.0 and not is_queued_for_deletion()
	super.take_damage(amount, play_hit_sound)
	if alive and health <= 0.0 and not fragment:
		split.emit(position, heading)
