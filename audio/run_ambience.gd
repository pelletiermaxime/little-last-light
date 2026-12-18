extends Node

# Scene-owned players inherit the run's pause state, unlike the menu audio.
@onready var wind: AudioStreamPlayer = $Wind
@onready var fire: AudioStreamPlayer = $Fire
@onready var audio := get_node("/root/GameAudio")
@onready var lantern := get_parent()
@onready var forest := preload("res://audio/forest_ambience.gd").new(audio, lantern.get_parent())

# A quiet bed only at Medium and High. Low leaves the wind alone between sparks.
const BED := [0.0, 0.075, 0.22]
const INTERVAL := [3.0, 1.15, 0.575]
const CRACKLE := [0.20, 0.27, 0.37]
const FLUTTER := 0.32

var rng := RandomNumberGenerator.new()
var previous_position: Vector2
var previous_velocity := Vector2.ZERO
var flutter_left := 0.0
var next_crackle := 0.0
var crackle_left := 0.0
var brightness := -1
var wick_gain := 0.0


func _ready() -> void:
	audio.settings_changed.connect(refresh)
	set_physics_process(false)


func refresh() -> void:
	var level: float = audio.gain(&"ambience")
	if not lantern.running or level <= 0.0:
		set_physics_process(false)
		previous_velocity = Vector2.ZERO
		flutter_left = 0.0
		crackle_left = 0.0
		brightness = -1
		wind.stop()
		fire.stop()
		return
	var master := linear_to_db(level)
	_mix_wind()
	if brightness == -1:
		forest.reset()
		var game = lantern.get_parent()
		wind.pitch_scale = 1.0
		if game.forests.current == game.forests.GROVE:
			forest.wait = INF
			wind.pitch_scale = 0.73
	if brightness != lantern.brightness:
		brightness = lantern.brightness
		crackle_left = 0.0
		next_crackle = INTERVAL[brightness] * 0.4
	wick_gain = db_to_linear(master + [-16.0, -13.0, -11.0][brightness])
	fire.pitch_scale = [0.90, 1.0, 1.10][brightness]
	previous_position = lantern.position
	_mix_wick()
	set_physics_process(true)
	if AudioServer.get_driver_name() == "Dummy":
		return
	for player in [wind, fire]:
		if not player.playing:
			player.play()
			player.stream_paused = get_tree().paused


func _mix_wind() -> void:
	var weather = lantern.get_parent().clearing.weather
	var draft: float = weather.wind_gain * (1.0 + 1.6 * absf(weather.gust))
	wind.volume_db = linear_to_db(audio.gain(&"ambience") * draft) - 24.0


func _physics_process(delta: float) -> void:
	forest.advance(delta)
	_mix_wind()
	# A sudden draft lifts the flame. Steady walking lets it settle again.
	var step := maxf(0.001, lantern.move_speed * delta)
	var velocity: Vector2 = ((lantern.position - previous_position) / step).limit_length()
	previous_position = lantern.position
	flutter_left = maxf(0.0, flutter_left - delta)
	if flutter_left == 0.0 and velocity.length() > 0.3 and velocity.distance_to(previous_velocity) > 0.55:
		flutter_left = FLUTTER
	previous_velocity = velocity

	next_crackle -= delta
	crackle_left = maxf(0.0, crackle_left - delta)
	if next_crackle <= 0.0:
		# Keep audio randomness separate from the encounter sequence.
		next_crackle = INTERVAL[brightness] * rng.randf_range(0.7, 1.3)
		crackle_left = CRACKLE[brightness]
	_mix_wick()


func _mix_wick() -> void:
	var spark: float = crackle_left / CRACKLE[brightness]
	var draft := flutter_left / FLUTTER
	var accent := maxf(spark, draft)
	if lantern.health <= lantern.max_health * 0.25:
		# The flame briefly catches as it recovers from each visible dip.
		var phase: float = lantern.elapsed * 12.0
		var catch_light := pow(maxf(0.0, sin(phase - 1.65)), 6)
		accent = maxf(accent * 0.48, catch_light)
	var bed: float = BED[brightness]
	fire.volume_linear = wick_gain * lerpf(bed, 1.0, accent)
