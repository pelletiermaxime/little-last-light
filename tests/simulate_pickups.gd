extends "res://tests/simulate_balance.gd"
## Replay the same wave with each pickup. Run via node scripts/balance-pickups.mjs.

const PICKUPS := preload("res://game/run_pickups.gd")
const ENEMY := preload("res://enemies/enemy.gd")
const WINDOW := 20
const CONTROL := -1
const EMPTY_MARKER := -2
var retired_damage := 0.0
var killed := 0
var boss_damage := 0.0


func _watch(node: Node) -> void:
	if node is ENEMY:
		node.tree_exiting.connect(_retire.bind(node))


func _retire(enemy: Node) -> void:
	# End-of-run cleanup also retires living enemies. Count only HP actually lost.
	retired_damage += enemy.max_health - enemy.health
	if enemy.health <= 0:
		killed += 1
	if BOSSES.has(enemy.get_script()):
		boss_damage += enemy.max_health - enemy.health


func _damage() -> float:
	var damage := retired_damage
	for enemy in get_nodes_in_group("enemies"):
		damage += enemy.max_health - enemy.health
	return damage


func _tower_damage() -> float:
	var damage := 0.0
	for tower in game.defense:
		if tower.kind != "sentinel":
			damage += tower.damage
	return damage


func _play() -> void:
	game = load("res://main.tscn").instantiate()
	game.save_path = "user://pickup-test-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
	root.add_child(game)
	current_scene = game
	Engine.max_fps = 0
	for path in ["Clearing", "CombatEffects", "MajorEffects", "Lantern/Ambience", "GameHUD"]:
		game.get_node(path).process_mode = Node.PROCESS_MODE_DISABLED
	await process_frame
	game.banked_energy = config.budget
	positions = BOT.positions(config.layout, game.get_arena_rect().get_center(), int(config.seed))
	stats = {"purchases": []}
	if not _buy():
		quit(1)
		return
	if game.pulse_unlocked():
		game.select_pulse("brittle")
	if config.get("maxHP", false):
		game.health_level = game.upgrade_cap("health")
		game.configure_lantern()
	var build := {"levels": game.upgrade_levels(), "count": get_node_count_in_group("turrets"),
		"spent": game.defense_investment(), "damage": game.turret_damage(), "hp": game.lantern.max_health}
	var samples := []
	# Give the control the same run reset and preparation cycle as each replay.
	game.start_run()
	await process_frame
	game.end_run(true)
	await process_frame
	game.continue_to_preparation()
	await process_frame
	var trials := [CONTROL]
	if config.get("markers", false):
		trials.append(EMPTY_MARKER)
	for key in config.get("kinds", PICKUPS.Kind.keys()):
		if not PICKUPS.Kind.has(key):
			push_error("Unknown pickup key: " + str(key))
			quit(1)
			return
		trials.append(PICKUPS.Kind[key])
	for kind in trials:
		var sample := await _trial(kind)
		if sample.is_empty():
			break
		if not samples.is_empty() and sample.state != samples[0].state:
			push_error("Mismatched wave before " + sample.name)
			quit(1)
			return
		samples.append(sample)
		await process_frame
		game.continue_to_preparation()
		await process_frame
	print("PICKUPS ", JSON.stringify({"build": build, "samples": samples}))
	bot.game = null
	game.free()


