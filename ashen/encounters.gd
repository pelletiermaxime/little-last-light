extends RefCounted

const CINDER := preload("res://ashen/cinder.gd")
const GIANT := preload("res://ashen/giant.gd")
const TUNNEL := preload("res://ashen/tunnel.gd")
const SMOLDER := preload("res://ashen/smolder.gd")
const FURNACE := preload("res://ashen/furnace.gd")
const FURNACE_TIME := 600.0
var furnace_spawned := false
var next_giant: float
var next_tunnel: float
var next_pack: float
var wave: int
var burrows: int


func reset() -> void:
	furnace_spawned = false
	next_giant = 0.25
	next_tunnel = 16.0
	next_pack = 12.0
	wave = 0
	burrows = 0


func update(game: Node2D, delta: float) -> void:
	var time: float = game.encounter_time()
	var arena: Rect2 = game.get_arena_rect()
	var center := arena.get_center()
	var director = game.encounters
	if not director.boss_spawned and time >= director.BOSS_TIME:
		director.boss_spawned = true
		var boss := SMOLDER.new()
		boss.defeated.connect(game._on_smolder_defeated.bind(boss))
		var side := -1 if game.lantern.position.x > center.x else 1
		_place(game, boss, center + Vector2(side * minf(355, center.x * 0.74), -80), "smolder")
		game.get_node("GameHUD").refresh()
	# Never overlap bosses or interrupt a late Cindercoil unlock.
	if not furnace_spawned and time >= FURNACE_TIME and game.boss_reward_earned and game.lantern.elapsed >= game.boss_reward_notice_until:
		furnace_spawned = true
		var furnace := FURNACE.new()
		furnace.defeated.connect(game._on_furnace_defeated.bind(furnace))
		var side := -1 if game.lantern.position.x > center.x else 1
		_place(game, furnace, center + Vector2(side * minf(168, center.x * 0.6), -65), "furnace")
		game.get_node("GameHUD").refresh()
	if time >= next_giant:
		var side := 1 if int(next_giant / 32) % 2 == 0 else -1
		_place(game, GIANT.new(), center + Vector2(side * minf(430, arena.size.x * 0.42), -68), "giant")
		next_giant = time + 32.0
	if time >= next_tunnel and game.get_tree().get_node_count_in_group("active_tunnels") < 2:
		var tunnel := TUNNEL.new()
		var offset := Vector2.from_angle(2.74 + burrows * 2.4) * minf(530, arena.size.x * 0.46)
		if (center + offset).distance_to(game.lantern.position) < 300:
			offset = -offset
		tunnel.position = (center + offset).clamp(arena.position, arena.end)
		tunnel.breached.connect(func(_repeat, _hp): director.seen["burrower"] = true, CONNECT_ONE_SHOT)
		game.add_child(tunnel)
		burrows += 1
		next_tunnel = time + (12.0 if time < 45 else 9.0)
	# Accumulate pressure continuously so changing brightness cannot skip a wave.
	next_pack -= delta * game.night.pressure * (1.0 + game.lantern.brightness * 0.3) / game.night_scale()
	if next_pack <= 0:
		_pack(game, arena.size, time)
		next_pack = 4.1 - 2.1 * smoothstep(0, director.BOSS_TIME, time)


func _place(game: Node2D, enemy: Node2D, point: Vector2, key: String) -> void:
	enemy.target = game.lantern
	enemy.position = point
	enemy.heading = point.direction_to(game.lantern.position)
	enemy.assist_movement_factor = game.enemy_movement_multiplier()
	game.encounters.seen[key] = true
	game.add_child(enemy)


func _pack(game: Node2D, size: Vector2, time: float) -> void:
	var count := 2 + mini(3, int(time / 30)) + wave % 3
	for i in count:
		var angle := wave * 2.4 - 0.25 + (i - (count - 1) * 0.5) * 0.17
		if wave % 3 == 0 and i % 2 == 1:
			angle += PI
		var ray := Vector2.from_angle(angle)
		var edge := ray * 0.5 / maxf(absf(ray.x / size.x), absf(ray.y / size.y))
		var point := size * 0.5 + edge + ray * (18.0 + i * 14.0)
		var enemy := CINDER.new()
		enemy.max_health = 6.0 * game.night.health_factor
		enemy.split.connect(_split.bind(game))
		_place(game, enemy, point, "cinder")
	wave += 1


func _split(point: Vector2, direction: Vector2, game: Node2D) -> void:
	if not game.lantern.running or game.grove_outro > 0:
		return
	for side in [-1, 1]:
		var scatter := direction.rotated(side * 1.48)
		var child := CINDER.new()
		child.fragment = true
		child.max_health = 1.5 * game.night.health_factor
		_place(game, child, point + scatter * 10, "cinder")
		child.heading = scatter
