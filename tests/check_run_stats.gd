extends SceneTree

var path := "user://stats-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
var game


func _initialize() -> void:
	_check.call_deferred()


func _press(key: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 3
	event.button_index = key
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _check() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	root.get_node("DisplaySettings").reduce_effects = true
	root.get_node("GameAudio").muted = true
	root.size = Vector2i(1152, 648)
	root.content_scale_size = root.size
	game = load("res://main.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	current_scene = game
	game.set_process(false)
	await process_frame
	await process_frame
	var lamp = game.lantern
	var screen = game.get_node("ResultsScreen")
	var report = screen.run_stats
	game.set_damage_taken(0.5)
	game.banked_energy = 500
	var builder = game.get_node("BuildController")
	builder.begin_placement("sniper")
	assert(builder.try_place(game.get_arena_rect().get_center() - Vector2(80, 0)))
	game.start_run()
	# One Guardian charge covers the whole contact window. Projectile grace
	# prevents overlapping shots from reaching Guardian a second time.
	game.pickups.charges = 1
	lamp.take_projectile_damage(12)
	lamp.take_projectile_damage(12)
	lamp.take_damage(2, "pursuer")
	assert(lamp.damage_taken.blocked == 7 and lamp.damage_taken.sources.is_empty())
	game.pickups.shield_grace = 0
	lamp.projectile_grace_remaining = 0
	lamp.take_damage(1, "pursuer")
	game.night.companion_left = 60
	game.night._advance_companion(5)
	assert(lamp.damage_taken.healed == 0.5 and lamp.health == lamp.max_health)
	game.encounters._spawn_boss()
	var drencher = get_first_node_in_group("bosses")
	drencher.position = lamp.position
	drencher._move(0.1, 1)
	drencher.trail.leave_puddle(lamp.position)
	drencher.trail._process(1.1)
	lamp.take_projectile_damage(12, "Droplet ring")
	lamp.projectile_grace_remaining = 0
	lamp.take_projectile_damage(12, "Aimed volley")
	lamp.elapsed = 912.5
	lamp.take_damage(1000, "charger", "Charge")
	var taken: Dictionary = game.last_run.damage_taken
	assert(taken.fatal == {"source": "charger", "attack": "Charge", "time": 912.5})
	assert(taken.sources.charger.lost == 10 and taken.lost == 25.5)
	assert(taken.sources.snuffer.attacks == {"Aimed volley": 6.0, "Droplet ring": 6.0})
	assert(is_equal_approx(taken.sources.drencher.attacks["Water trail"], 2.0))
	assert(taken.sources.drencher.attacks["Body contact"] == 1.0)
	screen.defense_button.grab_focus()
	_press(JOY_BUTTON_A)
	await process_frame
	await process_frame
	assert(report.buttons.keys() == ["snuffer", "charger", "drencher", "pursuer"])
	assert(report.selected == "snuffer" and root.gui_get_focus_owner() == report.buttons.snuffer, str(root.gui_get_focus_owner()))
	_press(JOY_BUTTON_DPAD_DOWN)
	assert(report.selected == "charger")
	_press(JOY_BUTTON_DPAD_LEFT)
	assert(root.gui_get_focus_owner() == screen.defense.next, str(root.gui_get_focus_owner()))
	_press(JOY_BUTTON_A)
	assert(screen.defense.selected == 1 and report.selected == "charger")
	var click := InputEventMouseButton.new()
	click.position = report.buttons.drencher.get_global_rect().get_center()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click)
	click.pressed = false
	root.push_input(click)
	assert(report.selected == "drencher" and screen.defense.selected == 1)
	for extent in [Vector2i(360, 640), Vector2i(1152, 648)]:
		root.size = extent
		root.content_scale_size = extent
		for frame in 6:
			await process_frame
		assert(root.get_visible_rect().encloses(screen.card.get_global_rect()))
		assert(report.selected == "drencher")
		var start: Vector2 = report.buttons.snuffer.global_position
		var end: Vector2 = screen.defense.get_global_rect().end
		assert(start.y > end.y if extent.x < extent.y else start.x > end.x)
	_press(JOY_BUTTON_B)
	assert(screen.summary_page.visible and root.gui_get_focus_owner() == screen.defense_button)
	screen.continue_button.pressed.emit()
	game.start_run()
	assert(lamp.damage_taken.sources.is_empty() and taken.lost == 25.5)
	game.end_run(true)
	screen.defense_button.pressed.emit()
	await process_frame
	assert(report.buttons.is_empty() and report.taken.fatal.is_empty())
	assert(report.taken.blocked == 0 and report.taken.healed == 0)
	screen.continue_button.pressed.emit()
	game.forests.lifetime = 10000
	assert(game.select_forest("grove"))
	game.start_run()
	var tunnel := preload("res://ashen/tunnel.gd").new()
	game.add_child(tunnel)
	tunnel.mark = lamp.position
	tunnel._breach()
	tunnel.enemy.age = 1.0
	tunnel.enemy._move(0.25, 1)
	var fire := preload("res://hazards/fire_path.gd").new()
	game.add_child(fire)
	fire.leave(lamp.position)
	fire._process(0.5)
	game.end_run(true)
	var sources: Dictionary = game.last_run.damage_taken.sources
	assert(sources.burrower.attacks.Emergence == tunnel.DAMAGE * 0.5)
	assert(sources.burrower.attacks.Chase == 1.5)
	assert(sources.smolder.attacks["Fire trail"] == 2.75)
	assert(game.last_run.damage_taken.fatal.is_empty())
	assert(is_equal_approx(game.last_run.damage_taken.lost, lamp.max_health - lamp.health))
	screen.defense_button.pressed.emit()
	await process_frame
	assert(report.selected == "burrower" and report.buttons.size() == 2)
	var achievements: String = game.achievements.path
	game.free()
	for file in [path, achievements]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("PASS: actual losses, Guardian, healing, overkill, attack breakdown, controls and reset")
	quit()
