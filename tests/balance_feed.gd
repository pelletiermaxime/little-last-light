extends RefCounted
## One fixed-step headless game per lane. Only the newest frame is kept
## in the disposable profile, so a slow viewer cannot build up a queue.
const BOT = preload("res://tests/balance_bot.gd")
const DRENCHER = preload("res://bosses/water_boss.gd")
var clock: String
var output: String
var tick := 0
var target := 0
var earnings := 0.0
var wins := 0
var stopped := false


static func publish(path: String, data: Variant) -> void:
	var temp := path + ".part"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return
	file.store_var(data)
	file.close()
	DirAccess.rename_absolute(temp, path)


static func read(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	return file.get_var() if file else null


func _init(config: Dictionary) -> void:
	clock = config.clock
	output = clock + str(int(config.lane))


func _wait(night: int, finished: bool) -> bool:
	while true:
		var command = read(clock)
		if command == null or command.night < 0:
			stopped = true
			return false
		if finished and command.night > night:
			tick = 0
			target = 0
			return true
		if not finished and command.night == night:
			if command.finish:
				return false
			if command.tick > tick:
				target = command.tick
				return true
		OS.delay_msec(5 if finished or command.paused else 1)
	return false


func step(game, bot, stats: Dictionary) -> bool:
	if tick >= target:
		publish(output, _snapshot(game, bot, stats))
		if not _wait(stats.night, false):
			return false
	tick += 1
	return true


func finish(game, bot, stats: Dictionary, last: bool) -> void:
	var frame := _snapshot(game, bot, stats)
	earnings += stats.energy
	if game.last_run.victory:
		wins += 1
	frame.total = earnings
	frame.wins = wins
	frame.energy = stats.energy
	frame.outcome = stats.outcome
	frame.run = {"defense":game.last_run.defense, "duration":stats.seconds}
	publish(output, frame)
	if not last:
		_wait(stats.night, true)


func _snapshot(game, bot, stats: Dictionary) -> Dictionary:
	var lamp = game.lantern
	var tree: SceneTree = game.get_tree()
	var frame := {
		"tick":tick, "night":stats.night, "sky":stats.sky, "seconds":lamp.elapsed,
		"hp":lamp.health, "max_hp":lamp.max_health, "light":lamp.brightness, "point":lamp.position,
		"energy":lamp.energy, "total":earnings + lamp.energy, "wins":wins, "action":bot.action,
		"towers":[], "enemies":[], "zones":[], "lines":[], "drops":PackedVector2Array(),
		"outcome":"", "boss":"", "pickup":-1,
	}
	# The viewer waits for tick zero from all four workers before advancing.
	if tick == 0:
		frame.build = stats.build
	for tower in tree.get_nodes_in_group("turrets"):
		frame.towers.append([tower.position, tower.turret_type, tower.boosted])
	var pickups = game.pickups
	if is_instance_valid(pickups.sentinel):
		frame.towers.append([pickups.sentinel.position, "sentinel", false])
	if pickups.active:
		frame.pickup = pickups.kind
		frame.location = pickups.pickup_position
	for enemy in tree.get_nodes_in_group("enemies"):
		if enemy.is_queued_for_deletion():
			continue
		var kind: int = enemy._mantle()
		if enemy is BOT.CHARGER:
			kind = 3
			if enemy.state == BOT.CHARGER.State.WARNING:
				frame.lines.append([enemy.position, enemy.position + enemy.heading * enemy.charge_duration * enemy.charge_speed])
		elif enemy is DRENCHER:
			kind = 4
		elif enemy is BOT.KEEPER:
			kind = 5
			if enemy.attack == BOT.KEEPER.Attack.WARNING:
				frame.zones.append([enemy.mark, enemy.POOL_RADIUS, 0])
			for pool in enemy.rain_pools:
				frame.zones.append([pool.point, enemy.POOL_RADIUS, 1])
		elif enemy is BOT.SNUFFER:
			kind = 6
			if enemy.attack == BOT.SNUFFER.Attack.VOLLEY_WARNING:
				frame.lines.append([enemy.position, lamp.position])
		if kind >= 4:
			frame.boss = ["Drencher", "Rainkeeper", "Snuffer"][kind - 4] + "  %d%%" % ceili(100.0 * enemy.health / enemy.max_health)
		frame.enemies.append([enemy.position, kind, enemy.heading.angle()])
	for hazard in tree.get_nodes_in_group("hazards"):
		if hazard is BOT.STRIKE and not hazard.fired:
			frame.zones.append([hazard.position, hazard.RADIUS, 2])
		elif hazard is BOT.TRAIL:
			for puddle in hazard.puddles:
				frame.zones.append([puddle.point, hazard.RADIUS, 1])
		elif hazard is BOT.DROP:
			frame.drops.append(hazard.position)
	return frame
