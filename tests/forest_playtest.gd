extends Node

# Give every sound a little space before normal gameplay and random timing.
const CUES := [
	[1.5, &"owl", -0.8],
	[6.1, &"reply", 0.85],
	[10.2, &"leaves", 0.55],
	[15.0, &"twig", -0.7],
	[18.0, &"gust", -0.95],
	[25.6, &"branch", 0.65],
	[30.5, &"crickets", -0.45],
]
var index := 0
@onready var game := get_parent()


func _enter_tree() -> void:
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	ProjectSettings.set_setting("leaderboard/api_url", "")
	var display := get_node("/root/DisplaySettings")
	var sound := get_node("/root/GameAudio")
	display.settings_path = "user://forest-playtest-display.cfg"
	sound.settings_path = "user://forest-playtest-audio.cfg"
	display.load_settings()
	sound.load_settings()


func _ready() -> void:
	get_window().title = "Little Last Light · M20.1 · Forest listening walk"


func _process(_delta: float) -> void:
	if game.phase != game.Phase.RUNNING:
		index = 0
		return
	if index > CUES.size():
		return
	var forest = game.lantern.get_node("Ambience").forest
	var elapsed: float = game.lantern.elapsed
	if elapsed >= 40.0:
		game.set_process(true)
		forest.reset()
		index = CUES.size() + 1
		return
	# Main drives encounters and autosaves. Leave movement, pause and wick live.
	game.set_process(false)
	game.pickups.next_spawn = 52.0
	forest.wait = INF
	if index < CUES.size() and elapsed >= CUES[index][0]:
		forest.play_event(CUES[index][1], CUES[index][2])
		index += 1
