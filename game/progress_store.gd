extends RefCounted


static func build_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.1"))


static func minor_version(version: String) -> String:
	# Numbered 1.0 alphas share progress without seeding the stable release.
	if version.begins_with("1.0.0-alpha."):
		var number := version.trim_prefix("1.0.0-alpha.")
		if number.is_valid_int() and number.to_int() > 0 and str(number.to_int()) == number:
			return "1.0-alpha"
		return ""
	var parts := version.split(".")
	if parts.size() != 3:
		return ""
	for part in parts:
		if not part.is_valid_int() or part.to_int() < 0 or str(part.to_int()) != part:
			return ""
	return parts[0] + "." + parts[1]


static func same_board(first: String, second: String) -> bool:
	if first == second:
		return not first.is_empty()
	var board := minor_version(first)
	return not board.is_empty() and board == minor_version(second)


static func slot_path(profile: String, editor: bool) -> String:
	var board := minor_version(build_version())
	if board.is_empty():
		board = "local"
	return profile.get_basename() + ("-editor-" if editor else "-") + board + ".json"


static func _layout(game: Node2D) -> Dictionary:
	var positions: Array = []
	var purchase_costs: Array = []
	var turret_types: Array = []
	var size: Vector2 = game.get_arena_rect().size
	for turret in game.get_tree().get_nodes_in_group("turrets"):
		var point: Vector2 = turret.position / size
		positions.append([point.x, point.y])
		purchase_costs.append(turret.purchase_cost)
		turret_types.append(turret.turret_type)
	return {"turrets": positions, "turret_costs": purchase_costs, "turret_types": turret_types,
		"tower_credit": game.forests.tower_credit,
		"version_bests": game.version_bests, "version_clears": game.version_clears,
		"best_time": game.best_time, "legacy_best_time": game.legacy_best_time}


static func switch_layout(game: Node2D, id: String) -> void:
	var forests = game.forests
	if id == forests.current:
		return
	forests.stored[forests.current] = _layout(game)
	forests.current = id
	_restore_layout(game, forests.stored.get(id, _starter_layout(game)))
	forests.stored.erase(id)


static func _starter_layout(game: Node2D) -> Dictionary:
	var size: Vector2 = game.get_arena_rect().size
	var starter := (size * 0.5 + Vector2(80, 0)) / size
	return {"turrets": [[starter.x, starter.y]], "best_time": 0.0}


static func save_progress(game: Node2D) -> bool:
	if not game.save_is_readable:
		# An intentionally emptied file is a fresh profile, not corrupt data to protect.
		if not FileAccess.file_exists(game.save_path) or FileAccess.get_file_as_string(game.save_path).strip_edges().is_empty():
			game.save_is_readable = true
		else:
			return false
	# Include current earnings without banking them twice in the live game.
	var data := _layout(game)
	data.version = 1
	data.energy = game.banked_energy + game.lantern.energy
	data.lifetime_energy = game.forests.lifetime + game.lantern.energy
	data.statistics = game.statistics.snapshot(game)
	data.forest = game.forests.current
	data.other_forests = game.forests.stored
	data.dawn_seals = game.forests.cleared.keys()
	data.unlocked_towers = game.unlocked_towers
	data.leaderboard = game.leaderboard_profile
	data.upgrades = game.upgrade_levels()
	data.pulse_effect = game.pulse_effect
	data.discovered_powerups = game.pickups.discovered
	data.encountered = game.encounters.seen.keys()
	data.assists = game.assists
	data.damage_taken_factor = game.damage_taken_factor
	data.assisted_progress = game.assisted_progress
	data.game_version = build_version()
	if not write_atomic(game.save_path, data):
		game.save_message = "Could not save progress. Keep this window open and retry."
		return false
	game.save_message = ""
	return true


static func reset_progress(game: Node2D) -> bool:
	if game.phase != game.Phase.PREPARATION:
		return false
	# Replace the save atomically before changing live state. This explicit reset
	# also permits recovery from a previously unreadable save.
	var fresh := _starter_layout(game)
	fresh.version = 1
	fresh.energy = 0
	if not write_atomic(game.save_path, fresh):
		return false
	game.call_deferred("_restart_after_reset")
	return true


