extends Node
## Extra child in the offline test scene. Leave the normal main scene intact.
var in_run := false
@onready var game := get_parent()


func _enter_tree() -> void:
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	ProjectSettings.set_setting("leaderboard/api_url", "")
	var display := get_node("/root/DisplaySettings")
	var sound := get_node("/root/GameAudio")
	display.settings_path = "user://turret-playtest-display.cfg"
	sound.settings_path = "user://turret-playtest-sound.cfg"
	display.load_settings()
	sound.load_settings()


func _ready() -> void:
	get_window().title = "Little Last Light · M18.1 turret playtest"
	if not FileAccess.file_exists(game.save_path):
		game.ready.connect(_prepare, CONNECT_ONE_SHOT)


func _prepare() -> void:
	var center: Vector2 = game.get_arena_rect().get_center()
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
		in_run = false
		return
	if in_run:
		return
	in_run = true
	var pickups: Node2D = game.pickups
	pickups.kind = pickups.Kind.SENTINEL
	pickups.pickup_position = game.lantern.position + Vector2(0, 140)
	pickups.active = true
	pickups._collect()
	# Give every animation a target immediately, then follow the normal schedule.
	for i in 12:
		game.encounters._spawn_enemy()
		var pursuer := get_tree().get_nodes_in_group("enemies").back() as Node2D
		pursuer.position = game.lantern.position + Vector2.from_angle(i * TAU / 12.0) * 235.0
		pursuer.max_health = 3.0
		pursuer.health = pursuer.max_health
