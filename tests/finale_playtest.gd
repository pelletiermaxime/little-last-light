extends "res://tests/turret_playtest.gd"
## Offline showcase. Start a run for the short sequence, or press F5
## during a run to see the other ending. Use Continue to play it again.

const CUES := [0.0, 1.6, 3.0, 4.6, 6.0, 7.6, 9.0, 11.0]
var boss: Node2D


func _ready() -> void:
	super._ready()
	get_window().title = "Little Last Light · M18.5 · Start for dawn · F5 in play for night"
	game.ready.connect(func(): game.set_process(false), CONNECT_ONE_SHOT)


func _unhandled_input(event: InputEvent) -> void:
	if game.phase == game.Phase.RUNNING and event is InputEventKey and event.pressed and event.keycode == KEY_F5:
		game.lantern.take_damage(10000.0)
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if game.phase != game.Phase.RUNNING:
		wave = 0
		return
	if wave >= CUES.size() or game.lantern.elapsed < CUES[wave]:
		return
	var center: Vector2 = game.get_arena_rect().get_center()
	var director = game.encounters
	match wave:
		0:
			game.run_assisted = true
			game.pickups.next_spawn = INF
			for i in 84:
				var enemy := director.ENEMY_SCENE.instantiate() as Node2D
				enemy.position = center + Vector2.from_angle(i * 2.39996) * (126 + 110 * sqrt(i / 84.0))
				enemy.target = game.lantern
				enemy.speed = 28.0
				game.add_child(enemy)
		1:
			game.pickups.kind = game.pickups.Kind.FLARE
			game.pickups.pickup_position = center
			game.pickups.active = true
			game.pickups._collect()
		2:
			_arrive(director.BOSS_SCRIPT.new(), center + Vector2(-266, 0), game._on_drencher_defeated)
		4:
			_arrive(director.RAINKEEPER_SCRIPT.new(), center + Vector2(216, -24), game._on_rainkeeper_defeated)
		6:
			director.final_boss_spawned = true
			_arrive(director.FINAL_BOSS_SCRIPT.new(), center + Vector2(0, -168), game._on_final_boss_defeated)
		_:
			if is_instance_valid(boss):
				boss.take_damage(boss.max_health)
	wave += 1


func _arrive(actor: Node2D, point: Vector2, on_defeat: Callable) -> void:
	boss = actor
	boss.target = game.lantern
	boss.position = point
	boss.defeated.connect(on_defeat)
	game.add_child(boss)
	boss._process(boss.arrival_remaining)
	game.get_node("GameHUD").refresh()
