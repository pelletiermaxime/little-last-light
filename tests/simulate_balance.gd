extends SceneTree
## One disposable campaign per process. Run through node scripts/balance.mjs.

const NIGHT := preload("res://game/forest_night.gd")
const BOT := preload("res://tests/balance_bot.gd")
const STATS := preload("res://game/defense_stats.gd")
const DIRECTOR := preload("res://game/encounter_director.gd")
const BOSSES := {DIRECTOR.BOSS_SCRIPT: "drencher", DIRECTOR.RAINKEEPER_SCRIPT: "rainkeeper", DIRECTOR.FINAL_BOSS_SCRIPT: "snuffer"}
# Buy the lowest price divided by priority, saving up if necessary.
const PRIORITIES := {
	"damage": {"damage": 4.0, "fire_rate": 2.5},
	"income": {"energy": 5.0},
	"numbers": {"tower": 4.0},
	"frost": {"slow_rate": 1.6, "slow_strength": 1.6, "slow_duration": 1.6},
}
const BUILD := ["damage", "ember", "sniper", "damage"]
# Compare the same 915-energy opening, including the free Firstlight.
const EARLY_BUYS := {
	"mixed": ["damage", "sniper", "ember"],
	"sunspire": ["damage", "sunspire", "ember"],
	"cindercoil": ["damage", "cindercoil", "ember"],
	"firstlights": ["damage", "sniper", "damage"],
	"pots": ["ember", "ember", "ember"],
}
const FROST := ["pulse", "ember", "damage", "sniper"]
const HYBRIDS := {"hybrid2":2, "hybrid3":3, "hybrid4":4, "light":2, "capped":2}
var game
var config: Dictionary
var stats: Dictionary
var positions: Array[Vector2] = []
var bot := BOT.new()
var watch
var feed
var campaign := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if OS.get_cmdline_user_args().size() != 1:
		push_error("Use node scripts/balance.mjs")
		quit(1)
		return
	config = JSON.parse_string(OS.get_cmdline_user_args()[0])
	await _launch()


func _launch() -> void:
	if not config.get("watch", false) and DisplayServer.get_name() != "headless":
		quit(1)
		return
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	Engine.physics_ticks_per_second = int(config.fps)
	if config.get("watch", false):
		await process_frame
		root.title = "Little Last Light · Night watch"
		root.mode = Window.MODE_WINDOWED
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.size = Vector2i(1152, 648)
	root.content_scale_size = root.size
	var display = root.get_node("DisplaySettings")
	display.reduce_effects = true
	display.quality = display.Quality.LOW
	display.show_turret_ranges = false
	root.get_node("GameAudio").muted = true
	physics_frame.connect(bot.steer)
	node_added.connect(_watch)
	if config.get("watch", false):
		watch = load("res://tests/balance_watch.gd").new()
		watch.config = config
		root.add_child(watch)
		while true:
			await watch.started
			watch.play.disabled = true
			if watch.compare.visible:
				await watch.compare.run(config, watch.speed, watch.auto_next)
				watch.speed = watch.compare.speed
				watch.auto_next = watch.compare.auto_next
				watch.play.disabled = false
				continue
			else:
				await _play()
			watch.play.disabled = false
			watch.show_setup()
	else:
		if config.has("clock"):
			feed = preload("res://tests/balance_feed.gd").new(config)
		await _play()
		quit()


