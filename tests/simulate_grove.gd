extends "res://tests/playtest_grove.gd"

# Headless 90s opening. Pass a JSON array of gate snapshots with a build,
# attack ("single", "repeat" or "lead"), optional omit, and a common fps.
# Optional hammer control: off, planted (no damage or dodge), ghost (dodge only),
# ignore (damage only) or live. Matched controls retain the same Giant and waves.
# Set --fixed-fps to the same rate. Pickups and forecasts stay neutral.
const SLOTS := {"D": "damage", "W": "sniper", "E": "ember", "F": "pulse",
	"T": "tidecaller", "L": "stormglass", "X": "eclipse", "C": "cindercoil", "S": "sunspire"}
var cfg: Dictionary
var result: Dictionary
var agent := GroveVeteran.new()


class GroveVeteran extends "res://tests/balance_bot.gd":
	var heat
	var delay := 0.32
	var decision_interval := 0.0
	var watch_hammer := true
	var boss_dodge := preload("res://tests/grove_boss_dodge.gd").new()
	var watch_bosses := true
	var redirects := 0
	var during_escape := 0
	var episodes := 0
	var last_redirect := -INF
	var fronts: Array[Vector3] = []

	# Only the leading edge hurts. Sample it at the same future times as
	# the candidate lantern movement so a cooled path can be crossed.
	func _predict(here: Vector2, origin: Vector2, paths: Array[PackedVector2Array], age: float) -> void:
		const SLAM := GIANT.SLAM
		for path in paths:
			var offset := 0.0 if path[0] == Vector2.ZERO else SLAM.FORK
			for tick in 9:
				var t := tick * 0.055
				var at := ((age + t) * SLAM.SPEED - offset) / SLAM.STEP
				if at < 0 or at >= path.size() - 1:
					continue
				var i := floori(at)
				var p := origin + path[i].lerp(path[i + 1], at - i)
				if here.distance_squared_to(p) <= 145.0 * 145.0:
					fronts.append(Vector3(p.x, p.y, t))

	func _crossing_risk(here: Vector2, velocity: Vector2) -> float:
		var risk := boss_dodge.risk(here, velocity) if watch_bosses else 0.0
		for f in fronts:
			var distance := (here + velocity * f.z).distance_to(Vector2(f.x, f.y))
			risk = maxf(risk, (GIANT.SLAM.RADIUS + 19.0 - distance) / 22.0)
		return risk

	func steer() -> void:
		if game != null and game.lantern.running and game.lantern.elapsed >= next_decision:
			fronts.clear()
			if watch_bosses:
				boss_dodge.observe(game.get_tree(), game.lantern.position, delay)
			if watch_hammer:
				var here: Vector2 = game.lantern.position
				for node in game.get_tree().get_nodes_in_group("grove_attacks"):
					if node is GIANT and node.windup > 0 and GIANT.WINDUP - node.windup >= delay:
						_predict(here, node.position + node._anvil(), node.paths, -node.windup)
					elif node is GIANT.SLAM and node.age < node.LENGTH / node.SPEED:
						_predict(here, node.position, node.paths, node.age)
		var previous := next_decision
		super.steer()
		if next_decision != previous and not fronts.is_empty() and without_crossing != game.lantern.touch_direction:
			redirects += 1
			during_escape += int(escaping)
			# Group successive steering changes, so a sustained dodge counts once.
			episodes += int(game.lantern.elapsed - last_redirect > 0.6)
			last_redirect = game.lantern.elapsed
		if next_decision != previous and decision_interval > 0.0:
			next_decision = maxf(next_decision, game.lantern.elapsed + decision_interval - 0.00001)

	func _veteran_light(tree: SceneTree, current: int) -> int:
		if heat and heat.charge >= heat.WARNING - 0.66 and heat.cooling == 0:
			return 1
		return super._veteran_light(tree, current)

	func _scan(here: Vector2) -> void:
		super._scan(here)
		if heat:
			for danger in game.get_tree().get_nodes_in_group("active_tunnels"):
				if danger is TUNNEL and danger.phase == TUNNEL.Phase.WARNING_UP and danger.age >= delay:
					_avoid(danger.mark, TUNNEL.RADIUS + 32)

	func _strafe_hazards(here: Vector2, velocities: Array[Vector2]) -> void:
		super._strafe_hazards(here, velocities)
		# Evaluate the locked spot alongside nearby enemies. Forcing a last
		# second turn after choosing the safest route can run into a Giant.
		for danger in game.get_tree().get_nodes_in_group("active_tunnels"):
			if danger is TUNNEL and danger.phase == TUNNEL.Phase.WARNING_UP and danger.age >= delay:
				_avoid(danger.mark - here, TUNNEL.RADIUS + 12)
				velocities.append(Vector2.ZERO)