static func load_progress(game: Node2D) -> void:
	var path: String = game.save_path
	# Import a matching legacy save once, leaving the original intact for rollback.
	# An existing slot (including a reset or unreadable one) always takes priority.
	if not FileAccess.file_exists(path):
		path = game.profile_path
	if not FileAccess.file_exists(path):
		return
	var contents := FileAccess.get_file_as_string(path)
	if contents.strip_edges().is_empty():
		# Same starting state as a missing save; the next save creates valid JSON.
		return
	var parser := JSON.new()
	var error := parser.parse(contents)
	if error == OK and parser.data is Dictionary:
		var saved_version: Variant = parser.data.get("game_version", "")
		if saved_version is String and not same_board(saved_version, build_version()):
			return
	if error != OK or not is_valid(parser.data, game):
		game.save_is_readable = false
		game.save_message = "Save could not be read; original file preserved. This session will not save."
		return
	var data: Dictionary = parser.data
	var encountered = data.get("encountered", [])
	if encountered is Array:
		for key in encountered:
			if key is String:
				game.encounters.seen[key] = true
	var discoveries = data.get("discovered_powerups", [])
	if discoveries is Array:
		for key in discoveries:
			if key is String and game.pickups.Kind.has(key) and key not in game.pickups.discovered:
				game.pickups.discovered.append(key)
	game.assists.merge(data.get("assists", {}), true)
	game.damage_taken_factor = float(data.get("damage_taken_factor", 1.0))
	game.assists.reduced_damage = game.damage_taken_factor != 1.0
	game.assisted_progress = data.get("assisted_progress", false) or game.assists.values().has(true)
	# Retire the prototype speed toggle while retaining its assisted history.
	game.assists.erase("slow_game")
	game.banked_energy = float(data.energy)
	var upgrades: Dictionary = data.get("upgrades", {})
	game.damage_level = int(upgrades.get("damage", 0))
	game.fire_rate_level = int(upgrades.get("fire_rate", 0))
	game.health_level = int(upgrades.get("health", 0))
	# Retire alpha ranks 11–15. Refund to the bank without earning forest progress.
	var saved_income := int(upgrades.get("energy", 0))
	game.energy_level = mini(saved_income, game.upgrade_cap("energy"))
	for level in range(game.energy_level, saved_income):
		game.banked_energy += game._price("energy", level) * (0.5 if game.assists.cheap_upgrades else 1.0)
	game.proximity_level = int(upgrades.get("proximity", 0))
	game.fleetfoot_level = int(upgrades.get("fleetfoot", 0))
	game.splash_level = int(upgrades.get("splash", 0))
	for kind in game.specialist_levels:
		game.specialist_levels[kind] = int(upgrades.get(kind, 0))
	game.unlocked_towers.assign(data.get("unlocked_towers", []))
	for kind in game.tide_levels:
		game.tide_levels[kind] = int(upgrades.get(kind, 0))
	for kind in game.storm_levels:
		game.storm_levels[kind] = int(upgrades.get(kind, 0))
	for kind in game.sun_levels:
		game.sun_levels[kind] = int(upgrades.get(kind, 0))
	for kind in game.coil_levels:
		game.coil_levels[kind] = int(upgrades.get(kind, 0))
	for kind in game.eclipse_levels:
		game.eclipse_levels[kind] = int(upgrades.get(kind, 0))
	game.pulse_effect = data.get("pulse_effect", "freeze")
	for kind in game.slow_levels:
		game.slow_levels[kind] = int(upgrades.get(kind, 0))
	var forests = game.forests
	forests.current = data.get("forest", forests.WOODS)
	forests.stored = data.get("other_forests", {})
	for id in data.get("dawn_seals", []):
		forests.cleared[id] = true
	_restore_layout(game, data)
	if game.version_clears.has(game.game_version):
		forests.cleared[forests.current] = true
	forests.lifetime = data.get("lifetime_energy", 0.0)
	game.statistics.restore(data.get("statistics"), forests)
	game.leaderboard_profile = data.get("leaderboard", {"token": "", "username": "", "pending": {}})
	if game.assisted_progress or (not game.leaderboard_profile.pending.is_empty() and not same_board(game.leaderboard_profile.pending.version, game.game_version)):
		game.leaderboard_profile.pending = {}
	game.summary = "Welcome back. Your energy and turret layout are ready.\nBest run: %ds" % int(game.best_time)


