extends Node
## Extra child in the offline test scene. Leave the normal main scene intact.
const WAVE_TIMES := [0.0, 3.5, 6.0, 12.0, 16.0]
var wave := 0
var sounds := OS.get_cmdline_user_args().has("--sounds")
@onready var game := get_parent()


func _enter_tree() -> void:
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	ProjectSettings.set_setting("leaderboard/api_url", "")
	var display := get_node("/root/DisplaySettings")
	var sound := get_node("/root/GameAudio")
	display.settings_path = "user://turret-playtest-display.cfg"
	sound.settings_path = "user://turret-playtest-sound.cfg"
	if sounds:
		get_parent().save_path = "user://night-sounds-playtest.json"
		sound.settings_path = "user://night-sounds-playtest.cfg"
	display.load_settings()
	sound.load_settings()


func _ready() -> void:
	get_window().title = "Little Last Light · M18.3 readability playtest"
	if sounds:
		get_window().title = "Little Last Light · M19 Sounds of the Night"
	if not FileAccess.file_exists(game.save_path):
		game.ready.connect(_prepare, CONNECT_ONE_SHOT)


func _prepare() -> void:
	var center: Vector2 = game.get_arena_rect().get_center()
	if sounds:
		# Enough upgrades to listen through the first rain strikes without moving.
		game.damage_level = 2
		game.fire_rate_level = 3
		game.health_level = 5
		game.configure_lantern()
		game.configure_turret(game.get_node("Turret"))
	game.get_node("Turret").position = center + Vector2(-124, -84)
	var layout := {"pulse": Vector2(124, -84), "sniper": Vector2(124, 84), "ember": Vector2(-124, 84)}
	var build := game.get_node("BuildController")
	for kind in layout:
		var tower := game.turret_scene(kind).instantiate() as Node2D
		tower.position = center + layout[kind]
		tower.purchase_cost = build.turret_cost(kind)
		game.configure_turret(tower)
		game.add_child(tower)
	game._set_turrets_active(false)
	game.banked_energy = 2000.0
	game.save_progress()
	build._update_interface()
	game.get_node("PreparationUI").open_view(0)


func _process(_delta: float) -> void:
	if game.phase != game.Phase.RUNNING:
		wave = 0
		return
	if sounds and wave == WAVE_TIMES.size() and game.lantern.elapsed >= 20.0:
		game.encounters._spawn_rainkeeper()
		wave += 1
	if wave >= WAVE_TIMES.size() or game.lantern.elapsed < WAVE_TIMES[wave]:
		return
	var center: Vector2 = game.get_arena_rect().get_center()
	# Pause a real charger warning and let the third wave arrive during Stillness.
	if wave == 0:
		game.pickups.next_spawn = 27.0 if sounds else 18.0
		var charger := game.encounters.CHARGER_SCENE.instantiate() as Node2D
		charger.target = game.lantern
		charger.max_health = 12
		charger.position = center + Vector2(372, -60)
		if sounds:
			charger.max_health = 28
			charger.position = center + Vector2(170, -25)
		game.add_child(charger)
	var count := 12 if wave == 0 else 6
	for i in count:
		var pursuer := game.encounters.ENEMY_SCENE.instantiate() as Node2D
		var angle := i * TAU / count + wave * 0.62
		pursuer.position = center + Vector2.from_angle(angle) * minf(240, center.y - 16)
		pursuer.target = game.lantern
		pursuer.max_health = [2.0, 3.0, 1.0, 4.0][(i + wave) % 4]
		pursuer.speed = 42.0
		game.add_child(pursuer)
	if wave == 1 or wave == 3 or (sounds and wave in [2, 4]):
		var pickups: Node2D = game.pickups
		match wave:
			1: pickups.kind = pickups.Kind.STILLNESS
			2: pickups.kind = pickups.Kind.KINDLING
			3: pickups.kind = pickups.Kind.SENTINEL
			4: pickups.kind = pickups.Kind.FLARE
		pickups.pickup_position = center + Vector2(0, 140) if wave == 3 else game.lantern.position
		pickups.active = true
		pickups._collect()
	wave += 1