func _initialize() -> void:
	_batch.call_deferred()


func _batch() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	root.size = Vector2i(1152, 648)
	root.content_scale_size = root.size
	var display = root.get_node("DisplaySettings")
	display.reduce_effects = true
	display.quality = display.Quality.LOW
	display.show_turret_ranges = false
	root.get_node("GameAudio").muted = true
	node_added.connect(_notice)
	physics_frame.connect(agent.steer)
	var args := OS.get_cmdline_user_args()
	var batch = JSON.parse_string(args[0]) if args.size() else null
	if not batch is Array or batch.is_empty():
		printerr("Pass an array of Grove scenarios after --")
		quit(1)
		return
	arrival = true
	Engine.physics_ticks_per_second = int(batch[0].fps)
	for row in batch:
		cfg = row
		if int(cfg.fps) != Engine.physics_ticks_per_second or cfg.attack not in ["single", "repeat", "lead"]:
			push_error("Invalid Grove comparison")
			quit(1)
			return
		if not await _trial():
			quit(1)
			return
		agent.game = null
		agent.heat = null
		game.free()
		await process_frame
	quit()


func _build() -> bool:
	var builder = game.get_node("BuildController")
	var center: Vector2 = game.get_arena_rect().get_center()
	game.forests.elemental_percent = int(cfg.get("elemental", game.forests.elemental_percent))
	result.elemental = game.forests.elemental_percent
	game.unlocked_towers.assign(cfg.unlocks)
	# Buy the shared upgrades, leaving only the unspent Woods bank.
	game.banked_energy = cfg.lifetime - cfg.layoutCost
	game.forests.lifetime = cfg.lifetime
	game.set_process(false)
	game.PROGRESS_STORE.switch_layout(game, "grove")
	heat = preload("res://ashen/fissure.gd").new()
	heat.lamp_hit.connect(_record.bind("heat"))
	game.add_child(heat)
	agent.heat = heat
	agent.redirects = 0
	agent.during_escape = 0
	agent.episodes = 0
	agent.last_redirect = -INF
	agent.watch_hammer = cfg.get("hammer", "live") in ["ghost", "live"]
	agent.delay = cfg.get("warningDelay", 0.32)
	agent.decision_interval = cfg.get("decisionInterval", 0.0)
	for key in cfg.levels:
		for i in int(cfg.levels[key]):
			if not game.buy_upgrade(key):
				push_error("Cannot buy " + key + " " + str(i + 1))
				return false
	if game.pulse_unlocked() and not game.select_pulse(cfg.pulse):
		return false
	if absf(game.banked_energy - cfg.balance) > 0.01 or builder.tower_credit() != 0:
		push_error("Gate bank mismatch")
		return false
	var points := agent.positions(cfg.layout, center, int(cfg.seed))
	for i in range(1, cfg.build.length()):
		builder.begin_placement(SLOTS[cfg.build[i]])
		if not builder.try_place(points[i - 1]):
			push_error("Illegal purchase or placement")
			return false
	result.cost = cfg.balance - game.banked_energy
	result.maxHP = game.lantern.max_health
	return cfg.build[0] == "D" and get_node_count_in_group("turrets") == cfg.build.length()


