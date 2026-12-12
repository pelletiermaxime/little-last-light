extends Node

# Scene-owned players inherit the run's pause state, unlike the menu audio.
@onready var wind: AudioStreamPlayer = $Wind
@onready var fire: AudioStreamPlayer = $Fire
@onready var audio := get_node("/root/GameAudio")
@onready var lantern := get_parent()


func _ready() -> void:
	audio.settings_changed.connect(refresh)


func refresh() -> void:
	if not lantern.running or audio.muted or audio.volume <= 0.0:
		wind.stop()
		fire.stop()
		return
	var master := linear_to_db(audio.volume)
	wind.volume_db = master - 24.0
	fire.volume_db = master + [-19.0, -15.0, -11.0][lantern.brightness]
	fire.pitch_scale = [0.86, 1.0, 1.12][lantern.brightness]
	if AudioServer.get_driver_name() == "Dummy":
		return
	for player in [wind, fire]:
		if not player.playing:
			player.play()
			player.stream_paused = get_tree().paused