func _play() -> void:
	campaign += 1
	game = load("res://main.tscn").instantiate()
	game.save_path = "user://balance-%d-%d.json" % [OS.get_process_id(), campaign]
	root.add_child(game)
	current_scene = game
	for path in ["Clearing", "CombatEffects", "MajorEffects", "Lantern/Ambience"]:
		var layer = game.get_node(path)
		layer.process_mode = Node.PROCESS_MODE_DISABLED
		if layer is CanvasItem:
			layer.hide()
	if watch:
		var floor_art := Sprite2D.new()
		floor_art.texture = preload("res://art/clearing.png")
		floor_art.centered = false
		floor_art.scale = Vector2(1152, 648) / floor_art.texture.get_size()
		floor_art.modulate = Color(0.42, 0.49, 0.62)
		floor_art.z_index = -12
		game.add_child(floor_art)
		root.move_child(watch, -1)
		game.assisted_progress = true
		game.get_node("Diagnostics").hide()
		game.pickups.timers.position.y = 54
		root.size_changed.connect(_place_forecast)
		game.get_node("GameHUD").save_notice.position.y -= 8
		game.get_node("GameHUD").brightness_indicator.disabled = true
		game.get_node("PauseScreen").set_process_input(false)
		game.lantern.set_process_unhandled_input(false)
	else:
		Engine.max_fps = 0
		game.get_node("GameHUD").set_process(false)
	await process_frame
	game.forests.elemental_percent = int(config.get("elemental", game.forests.elemental_percent))
	game.banked_energy = config.budget
	if config.plan in game.forests.GROVE_TOWERS:
		game.unlocked_towers.append(config.plan)
	positions = BOT.positions(config.layout, game.get_arena_rect().get_center(), int(config.seed))
	if config.plan == "single":
		# Reserve the closest legal slot for the fourth purchase.
		var center: Vector2 = game.get_arena_rect().get_center()
		var nearest := 3
		for i in positions.size():
			if positions[i].distance_squared_to(center) < positions[nearest].distance_squared_to(center):
				nearest = i
		var swap := positions[3]
		positions[3] = positions[nearest]
		positions[nearest] = swap
	for index in int(config.nights):
		if index > 0 and not watch:
			game.continue_to_preparation()
		stats = {"night": index + 1, "seed": int(config.seed) + index, "purchases": [],
			"elemental": game.forests.elemental_percent, "towers": {}, "encounters": [], "kills": []}
		var before: float = game.banked_energy
		if not _buy():
			quit(1)
			return
		stats.levels = game.upgrade_levels()
		if game.pulse_unlocked():
			var effect: String = config.get("pulse", "freeze")
			if effect.begins_with("switch"):
				effect = "brittle" if game.damage_level >= int(effect.right(1)) else "frostbite"
			if game.pulse_effect != effect and not game.select_pulse(effect):
				push_error("Invalid Pulse effect " + effect)
				quit(1)
				return
		stats.pulse = game.PULSE_EFFECTS[game.pulse_effect] if game.pulse_unlocked() else ""
		stats.balance = game.banked_energy
		if watch or feed:
			var counts := {}
			for tower in get_nodes_in_group("turrets"):
				counts[tower.turret_type] = counts.get(tower.turret_type, 0) + 1
			stats.build = {"levels":stats.levels, "towers":counts, "balance":stats.balance, "pulse":stats.pulse,
				"spent":before - stats.balance, "name":BOT.player_name(config.motion),
				"plan":config.plan.capitalize() + " · " + config.layout.capitalize()}
		# Re-seed after preparations so buying more towers cannot reroll a night.
		seed(stats.seed)
		game.pickups.rng.seed = stats.seed
		var sky := int(config.sky)
		if sky == -2:
			sky = stats.seed % NIGHT.Skies.size()
		stats.sky = NIGHT.NAMES[sky] if sky >= 0 else "Neutral"
		game.start_run(sky)
		# Recompute from the purchased level every night so the test never compounds.
		if config.get("ember", 100) != 100:
			for tower in get_nodes_in_group("turrets"):
				if tower.turret_type == "ember":
					tower.damage = maxf(1.0, game.turret_damage() * config.ember / 100.0)
		bot.begin(game, config)
		if watch:
			watch.follow(game, bot, stats)
		while game.phase == game.Phase.RUNNING:
			if feed and not feed.step(game, bot, stats):
				if feed.stopped:
					break
				game.end_run(true)
				break
			await process_frame
			if game.phase == game.Phase.RUNNING and game.lantern.elapsed >= config.limit:
				game.end_run(true)
		if feed and feed.stopped:
			break
		stats.seconds = game.lantern.elapsed
		stats.towers = STATS.totals(game.last_run.defense)
		stats.damageTaken = game.last_run.damage_taken
		if stats.towers.has("sentinel"):
			stats.towers.sentinel.count = 0 # No permanent placements.
		stats.energy = game.last_run.energy
		stats.outcome = "victory" if game.last_run.victory else ("limit" if game.last_run.voluntary else "death")
		stats.hp = game.lantern.health
		stats.banked = game.banked_energy
		if feed:
			feed.finish(game, bot, stats, index + 1 == int(config.nights))
			if feed.stopped:
				break
		elif not watch:
			print("NIGHT ", JSON.stringify(stats))
		if watch:
			watch.results()
			while game.phase == game.Phase.RESULTS and not watch.restart:
				await process_frame
			if watch.restart:
				break
		# Let queued projectiles and the last wave leave the scene before reset.
		await process_frame
	bot.game = null
	if watch:
		root.size_changed.disconnect(_place_forecast)
	game.free()
	auto_accept_quit = true


