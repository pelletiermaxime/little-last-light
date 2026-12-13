extends RefCounted

# Distances are fractions of the visible clearing. A gust travels across it,
# whereas an animal stays in one place even when the lantern moves.
const CANOPY := [&"leaves", &"gust", &"branch", &"twig"]
var rng := RandomNumberGenerator.new()
var audio
var game
var wait := 0.0
var last := &""
var side := 0.0
var answer := false
var gust_duration := 0.0
var gust_time := 0.0


func _init(mixer: Node, main: Node) -> void:
	audio = mixer
	game = main


func reset() -> void:
	wait = rng.randf_range(2.0, 4.5)
	last = &""
	answer = false
	gust_duration = 0.0


func advance(delta: float) -> void:
	if gust_duration > 0.0:
		gust_time += delta
		var fraction := smoothstep(0.0, gust_duration, gust_time)
		audio.players[&"gust"].position = _point(lerpf(side, -side, fraction))
		if gust_time >= gust_duration or not audio.active.has(&"gust"):
			gust_duration = 0.0

	wait -= delta
	if wait > 0.0:
		return
	var time: float = game.encounter_time()
	var director = game.encounters
	# Even the longest gust at its lowest pitch must end before the hush.
	if time >= 870.0 - 7.0 / game.night_scale() or director.final_boss_spawned:
		wait = INF
		return
	var arrival: bool = audio.active.has(&"drencher") or audio.active.has(&"rainkeeper")
	var weather = game.clearing.weather
	if weather.hush > 0.0 or weather.rest > 0.2 or arrival or audio.duck_left > 0.0 or director.ENCOUNTER_SCHEDULE.period(time) == "Pressure":
		answer = false
		wait = rng.randf_range(3.0, 6.0)
		return
	var wildlife := 1.0 - smoothstep(150.0, director.RAINKEEPER_TIME, time)
	var cue := _choose(wildlife)
	var direction := -side
	if cue != &"reply":
		direction = rng.randf_range(0.55, 0.94) * (-1 if rng.randf() < 0.5 else 1)
	answer = false
	if not play_event(cue, direction):
		wait = rng.randf_range(3.0, 6.0)
		return
	answer = cue == &"owl" and rng.randf() < 0.48 * wildlife
	var gap := rng.randf_range(1.3, 3.0) if answer else rng.randf_range(3.5, 9.0) + (1.0 - wildlife) * 4.0
	wait = audio.active[cue] + gap


func _choose(wildlife: float) -> StringName:
	if answer and wildlife > 0.0:
		return &"reply"
	if rng.randf() < 0.57 * wildlife:
		if last == &"owl" or last == &"reply":
			return &"crickets"
		return &"owl" if last == &"crickets" or rng.randf() < 0.47 else &"crickets"
	var choices := CANOPY.duplicate()
	choices.erase(last)
	return choices[rng.randi_range(0, choices.size() - 1)]


func _point(offset: float) -> Vector2:
	var rect: Rect2 = audio.get_viewport().get_visible_rect()
	return rect.get_center() + Vector2(offset * rect.size.x * 0.5, 0.0)


func play_event(cue: StringName, direction: float) -> bool:
	for other in audio.FOREST:
		if audio.active.has(other):
			return false
	if not audio.play(cue, _point(direction), rng.randf_range(0.92, 1.06)):
		return false
	last = cue
	side = direction
	if cue == &"gust":
		gust_duration = audio.active[cue]
		gust_time = 0.0
	return true