static func _restore_layout(game: Node2D, data: Dictionary) -> void:
	game.forests.tower_credit = float(data.get("tower_credit", 0))
	# A legacy record's release cannot be inferred; preserve it separately.
	game.legacy_best_time = float(data.get("legacy_best_time", data.best_time if not data.has("version_bests") else 0.0))
	game.version_bests = data.get("version_bests", {})
	game.version_clears = data.get("version_clears", {})
	# Restore the best survival and fastest clear across patches. Pending uploads
	# keep the exact version and layout of the run that earned them.
	game.best_time = 0.0
	for version in game.version_bests:
		if same_board(version, game.game_version):
			game.best_time = maxf(game.best_time, game.version_bests[version])
	var fastest := 0.0
	for version in game.version_clears:
		if same_board(version, game.game_version):
			var elapsed := float(game.version_clears[version])
			if fastest == 0.0 or elapsed < fastest:
				fastest = elapsed
	if fastest > 0.0:
		game.version_clears[game.game_version] = fastest
	for turret in game.get_tree().get_nodes_in_group("turrets"):
		turret.remove_from_group("turrets")
		turret.queue_free()
	for index in range(data.turrets.size()):
		var coordinates: Array = data.turrets[index]
		var kind: String = data.turret_types[index] if data.has("turret_types") else "damage"
		var turret := game.turret_scene(kind).instantiate() as Node2D
		turret.purchase_cost = game.forests.saved_price(data, index)
		game.configure_turret(turret)
		game.add_child(turret)
		turret.position = Vector2(coordinates[0], coordinates[1]) * game.get_arena_rect().size


static func is_valid(data: Variant, game: Node2D) -> bool:
	if not data is Dictionary or data.get("version") != 1:
		return false
	if not data.get("game_version", "") is String:
		return false
	if not data.get("assisted_progress", false) is bool or not data.get("assists", {}) is Dictionary:
		return false
	for kind in game.assists:
		if not data.get("assists", {}).get(kind, false) is bool:
			return false
	if data.get("damage_taken_factor", 1.0) not in game.DAMAGE_FACTORS:
		return false
	var upgrades = data.get("upgrades", {})
	if not upgrades is Dictionary or not game.PULSE_EFFECTS.has(data.get("pulse_effect", "freeze")):
		return false
	var unlocked = data.get("unlocked_towers", [])
	if not unlocked is Array or unlocked.any(func(id): return id not in game.BOSS_TOWERS):
		return false
	for kind in game.UPGRADE_BASE_COSTS:
		var level = upgrades.get(kind, 0)
		if not _is_finite_number(level):
			return false
		var saved_cap: int = 15 if kind == "energy" else game.upgrade_cap(kind)
		if level < 0 or level > saved_cap or level != floor(level):
			return false
		if kind in game.tide_levels and level > 0 and "tidecaller" not in unlocked:
			return false
		if kind in game.sun_levels and level > 0 and "sunspire" not in unlocked:
			return false
		if kind in game.coil_levels and level > 0 and "cindercoil" not in unlocked:
			return false
		if kind in game.eclipse_levels and level > 0 and "eclipse" not in unlocked:
			return false
		if kind in game.storm_levels and level > 0 and "stormglass" not in unlocked:
			return false
	var profile = data.get("leaderboard", {"token": "", "username": "", "pending": {}})
	if not profile is Dictionary or not profile.get("token") is String or not profile.get("username") is String or not profile.get("pending") is Dictionary:
		return false
	if not profile.token.is_empty():
		var token_pattern := RegEx.new()
		token_pattern.compile("^[a-f0-9]{64}$")
		if token_pattern.search(profile.token) == null:
			return false
	var pending: Dictionary = profile.pending
	if not pending.is_empty():
		var duration = pending.get("durationMs")
		if not pending.get("version") is String or not (duration is int or duration is float):
			return false
		if not is_finite(float(duration)) or duration < 1 or duration != floor(duration):
			return false
		if pending.has("clearTimeMs"):
			var clear_time = pending.clearTimeMs
			if not _is_finite_number(clear_time) or clear_time < game.encounters.final_boss_time * 1000 or clear_time != floor(clear_time) or duration != game.encounters.final_boss_time * 1000:
				return false
		for key in ["energyEarned", "energyInvested", "totalEnergy"]:
			if pending.has(key):
				var value = pending[key]
				if not _is_finite_number(value) or value < 0:
					return false
		if pending.has("turretLayout") and not valid_run_layout(pending.turretLayout):
			return false
	var lifetime = data.get("lifetime_energy", 0)
	if not _is_finite_number(lifetime) or lifetime < 0:
		return false
	var regions: Dictionary = game.forests.REGIONS
	var current = data.get("forest", game.forests.WOODS)
	if not regions.has(current) or not regions[current].playable or lifetime < regions[current].gate:
		return false
	var saved = data.get("other_forests", {})
	if not saved is Dictionary or saved.has(current) or not data.get("dawn_seals", []) is Array:
		return false
	for id in data.get("dawn_seals", []):
		if not id is String or not regions.has(id):
			return false
	for id in saved:
		if not regions.has(id) or not saved[id] is Dictionary or not _valid_layout(saved[id], game, unlocked):
			return false
	return _is_finite_number(data.get("energy")) and data.energy >= 0 and _valid_layout(data, game, unlocked)


