extends Node

signal settings_changed
signal cue_played(cue: StringName)

# Stream, gain in dB and minimum interval in seconds. One voice per cue means
# simultaneous copies of the same tower never multiply the peak level.
const SOUNDS := {
	&"navigate": [preload("res://audio/kenney/interface/click_003.ogg"), -16.0, 0.08],
	&"confirm": [preload("res://audio/kenney/interface/confirmation_001.ogg"), -10.0, 0.0],
	&"back": [preload("res://audio/kenney/interface/back_001.ogg"), -12.0, 0.0],
	&"place": [preload("res://audio/kenney/impact/impactWood_medium_000.ogg"), -10.0, 0.0],
	&"rain": [preload("res://audio/kenney/scifi/slime_000.ogg"), -14.0, 0.0],
	&"damage": [preload("res://audio/kenney/impact/impactPunch_heavy_000.ogg"), -12.0, 0.25],
	&"upgrade": [preload("res://audio/kenney/interface/glass_001.ogg"), -12.0, 0.0],
	&"brightness": [preload("res://audio/kenney/interface/toggle_001.ogg"), -14.0, 0.0],
	&"shot": [preload("res://audio/night/shot.ogg"), -14.0, 0.12],
	&"pulse": [preload("res://audio/night/pulse.ogg"), -18.0, 0.27],
	&"charge": [preload("res://audio/night/charge.ogg"), -19.0, 0.30],
	&"watchlight": [preload("res://audio/night/watchlight.ogg"), -14.0, 0.23],
	&"coal": [preload("res://audio/night/coal.ogg"), -14.0, 0.22],
	&"burst": [preload("res://audio/night/burst.ogg"), -13.0, 0.20],
	&"tide": [preload("res://audio/night/tide.ogg"), -23.0, 0.88],
	&"coil_rumble": [preload("res://audio/night/coil_rumble.ogg"), -14.0, 1.6],
	&"solar_lance": [preload("res://audio/night/solar_lance.ogg"), -16.0, 1.0],
	&"solar_vent": [preload("res://audio/night/solar_vent.ogg"), -20.0, 0.6],
	&"coil_sweep": [preload("res://audio/night/coil_sweep.ogg"), -16.0, 0.5],
	&"eclipse_cast": [preload("res://audio/night/eclipse_cast.ogg"), -18.0, 0.55],
	&"eclipse_pull": [preload("res://audio/night/eclipse_pull.ogg"), -18.0, 0.78],
	&"stormglass": [preload("res://audio/night/stormglass.ogg"), -17.0, 1.5],
	&"storm_cast": [preload("res://audio/night/storm_cast.ogg"), -19.0, 0.36],
	&"storm_arc": [preload("res://audio/night/storm_arc.ogg"), -19.0, 0.28],
	&"storm_jump": [preload("res://audio/night/storm_jump.ogg"), -22.0, 0.075],
	&"bolt": [preload("res://audio/night/bolt.ogg"), -18.0, 0.14],
	&"lightning": [preload("res://audio/night/lightning.ogg"), -12.0, 0.28],
	&"hit": [preload("res://audio/night/hit.ogg"), -21.0, 0.10],
	&"pop": [preload("res://audio/night/pop.ogg"), -18.0, 0.13],
	&"pickup": [preload("res://audio/night/pickup.ogg"), -11.0, 0.18],
	&"kindling": [preload("res://audio/night/kindling.ogg"), -11.0, 0.32],
	&"flare": [preload("res://audio/night/flare.ogg"), -10.0, 0.32],
	&"stillness": [preload("res://audio/night/stillness.ogg"), -13.0, 0.35],
	&"track": [preload("res://audio/night/track.ogg"), -14.0, 0.13],
	&"rain_warning": [preload("res://audio/night/rain_warning.ogg"), -12.0, 0.12],
	&"drencher": [preload("res://audio/night/drencher.ogg"), -10.0, 1.00],
	&"rainkeeper": [preload("res://audio/night/rainkeeper.ogg"), -10.0, 1.00],
	&"snuffer": [preload("res://audio/night/snuffer.ogg"), -9.0, 1.00],
	&"collapse": [preload("res://audio/night/collapse.ogg"), -9.0, 0.30],
	&"extinguish": [preload("res://audio/night/extinguish.ogg"), -10.0, 0.00],
	&"dawn": [preload("res://audio/night/dawn.ogg"), -9.0, 0.00],
	&"morning": [preload("res://audio/forest/morning.ogg"), -20.0, 0.0],
	&"moonlight": [preload("res://audio/forest/moonlight.ogg"), -21.0, 0.0],
	&"owl": [preload("res://audio/forest/owl.ogg"), -19.0, 0.0],
	&"reply": [preload("res://audio/forest/reply.ogg"), -22.0, 0.0],
	&"crickets": [preload("res://audio/forest/crickets.ogg"), -23.0, 0.0],
	&"leaves": [preload("res://audio/forest/leaves.ogg"), -17.0, 0.0],
	&"gust": [preload("res://audio/forest/gust.ogg"), -16.0, 0.0],
	&"branch": [preload("res://audio/forest/branch.ogg"), -12.0, 0.0],
	&"twig": [preload("res://audio/forest/twig.ogg"), -10.0, 0.0],
	&"drip": [preload("res://audio/forest/drip.ogg"), -19.0, 0.0],
}
const MAX_VOICES := 12
const INTERFACE := [&"navigate", &"confirm", &"back", &"place", &"upgrade"]
const MUSIC := [&"drencher", &"rainkeeper", &"snuffer", &"dawn"]
const WARNINGS := [&"track", &"rain_warning", &"rain", &"damage"]
const LOCAL := [&"shot", &"pulse", &"charge", &"watchlight", &"coal", &"burst", &"tide", &"coil_rumble", &"coil_sweep", &"solar_lance", &"solar_vent", &"eclipse_cast", &"eclipse_pull", &"stormglass", &"storm_cast", &"storm_arc", &"storm_jump", &"bolt", &"hit", &"pop"]
const FOREST := [&"owl", &"reply", &"crickets", &"leaves", &"gust", &"branch", &"twig", &"drip"]
const POSITIONAL := LOCAL + FOREST + [&"track", &"rain_warning", &"rain", &"pickup", &"lightning"]
const DEFAULT_MIX := {&"effects": 1.0, &"music": 1.0, &"ambience": 1.0, &"interface": 1.0}
const AMBIENCE_GAIN := 0.85
var mix := DEFAULT_MIX.duplicate()
var players: Dictionary = {}
var cooldowns: Dictionary = {}
var active: Dictionary = {}
var volume: float = 0.5
var muted := false
var settings_path := "user://audio-settings.cfg"
var rng := RandomNumberGenerator.new()
var duck_left := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for cue in SOUNDS:
		var player
		if cue in POSITIONAL:
			player = AudioStreamPlayer2D.new()
			player.attenuation = 0.0
			player.max_distance = 100000.0
			player.panning_strength = 1.5 if cue in FOREST else 0.72
		else:
			player = AudioStreamPlayer.new()
		player.stream = SOUNDS[cue][0]
		add_child(player)
		players[cue] = player
		player.finished.connect(_finished.bind(cue))
	# Browser sample playback can bypass bus effects. Keep the same voice
	# budget and warning ducking on every platform, even without the limiter.
	if not OS.has_feature("web"):
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, limiter)
	load_settings()


