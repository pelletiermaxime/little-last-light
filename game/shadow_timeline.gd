extends RefCounted

const STRIKE = preload("res://hazards/shadow_strike.gd")
const QUIET_START = preload("res://game/encounter_schedule.gd").QUIET_START
const WAVES := [
	{start = 780.0, interval = 12.0, count = 1, warning = 2.5},
	{start = 810.0, interval = 8.0, count = 1, warning = 2.0},
	{start = 840.0, interval = 10.0, count = 2, warning = 1.8},
	{start = 870.0, interval = 8.0, count = 3, warning = 1.5},
]

var defeated_at := INF
var next_volley: float = WAVES[0].start
var remaining := 0
var next_mark := 0.0
var warning := 0.0


func update(game: Node2D) -> void:
	# Waves follow the night clock. Recovery, dodges and follow-ups use real play time.
	var elapsed: float = game.lantern.elapsed
	if elapsed < defeated_at + 10.0:
		return
	var now: float = game.encounter_time()
	if now >= QUIET_START or elapsed < next_mark:
		return
	if remaining == 0:
		if now < next_volley:
			return
		var index := 0
		while index + 1 < WAVES.size() and now >= WAVES[index + 1].start:
			index += 1
		var wave: Dictionary = WAVES[index]
		warning = wave.warning
		remaining = wave.count
		var end: float = WAVES[index + 1].start if index + 1 < WAVES.size() else QUIET_START
		next_volley = minf(now + wave.interval, end)
		# Skip a volley that cannot finish before the lull, even on short nights.
		if now + (remaining - 1 + warning) / game.night_scale() >= QUIET_START:
			remaining = 0
			next_volley = QUIET_START
			return

	remaining -= 1
	next_mark = elapsed + (1.0 if remaining > 0 else warning + 0.5)
	var strike := STRIKE.new()
	strike.position = game.lantern.position
	strike.warning = warning
	game.add_child(strike)