func _place_forecast() -> void:
	game.pickups.timers.position.y = 54


func _opening(placed: int, levels: Dictionary) -> String:
	# Save for each purchase in order, even if cheaper upgrades are affordable.
	var plan: String = config.plan
	if plan in EARLY_BUYS:
		if levels.energy < 2:
			return "energy"
		if levels.damage < 1:
			return "damage"
		return "tower" if placed < 3 else ""
	var rush := plan in ["rush", "rushpulse"]
	if not HYBRIDS.has(plan) and not rush and plan != "opening":
		return ""
	if placed < 3:
		return "tower"
	if levels.energy < (4 if rush else 2):
		return "energy"
	if rush:
		return ""
	if levels.damage < HYBRIDS.get(plan, 2):
		return "damage"
	if plan == "opening":
		return ""
	if placed < 4:
		return "tower"
	for key in ["slow_rate", "slow_strength", "slow_duration"]:
		if levels[key] == 0:
			return key
	return ""


func _tower(placed: int) -> String:
	if config.plan in EARLY_BUYS and placed < 3:
		return EARLY_BUYS[config.plan][placed]
	if config.plan == "frost":
		return FROST[placed % FROST.size()]
	# Replace a Basic at the end of the rotation, preserving all other slots.
	if config.plan == "single" and placed == 3:
		return "pulse"
	if config.plan in ["sparse", "rushpulse"] and placed % 8 == 3:
		return "pulse"
	if HYBRIDS.has(config.plan) and placed % 4 == 3 and (config.plan != "capped" or placed < 8):
		return "pulse"
	return BUILD[placed % BUILD.size()]


func _slow_cap(placed: int, damage: int) -> int:
	if config.plan == "frost" and placed > 0:
		return game.MAX_UPGRADE_LEVEL
	if placed < 4:
		return 0
	if config.plan in ["single", "sparse", "rushpulse", "capped"] or (config.plan == "light" and damage < 4):
		return 1
	return game.MAX_UPGRADE_LEVEL if HYBRIDS.has(config.plan) else 0


func _buy() -> bool:
	var builder = game.get_node("BuildController")
	var priority: Dictionary = PRIORITIES.get(config.plan, PRIORITIES.damage)
	var has_ember := get_nodes_in_group("turrets").any(func(t): return t.turret_type == "ember")
	while true:
		var placed := get_node_count_in_group("turrets") - 1
		var costs := {}
		if placed < positions.size():
			costs.tower = builder.turret_cost()
		var levels: Dictionary = game.upgrade_levels()
		for key in levels:
			if key == "fleetfoot" or key in game.sun_levels or key in game.tide_levels or key in game.storm_levels or key in game.eclipse_levels or key in game.specialist_levels:
				continue # Keep the original benchmark shopping plans comparable.
			if key.begins_with("slow_") and levels[key] >= _slow_cap(placed, levels.damage):
				continue
			if config.plan == "offense" and key in ["health", "proximity"]:
				continue
			if key == "splash" and not has_ember:
				continue
			if levels[key] < game.upgrade_cap(key):
				costs[key] = game.upgrade_cost(key)
		var choice := _opening(placed, levels)
		if choice.is_empty():
			var best := INF
			for key in costs:
				var score: float = costs[key] / priority.get(key, 1.0)
				if score < best:
					choice = key
					best = score
		if choice.is_empty() or game.banked_energy < costs[choice]:
			break
		if choice == "tower":
			var kind := _tower(placed)
			builder.begin_placement(kind)
			if not builder.try_place(positions[placed]):
				push_error("Invalid simulation placement %d" % placed)
				return false
			stats.purchases.append(kind + " tower")
			has_ember = has_ember or kind == "ember"
		elif game.buy_upgrade(choice):
			stats.purchases.append(choice)
		else:
			push_error("Invalid simulation upgrade " + choice)
			return false
	return true


func _watch(node: Node) -> void:
	if BOSSES.has(node.get_script()):
		var boss: String = BOSSES[node.get_script()]
		stats.encounters.append(boss)
		node.defeated.connect(func(): stats.kills.append(boss))
