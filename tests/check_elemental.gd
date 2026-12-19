extends "res://tests/playtest_grove.gd"

# -- --preview opens both forests with a disposable defense. Space / A swaps maps.
var preview := OS.get_cmdline_user_args().has("--preview")
var caption: Label


func _launch() -> void:
	ProjectSettings.set_setting("leaderboard/api_url", "")
	ProjectSettings.set_setting("leaderboard/dev_api_url", "")
	await process_frame
	game = load("res://main.tscn").instantiate()
	game.save_path = "user://elements-%s.json" % Crypto.new().generate_random_bytes(8).hex_encode()
	root.add_child(game)
	disposable_files.assign([game.save_path, game.achievements.path])
	current_scene = game
	game.forests.lifetime = 20000
	game.banked_energy = 20000
	game.unlocked_towers.assign(game.BOSS_TOWERS)
	var prep = game.get_node("PreparationUI")
	if not preview:
		for forest in ["woods", "grove", "woods"]:
			assert(game.select_forest(forest))
			prep.open_view(prep.View.PLACEMENT)
			_check_towers(prep, forest)
		print("PASS: Elemental damage, pull, previews, forest switching, neutral and native towers")
		quit()
		return
	game.set_process(false)
	game.get_node("Diagnostics").hide()
	game.get_node("AchievementToasts").hide()
	game.damage_taken_factor = 0.0
	game.damage_level = 3
	game.fire_rate_level = 1
	game.tide_levels.undertow = 2
	get_root().title = "Little Last Light   ·   Elemental advantage"
	var hud := game.get_node("GameHUD") as CanvasLayer
	hud.schedule_text.hide()
	hud.threat.hide()
	hud.earnings.hide()
	hud.health_group.hide()
	caption = Label.new()
	hud.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	caption.offset_top = 52
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 16)
	caption.add_theme_constant_override("outline_size", 5)
	if capture:
		prep.open_view(prep.View.CODEX)
		prep.codex_page.select(5)
		for i in 6: await RenderingServer.frame_post_draw
		_shot("element-codex")
		prep.open_view(prep.View.PLACEMENT)
		for i in 6: await RenderingServer.frame_post_draw
		_shot("element-shop")
	_show_forest("woods")
	root.window_input.connect(_input)
	process_frame.connect(_advance)
	if capture:
		for id in ["woods", "grove"]:
			if id == "grove":
				_show_forest(id)
			for moment in [1.2, 2.3, 3.1, 4.3]:
				while game.lantern.elapsed < moment: await RenderingServer.frame_post_draw
				_shot(id + str(moment))
		game.end_run(true)
		await create_timer(1.5).timeout
		quit()


func _check_towers(prep: CanvasLayer, forest: String) -> void:
	var build = game.get_node("BuildController")
	for kind in ["damage", "pulse", "sniper", "ember"] + game.BOSS_TOWERS:
		var foreign: bool = kind in (["tidecaller", "stormglass", "eclipse"] if forest == "grove" else ["cindercoil", "sunspire"])
		if kind in game.BOSS_TOWERS:
			assert(prep.placement_bonuses[kind].visible == foreign)
		build.begin_placement(kind)
		var tower = build.preview
		var base: float = tower.strength if kind == "eclipse" else tower.damage
		game.forests.elemental_percent = 0
		game.configure_turret(tower)
		var normal: float = tower.strength if kind == "eclipse" else tower.damage
		assert(is_equal_approx(base, normal * (1.2 if foreign else 1.0)))
		game.forests.elemental_percent = 20
		for i in 2: game.configure_turret(tower)
		assert(is_equal_approx(base, tower.strength if kind == "eclipse" else tower.damage))
		build.cancel_placement(false)


func _show_forest(id: String) -> void:
	if game.lantern.running:
		game.end_run(true)
		game.continue_to_preparation()
	game.select_forest(id)
	var woods := id == "woods"
	var center: Vector2 = game.get_arena_rect().get_center()
	for tower in get_nodes_in_group("turrets"):
		tower.free()
	for kind in (["sunspire", "cindercoil"] if woods else ["tidecaller", "stormglass"]):
		var tower = game.turret_scene(kind).instantiate()
		game.configure_turret(tower)
		if woods:
			tower.position = center + (Vector2(-145, -104) if kind == "sunspire" else Vector2(96, -42))
		else:
			tower.position = center + (Vector2(-73, -24) if kind == "tidecaller" else Vector2(74, 26))
		game.add_child(tower)
	game.start_run()
	game.lantern.set_brightness(0)
	game.pickups.next_spawn = INF
	if woods:
		game.clearing.set_stage(2.82)
		get_nodes_in_group("turrets")[1].cooldown = 1.1
	else:
		for hazard in get_nodes_in_group("hazards"):
			hazard.queue_free()
	caption.text = "%s   ·   +%d%% damage       Space / A   ·   Switch forest" % [game.forests.REGIONS[id].title, game.forests.elemental_percent]
	caption.modulate = Color("#ffcc86") if woods else Color("#87f0ff")
	next_pack = 0.0
	wave = 0


func _input(event: InputEvent) -> void:
	if not paused and not event.is_echo() and event.is_action_pressed("cycle_brightness"):
		root.set_input_as_handled()
		_show_forest("grove" if game.forests.current == "woods" else "woods")


func _advance() -> void:
	if paused or not game.lantern.running:
		return
	for enemy in get_nodes_in_group("enemies"):
		if enemy.position.distance_to(game.lantern.position) < 23:
			enemy.queue_free()
	if game.lantern.elapsed < next_pack:
		return
	var center: Vector2 = game.get_arena_rect().get_center()
	for side in [-1, 1]:
		for i in 5:
			var pos := center + Vector2(side * (239 + i * 26), (i - 2) * 48 + 30 * sin(wave * 2))
			if game.forests.current == "woods":
				if side < 0 and i == 0:
					pos = center + Vector2(-338, -108)
				var foe := preload("res://enemies/enemy.gd").new()
				foe.target = game.lantern
				foe.position = pos
				foe.heading = pos.direction_to(game.lantern.position)
				foe.max_health = 46 if i == 0 and side < 0 else 12
				foe.speed = 28 if i == 0 else 46 + 4 * i
				game.add_child(foe)
			else:
				_spawn(pos, pos.direction_to(game.lantern.position), false)
	wave += 1
	next_pack += 3.85