func _finished(cue: StringName) -> void:
	# A replacement may already be playing when the old voice finishes.
	if not players[cue].playing:
		active.erase(cue)


func _process(delta: float) -> void:
	for cue in cooldowns:
		cooldowns[cue] = maxf(0.0, cooldowns[cue] - delta)
	# Without an audio device, simulate completion for tests and CPU benchmarks.
	if AudioServer.get_driver_name() == "Dummy":
		for cue in active.keys():
			active[cue] -= delta
			if active[cue] <= 0.0:
				active.erase(cue)
	if duck_left > 0.0:
		duck_left = maxf(0.0, duck_left - delta)
		if duck_left == 0.0:
			_mix_active()


func _exit_tree() -> void:
	for player in players.values():
		player.stop()


func _group(cue: StringName) -> StringName:
	if cue in INTERFACE:
		return &"interface"
	if cue in MUSIC:
		return &"music"
	return &"ambience" if cue in [&"extinguish", &"morning", &"moonlight"] or cue in FOREST else &"effects"


func gain(group: StringName) -> float:
	return 0.0 if muted else volume * mix[group] * (AMBIENCE_GAIN if group == &"ambience" else 1.0)


func _priority(cue: StringName) -> int:
	if cue in FOREST:
		return -1
	if cue in WARNINGS:
		return 3
	if cue in MUSIC or cue in INTERFACE or cue == &"collapse":
		return 2
	return 0 if cue in LOCAL else 1


