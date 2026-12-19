extends RefCounted

const DEFENSE := preload("res://game/defense_stats.gd")
const ENEMY := preload("res://enemies/enemy.gd")
const FORESTS := preload("res://game/forest_progress.gd")
const TOWER := {"damage": 0.0, "hits": 0, "boost_seconds": 0.0, "seconds": 0.0}
const SOURCE := {"lost": 0.0, "deaths": 0, "kills": 0}

const TOTALS := {
	"runs": 0, "playtime": 0.0, "deaths": 0, "clears": 0, "bosses": 0,
	"kills": 0, "pickups": 0, "lost": 0.0, "healed": 0.0, "blocked": 0.0,
	"damage": 0.0, "longest": 0.0, "most_damage": 0.0, "most_energy": 0.0,
	"most_kills": 0, "most_pickups": 0, "fastest_clear": 0.0,
	"most_healed": 0.0, "most_blocked": 0.0,
	"towers": {}, "sources": {},
}
var data := TOTALS.duplicate(true)
var run_kills := {}
var run_bosses := 0
var run_pickups := 0


func _init() -> void:
	data.by_forest = {}
	for id in FORESTS.REGIONS:
		if FORESTS.REGIONS[id].playable:
			var totals := TOTALS.duplicate(true)
			totals.energy = 0.0
			data.by_forest[id] = totals


func begin() -> void:
	run_kills.clear()
	run_bosses = 0
	run_pickups = 0


func observe(node: Node) -> void:
	# Boss callbacks also cover scripted deaths that skip the regular killed signal.
	if node is ENEMY and not node.has_signal("defeated"):
		node.killed.connect(_on_killed)


func _on_killed(enemy: Node2D) -> void:
	defeat("charger" if enemy.is_in_group("chargers") else enemy.contact_source, false)


func defeat(key: String, boss := true) -> void:
	if boss:
		run_bosses += 1
	run_kills[key] = run_kills.get(key, 0) + 1


# Autosaves include the current night without adding it to the baseline. Fold it
# in once when leaving Results, after the attack that ended the night has returned.
func snapshot(game: Node2D) -> Dictionary:
	if game.phase == game.Phase.PREPARATION:
		return data
	var totals := data.duplicate(true)
	var finished: bool = game.phase == game.Phase.RESULTS
	var id: String = game.last_run.forest if finished else game.forests.current
	var energy: float = game.last_run.energy if finished else game.lantern.energy
	var groups := DEFENSE.totals(game.defense)
	# The combined energy counter already lives in forest progress.
	totals.by_forest[id].energy += energy
	for scope in [totals, totals.by_forest[id]]:
		_add_run(scope, game, groups, energy)
	return totals


func _add_run(totals: Dictionary, game: Node2D, groups: Dictionary, energy: float) -> void:
	var lamp: Node2D = game.lantern
	var taken: Dictionary = lamp.damage_taken
	totals.runs += 1
	totals.playtime += lamp.elapsed
	totals.longest = maxf(totals.longest, lamp.elapsed)
	var kills := 0
	for key in run_kills:
		var row: Dictionary = totals.sources.get_or_add(key, SOURCE.duplicate())
		row.kills += run_kills[key]
		kills += run_kills[key]
	totals.kills += kills
	totals.bosses += run_bosses
	totals.pickups += run_pickups
	totals.most_kills = maxi(totals.most_kills, kills)
	totals.most_pickups = maxi(totals.most_pickups, run_pickups)
	totals.most_healed = maxf(totals.most_healed, taken.healed)
	totals.most_blocked = maxf(totals.most_blocked, taken.blocked)
	if game.phase == game.Phase.RESULTS and game.last_run.victory:
		totals.clears += 1
		if totals.fastest_clear == 0 or lamp.elapsed < totals.fastest_clear:
			totals.fastest_clear = lamp.elapsed
	totals.most_energy = maxf(totals.most_energy, energy)
	for key in ["lost", "healed", "blocked"]:
		totals[key] += taken[key]
	for key in taken.sources:
		var row: Dictionary = totals.sources.get_or_add(key, SOURCE.duplicate())
		row.lost += taken.sources[key].lost
	if not taken.fatal.is_empty():
		totals.deaths += 1
		totals.sources[taken.fatal.source].deaths += 1
	var damage := 0.0
	for kind in groups:
		var entry: Dictionary = groups[kind]
		var row: Dictionary = totals.towers.get_or_add(kind, TOWER.duplicate())
		damage += entry.damage
		row.damage += entry.damage
		row.hits += entry.hits
		if entry.has("boost_seconds"):
			row.boost_seconds += entry.boost_seconds
			row.seconds += entry.count * lamp.elapsed
	totals.damage += damage
	totals.most_damage = maxf(totals.most_damage, damage)


# Statistics are optional. A malformed counter should never cost a player their layout.
func restore(saved: Variant, forests: FORESTS) -> void:
	if saved is Dictionary:
		_restore_totals(data, saved)
	if saved is Dictionary and saved.get("by_forest") is Dictionary:
		for id in data.by_forest:
			if saved.by_forest.get(id) is Dictionary:
				_restore_totals(data.by_forest[id], saved.by_forest[id])
	elif forests.current == FORESTS.WOODS and forests.stored.is_empty():
		# Travelling always stores the previous layout. Only a Woods-only
		# profile can safely attribute its old combined counters to one forest.
		var woods: Dictionary = data.by_forest[FORESTS.WOODS]
		if saved is Dictionary:
			_restore_totals(woods, saved)
		woods.energy = forests.lifetime


func _restore_totals(target: Dictionary, saved: Dictionary) -> void:
	_restore_numbers(target, saved)
	for group in ["towers", "sources"]:
		if saved.get(group) is not Dictionary:
			continue
		for key in saved[group]:
			if saved[group][key] is Dictionary:
				var row := (TOWER if group == "towers" else SOURCE).duplicate()
				_restore_numbers(row, saved[group][key])
				target[group][key] = row


func _restore_numbers(target: Dictionary, saved: Dictionary) -> void:
	for key in target:
		var value = saved.get(key)
		if (value is int or value is float) and is_finite(value) and value >= 0 and value < 1e18:
			if target[key] is int:
				target[key] = int(value)
			elif target[key] is float:
				target[key] = float(value)