func _trial() -> bool:
	result = {"id": cfg.id, "hpLost": {}, "kills": {}, "spawn": {}, "times": [0.0, 0.0, 0.0],
		"slams": 0, "hits": 0, "towerSeconds": 0.0, "away": 0.0, "departures": 0, "high": 0,
		"first": 0, "repeat": 0, "lastHit": "", "samples": 0, "escape": 0, "peak": 0, "boost": 0}
	game = load("res://main.tscn").instantiate()
	game.save_path = "user://grove-sim-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
	root.add_child(game)
	disposable_files.append_array([game.save_path, game.achievements.path])
	current_scene = game
	Engine.max_fps = 0
	for path in ["Clearing", "CombatEffects", "MajorEffects", "Lantern/Ambience", "GameHUD"]:
		game.get_node(path).process_mode = Node.PROCESS_MODE_DISABLED
	await process_frame
	if not _build():
		return false
	await process_frame
	seed(int(cfg.seed))
	game.pickups.rng.seed = int(cfg.seed)
	game.start_run()
	var lamp = game.lantern
	game.pickups.next_spawn = INF
	next_giant = 0.25
	next_pack = 12.0
	next_tunnel = 16.0
	burrows = 0
	wave = 0
	waiting = false
	agent.begin(game, {"motion": "veteran"})
	var tick := 0
	var unboosted := 0
	var visited := false
	var fps := int(cfg.fps)
	while game.phase == game.Phase.RUNNING:
		if lamp.elapsed >= DURATION - 0.00001:
			game.end_run(true)
			break
		_advance()
		var count := get_node_count_in_group("boosted_turrets")
		result.towerSeconds += float(count) / fps
		if count == 0:
			result.away += 1.0 / fps
			unboosted += 1
			if visited and unboosted == fps:
				result.departures += 1
		else:
			visited = true
			unboosted = 0
		if tick % (fps / 5) == 0:
			result.high += int(lamp.brightness == 2)
			result.samples += 1
			result.escape += int(agent.escaping)
			result.boost += int(get_node_count_in_group("boosted_turrets") > 0)
			result.peak = maxi(result.peak, get_node_count_in_group("enemies"))
		tick += 1
		await process_frame
	agent.game = null
	result.redirects = agent.redirects
	result.duringEscape = agent.during_escape
	result.episodes = agent.episodes
	result.time = lamp.elapsed
	result.hp = lamp.health
	result.energy = game.last_run.energy
	result.damageTaken = game.last_run.damage_taken
	result.towers = preload("res://game/defense_stats.gd").totals(game.last_run.defense)
	result.dead = lamp.health <= 0.0
	await process_frame
	var lost := 0.0
	for amount in result.hpLost.values():
		lost += amount
	if absf(result.maxHP - result.hp - lost) > 0.0001 or absf(result.damageTaken.lost - lost) > 0.0001:
		push_error("Unattributed HP loss in " + str(cfg.id))
		return false
	print("TRIAL ", JSON.stringify(result))
	return true


func _record(hp: float, kind: String) -> void:
	if hp > 0.0:
		if kind == "fracture":
			result.hits += 1
		result.hpLost[kind] = result.hpLost.get(kind, 0.0) + hp
		result.times[mini(2, int(game.lantern.elapsed / 30.0))] += hp
		result.lastHit = kind


func _breach(repeat: bool, hp: float) -> void:
	var kind := "repeat" if repeat else "first"
	result[kind] += 1
	_record(hp, kind)


func _notice(node: Node) -> void:
	if node is GIANT.SLAM:
		node.add_to_group("grove_attacks")
		result.slams += 1
		# Consume the one damage opportunity up front. Geometry and timing
		# remain identical, and Veteran never reads this flag.
		if cfg.get("hammer", "live") in ["planted", "ghost"]:
			node.hit = true
		node.lamp_hit.connect(_record.bind("fracture"))
		return
	var kind: String
	if node is CINDER:
		kind = "fragment" if node.fragment else "cinder"
	elif node is GIANT:
		kind = "giant"
		node.add_to_group("grove_attacks")
		if cfg.get("hammer", "live") == "off":
			node.cooldown = INF
	elif node is TUNNEL.BURROWER:
		kind = "burrower"
		if cfg.attack == "single":
			node.chase = INF
	else:
		return
	node.lamp_hit.connect(_record.bind(kind))
	result.spawn[kind] = result.spawn.get(kind, 0) + 1
	node.tree_exiting.connect(func():
		if node.health <= 0:
			result.kills[kind] = result.kills.get(kind, 0) + 1
	)


func _transform_point(point: Vector2) -> Vector2:
	var center: Vector2 = game.get_arena_rect().get_center()
	if cfg.has("azimuth"):
		var delta: Vector2 = point - center
		var ray: Vector2 = delta.rotated(cfg.azimuth)
		var before := maxf(absf(delta.x / center.x), absf(delta.y / center.y))
		var after := maxf(absf(ray.x/center.x), absf(ray.y/center.y))
		point = center + ray * (before / after)
	var mirror := int(cfg.get("mirror", 0))
	return center + (point - center) * Vector2(-1 if mirror & 1 else 1, -1 if mirror & 2 else 1)


func _spawn(point: Vector2, direction: Vector2, fragment: bool) -> void:
	if fragment:
		super._spawn(point, direction, true)
	elif cfg.get("omit", "") != "cinder":
		var at := _transform_point(point)
		super._spawn(at, at.direction_to(game.lantern.position), false)


func _giant(point: Vector2) -> Node2D:
	if cfg.get("omit", "") == "giant":
		return null
	return super._giant(_transform_point(point))


func _dig(point: Vector2) -> Node2D:
	if cfg.get("omit", "") == "burrower":
		return null
	var tunnel = super._dig(_transform_point(point))
	tunnel.breached.connect(_breach)
	if cfg.attack == "repeat":
		tunnel.lead_time = 0.0
	return tunnel
