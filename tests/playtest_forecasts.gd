extends SceneTree

# A short tour of the real effects. Only the preview changes the opening cadence.
const NIGHT = preload("res://game/forest_night.gd")
const K = preload("res://game/run_pickups.gd").Kind
const OFFERS := [K.TWIN, K.OVERCHARGE, K.GUARDIAN, K.FIREFLIES, K.THUNDER, K.AFTERGLOW, K.WILDFIRE, K.BLACK_HOLE]
const EVENTS := [NIGHT.Event.SWARM, NIGHT.Event.STAR, NIGHT.Event.SPIRIT, NIGHT.Event.ECLIPSE, NIGHT.Event.BLOOD]
var game
var offer := 0
var encounter := 0
var next_offer := 4.0
var next_event := 10.0


func _initialize() -> void:
	launch.call_deferred()


func launch() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	root.title = "Little Last Light · M25 · No Two Nights Alike"
	game = load("res://main.tscn").instantiate()
	game.save_path = "user://forecast-playtest-%d.json" % OS.get_process_id()
	root.add_child(game)
	current_scene = game
	game.banked_energy = 1200
	game.health_level = 5
	game.configure_lantern()
	game.get_node("BuildController")._update_interface()
	process_frame.connect(_tour)
	if "--codex" in OS.get_cmdline_user_args():
		# Show the original four and leave the eight tour pickups to discover.
		game.pickups.discovered.assign(["KINDLING", "FLARE", "SENTINEL", "STILLNESS"])
		game.encounters.seen.assign({"pursuer": true, "charger": true, "drencher": true, "rainkeeper": true, "snuffer": true})
		for sky in NIGHT.Skies.values():
			game.encounters.seen[NIGHT.forecast_key(sky)] = true
		for kind in EVENTS:
			game.encounters.seen[NIGHT.event_key(kind)] = true
		await process_frame
		var prep = game.get_node("PreparationUI")
		prep.codex_page.select(3)
		prep.open_view(prep.View.CODEX)


func _tour() -> void:
	if paused:
		return
	if game.phase != game.Phase.RUNNING:
		offer = 0
		encounter = 0
		next_offer = 4
		next_event = 10
		return
	var t: float = game.lantern.elapsed
	var pickups = game.pickups
	if offer < OFFERS.size() and t >= next_offer and not pickups.active:
		if pickups._spawn():
			pickups.kind = OFFERS[offer]
			offer += 1
			next_offer = t + 12
			pickups.next_spawn = t + 30
	if encounter < EVENTS.size() and t >= next_event:
		var index := encounter
		if game.night.sky == NIGHT.Skies.METEORS and encounter < 2:
			index = 1 - encounter
		game.night.start_event(EVENTS[index])
		encounter += 1
		next_event = t + game.night.event_length + 5
		game.night.next_event = next_event + 95