func _trial(kind: int) -> Dictionary:
	retired_damage = 0
	killed = 0
	boss_damage = 0
	var lamp = game.lantern
	var pickups = game.pickups
	var director = game.encounters
	seed(int(config.seed))
	game.start_run()
	pickups.discovered.clear()
	pickups.rng.seed = int(config.seed)
	pickups.next_spawn = INF
	var warmup := int(config.get("warmup", 12))
	lamp.elapsed = config.at - warmup
	director.boss_spawned = lamp.elapsed > director.BOSS_TIME
	director.rainkeeper_spawned = lamp.elapsed > director.RAINKEEPER_TIME
	if director.rainkeeper_spawned:
		director.shadows.defeated_at = 0
	director.next_charger_time = maxf(director.FIRST_CHARGER_TIME, lamp.elapsed + 1)
	bot.begin(game, config)
	for tick in warmup * int(config.fps):
		seed(int(config.seed) * 10000 - tick - 1)
		await process_frame
		if game.phase != game.Phase.RUNNING:
			return {}
	var before := _damage()
	var base_towers := _tower_damage()
	var start_hp: float = lamp.health
	var energy: float = lamp.energy
	var deaths := killed
	var boss = get_first_node_in_group("bosses")
	var base_boss: float = boss.max_health - boss.health if boss else 0.0
	var state := [start_hp, lamp.position, before, base_towers, deaths, base_boss]
	for enemy in get_nodes_in_group("enemies"):
		state.append([enemy.position, enemy.health])
	var marker: bool = config.get("markers", false) and kind != CONTROL
	var collected := -1.0
	if marker:
		if not pickups._spawn():
			push_error("No legal marker position")
			return {}
		pickups.kind = PICKUPS.Kind.WILDFIRE if kind == EMPTY_MARKER else kind
	elif kind >= 0:
		pickups.active = true
		pickups.pickup_position = lamp.position
		pickups.kind = kind
		pickups._collect()
		collected = 0.0
	var pressure := 0.0
	var ticks := 0
	var used := 0
	# Separate Stillness itself from the fifteen seconds after the thaw.
	# In marker mode the clock starts at the offer, including travel time.
	var boosted_ticks := 0
	var tower_ticks := 0
	var first_boosted_ticks := 0
	var first_kills := 0
	var first_end: int = PICKUPS.STILLNESS_DURATION * config.fps
	for tick in WINDOW * int(config.fps):
		if game.phase != game.Phase.RUNNING:
			break
		# A random lightning target must not reroll every subsequent spawn.
		seed(int(config.seed) * 10000 + tick)
		# The bot sees a real marker and takes the same detour. Remove the
		# empty control after movement, before the pickup processes contact.
		if marker and pickups.active and lamp.position.distance_to(pickups.pickup_position) <= PICKUPS.COLLECTION_RADIUS:
			collected = float(tick) / config.fps
			if kind == EMPTY_MARKER:
				pickups.active = false
		if tick % 6 == 0:
			for enemy in get_nodes_in_group("enemies"):
				if enemy.position.distance_squared_to(lamp.position) <= 10000:
					pressure += 6.0 / config.fps
		var boosted := get_node_count_in_group("boosted_turrets")
		tower_ticks += boosted
		if boosted > 0:
			boosted_ticks += 1
			if tick < first_end:
				first_boosted_ticks += 1
		ticks += 1
		await process_frame
		if ticks == first_end:
			first_kills = killed - deaths
		if kind == PICKUPS.Kind.GUARDIAN and game.phase == game.Phase.RUNNING and pickups.bonuses.has(kind):
			used = maxi(used, 3 - pickups.charges)
	if marker and (not pickups.discovered.is_empty()) != (kind >= 0 and collected >= 0):
		push_error("Unexpected marker collection")
	var finished: bool = game.phase != game.Phase.RUNNING
	var damage := _damage() - before
	var earned: float = game.last_run.energy if finished else lamp.energy
	if is_instance_valid(boss):
		boss_damage = boss.max_health - boss.health
	var result := {"name": PICKUPS.NAMES[kind] if kind >= 0 else ("Detour" if marker else "Control"),
		"kills5": first_kills if ticks >= first_end else killed - deaths,
		"boost5": float(first_boosted_ticks) / config.fps,
		"boost": float(boosted_ticks) / config.fps, "towerSeconds": float(tower_ticks) / config.fps,
		"collected": collected, "shieldChargesUsed": used,
		"state": hash(state), "start_hp": start_hp, "hp": lamp.health, "energy": earned - energy,
		"kills": killed - deaths, "damage": damage, "direct": damage - (_tower_damage() - base_towers),
		"pressure": pressure, "boss": boss_damage - base_boss, "seconds": float(ticks) / config.fps}
	if not finished:
		game.end_run(true)
	return result