static func _valid_layout(data: Dictionary, game: Node2D, unlocked: Array) -> bool:
	var credit = data.get("tower_credit", 0)
	if not _is_finite_number(credit) or credit < 0 or credit != floorf(credit):
		return false
	var records = data.get("version_bests", {})
	var clears = data.get("version_clears", {})
	if not clears is Dictionary or not records is Dictionary:
		return false
	for clear_time in clears.values():
		if not _is_finite_number(clear_time) or clear_time < game.encounters.final_boss_time:
			return false
	for record in records.values():
		if not _is_finite_number(record) or record < 0:
			return false
	for value in [data.get("best_time"), data.get("legacy_best_time", 0.0)]:
		if not (value is float or value is int):
			return false
		if not is_finite(float(value)) or value < 0:
			return false
	var positions = data.get("turrets")
	if not positions is Array or positions.is_empty():
		return false
	if data.has("turret_types"):
		var types = data.turret_types
		if not types is Array or types.size() != positions.size() or types[0] != "damage":
			return false
		for kind in types:
			if kind not in ["damage", "pulse", "sniper", "ember"] and kind not in unlocked:
				return false
	if data.has("turret_costs"):
		var costs = data.turret_costs
		if not costs is Array or costs.size() != positions.size():
			return false
		for index in range(costs.size()):
			var cost = costs[index]
			if not _is_finite_number(cost):
				return false
			# Preserve historical paid prices as well as the new 25-energy ladder.
			if (index == 0 and cost != 0) or (index > 0 and (cost < 20 or cost != floorf(cost))):
				return false
	for point in positions:
		if not point is Array or point.size() != 2:
			return false
		for value in point:
			if not (value is float or value is int):
				return false
			if not is_finite(float(value)) or value < 0.0 or value > 1.0:
				return false
	return true


static func valid_run_layout(layout: Variant) -> bool:
	if not layout is Dictionary or not layout.get("turrets") is Array:
		return false
	if layout.has("upgrades"):
		if not layout.upgrades is Dictionary:
			return false
		for key in ["damage", "fireRate", "health"]:
			var level = layout.upgrades.get(key)
			if not _is_finite_number(level) or level < 0 or level != floor(level):
				return false
	for key in ["width", "height"]:
		var size = layout.get(key)
		if not _is_finite_number(size) or size <= 0:
			return false
	for point in layout.turrets:
		if not point is Dictionary:
			return false
		if point.has("type") and point.type not in ["damage", "pulse", "sniper", "ember", "tidecaller", "stormglass", "eclipse", "cindercoil", "sunspire"]:
			return false
		for key in ["x", "y"]:
			var value = point.get(key)
			if not _is_finite_number(value) or value < 0 or value > 1:
				return false
	return true


static func write_atomic(path: String, data: Dictionary) -> bool:
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	var error := file.get_error()
	file.close()
	return error == OK and DirAccess.rename_absolute(path + ".tmp", path) == OK


static func _is_finite_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))
