extends "res://enemies/enemy.gd"

# Observe actual contact damage after mitigation, shields and overkill.
signal lamp_hit(hp: float)


func _move(delta: float, factor: float) -> void:
	if target != get_parent().lantern:
		super._move(delta, factor)
		return
	var before: float = target.health
	super._move(delta, factor)
	if target.health < before:
		lamp_hit.emit(before - target.health)