func _make_room(cue: StringName) -> bool:
	if active.has(cue) or active.size() < MAX_VOICES:
		return true
	var candidate := &""
	var lowest := _priority(cue)
	for other in active:
		var priority := _priority(other)
		if priority < lowest:
			candidate = other
			lowest = priority
			if lowest == -1:
				break
	if candidate == &"":
		return false
	players[candidate].stop()
	active.erase(candidate)
	return true


func _level(cue: StringName) -> float:
	# Leave the forest at a steady level while the towers yield to warnings.
	var duck := 6.0 if duck_left > 0.0 and cue in LOCAL else 0.0
	return SOUNDS[cue][1] + linear_to_db(gain(_group(cue))) - duck


func play(cue: StringName, point := Vector2.INF, pitch := 1.0) -> bool:
	if muted or volume <= 0.0 or cooldowns.get(cue, 0.0) > 0.0:
		return false
	if get_tree().paused and cue not in INTERFACE:
		return false
	if gain(_group(cue)) <= 0.0 or not _make_room(cue):
		return false
	var player = players[cue]
	if cue in POSITIONAL:
		var rect := get_viewport().get_visible_rect()
		player.position = rect.get_center() if not point.is_finite() else point.clamp(rect.position, rect.end)
	if cue in WARNINGS:
		var was_quiet := duck_left <= 0.0
		duck_left = maxf(duck_left, 0.85 if cue == &"rain_warning" else 0.4)
		if was_quiet:
			_mix_active()
	player.volume_db = _level(cue)
	if cue == &"lightning":
		player.pitch_scale = rng.randf_range(0.97, 1.06)
	else:
		player.pitch_scale = rng.randf_range(0.955, 1.045) if cue in LOCAL and cue != &"tide" else pitch
	if AudioServer.get_driver_name() != "Dummy":
		player.play()
	if SOUNDS[cue][2] > 0.0:
		cooldowns[cue] = SOUNDS[cue][2]
	active[cue] = player.stream.get_length() / player.pitch_scale
	cue_played.emit(cue)
	return true


func play_dawn() -> void:
	# The calls are already placed in stereo. Keep their mix independent of music.
	play(&"dawn")
	play(&"morning")


func stop_combat() -> void:
	for cue in players:
		if cue not in INTERFACE:
			players[cue].stop()
			active.erase(cue)
			cooldowns.erase(cue)
	duck_left = 0.0


func set_mix(group: StringName, value: float) -> void:
	if not mix.has(group):
		return
	mix[group] = clampf(value, 0.0, 1.0)
	_apply_settings()
	save_settings()


func bind_buttons(parent: Node, action_buttons: Array) -> void:
	# Button signals cover mouse, keyboard and the controller's pressed.emit().
	for button in parent.find_children("*", "BaseButton", true, false):
		button.focus_entered.connect(func(): play(&"navigate"))
		button.mouse_entered.connect(func():
			if not button.disabled:
				play(&"navigate")
		)
		if button not in action_buttons:
			button.pressed.connect(func(): play(&"confirm"))


func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	_apply_settings()
	save_settings()


func set_muted(value: bool) -> void:
	muted = value
	_apply_settings()
	save_settings()


func _mix_active() -> void:
	for cue in active.keys():
		if gain(_group(cue)) <= 0.0:
			players[cue].stop()
			active.erase(cue)
		else:
			players[cue].volume_db = _level(cue)


func _apply_settings() -> void:
	_mix_active()
	settings_changed.emit()


func load_settings() -> void:
	var config := ConfigFile.new()
	config.load(settings_path)
	volume = clampf(float(config.get_value("sound", "volume", 0.5)), 0.0, 1.0)
	muted = bool(config.get_value("sound", "muted", false))
	for group in mix:
		mix[group] = clampf(float(config.get_value("mix", group, DEFAULT_MIX[group])), 0.0, 1.0)
	_apply_settings()


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("sound", "volume", volume)
	config.set_value("sound", "muted", muted)
	for group in mix:
		config.set_value("mix", group, mix[group])
	var error := config.save(settings_path)
	if error != OK:
		push_warning("Could not save sound preferences: %s" % error_string(error))
