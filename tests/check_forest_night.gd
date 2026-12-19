extends SceneTree

const NIGHT = preload("res://game/forest_night.gd")
const K = preload("res://game/run_pickups.gd").Kind
var game
var lamp
var pickups


func _initialize() -> void:
	check.call_deferred()


func collect(kind: int) -> void:
	pickups.kind = kind
	pickups.pickup_position = lamp.position
	pickups.active = true
	pickups._collect()
	pickups._refresh_status()
	assert(pickups.timer_labels[kind].visible)


func _check_forecast_layout() -> void:
	var picker := preload("res://ui/forecast_picker.gd").new()
	root.add_child(picker)
	picker.offers = [NIGHT.Skies.STORM, NIGHT.Skies.SPIRIT_MIST, NIGHT.Skies.VEILED_MOON]
	for width in [384, 280]:
		picker.size.x = width
		for i in 3:
			await process_frame
		var height := picker.hint.size.y
		for i in 3:
			picker.row.get_child(i).grab_focus()
			await process_frame
			await process_frame
			assert(picker.hint.size.y == height)
			if width == 384:
				assert(picker.hint.get_line_count() == 1)
	picker.free()


func check() -> void:
	await _check_forecast_layout()
	game = load("res://main.tscn").instantiate()
	game.save_path = "user://night-check-%d.json" % OS.get_process_id()
	root.add_child(game)
	current_scene = game
	var prep = game.get_node("PreparationUI")
	var picker = prep.forecast
	var controls = game.get_node("Controls")
	var start = game.get_node("BuildController").start_button
	var night = game.night
	lamp = game.lantern
	pickups = game.pickups
	await process_frame
	await process_frame
	start.grab_focus()
	controls.move_menu_direction(JOY_AXIS_LEFT_Y, -1)
	assert(root.gui_get_focus_owner() == picker.row.get_child(0))
	controls.move_menu_direction(JOY_AXIS_LEFT_X, 1)
	assert(root.gui_get_focus_owner() == picker.row.get_child(1))
	controls._activate_button(root.gui_get_focus_owner())
	assert(picker.selected == picker.offers[1])
	var offered: Array = picker.offers.duplicate()
	prep.open_view(prep.View.PLACEMENT)
	prep.go_back()
	assert(picker.offers == offered and picker.selected == offered[1])
	start.pressed.emit()
	assert(night.sky == offered[1])
	game.end_run(true)
	game.continue_to_preparation()
	for i in 20:
		assert(picker.offers.size() == 3 and not offered.all(func(id): return picker.offers.has(id)))
		for id in picker.offers:
			assert(picker.offers.count(id) == 1)
		offered = picker.offers.duplicate()
		picker.roll()
	game.start_run(NIGHT.Skies.MOON)
	assert(is_equal_approx(lamp.current_energy_rate(), 0.75))
	for sky in [NIGHT.Skies.SPIRIT_MIST, NIGHT.Skies.VEILED_MOON]:
		night.begin(sky)
		var featured := NIGHT.Event.SPIRIT if sky == NIGHT.Skies.SPIRIT_MIST else NIGHT.Event.ECLIPSE
		assert(night.next_event >= 25 and night.next_event <= 35)
		for i in 3:
			lamp.elapsed = night.next_event + 0.01
			night._process(0.01)
			assert(night.event != NIGHT.Event.NONE)
			if i != 1:
				assert(night.event == featured)
				if featured == NIGHT.Event.ECLIPSE:
					assert(night.income == 2 and night.pressure == 1.4)
			night._finish_event()
		lamp.elapsed = 300
		night.next_event = 299
		night._process(0.01)
		assert(night.event == NIGHT.Event.NONE)
	lamp.elapsed = 0
	night.begin(NIGHT.Skies.MOON)
	assert(not night.featured_next)
	game.encounters._spawn_enemy()
	var enemy = get_first_node_in_group("enemies")
	assert(is_equal_approx(enemy.health, 1.15))
	enemy.health = 100
	enemy.position = lamp.position + Vector2(70, 0)
	night.start_event(NIGHT.Event.ECLIPSE)
	assert(is_equal_approx(lamp.current_energy_rate(), 1.5) and night.pressure > 1)
	night.start_event(NIGHT.Event.BLOOD)
	assert(night.pressure == 2 and is_equal_approx(night.income, 1.25))
	night.begin(NIGHT.Skies.STORM)
	lamp.elapsed = 10
	night._process(0.1)
	assert(enemy.health == 82 and night.flash > 0)
	night.begin(NIGHT.Skies.FIREFLIES)
	assert(is_equal_approx(night.pickup_interval, 0.8))
	night.start_event(NIGHT.Event.SWARM)
	var hud = game.get_node("GameHUD")
	var before: float = lamp.energy
	lamp.position = night.point
	night._process(0.1)
	lamp._process(0.1)
	hud._process(0.1)
	assert(is_equal_approx(lamp.energy - before, 0.46))
	assert(hud.brightness_indicator.text.ends_with("+4.6/s"))
	pickups.kindling_remaining = 1.0
	assert(is_equal_approx(lamp.current_energy_rate(), 5.2))
	pickups.kindling_remaining = 0.0
	lamp.position = night.point + Vector2(100, 0)
	hud._process(0.1)
	assert(hud.brightness_indicator.text.ends_with("+0.6/s"))
	lamp.position = night.point
	night.start_event(NIGHT.Event.SPIRIT)
	assert(is_equal_approx(lamp.current_energy_rate(), 0.6))
	assert(enemy.target == night.spirit)
	before = lamp.energy
	night.spirit.take_damage(60)
	night._advance_event(17)
	assert(night.companion_left == 0 and lamp.energy == before and enemy.target == lamp)
	night.start_event(NIGHT.Event.SPIRIT)
	night.spirit.take_damage(59)
	night._advance_event(17)
	assert(enemy.target == lamp and is_equal_approx(lamp.energy - before, 60))
	check_companion(night)
	night.begin(NIGHT.Skies.METEORS)
	night.start_event(NIGHT.Event.STAR)
	lamp.position = night.point
	night._process(1.0)
	assert(night.event == NIGHT.Event.NONE and pickups.bonuses[K.OVERCHARGE] == 8.0)
	assert(pickups.discovered == ["OVERCHARGE"])
	var turret = game.get_node("Turret")
	lamp.position = Vector2(200, 300)
	turret.position = lamp.position + Vector2(250, 0)
	turret.cooldown = 5
	turret._advance_cooldown(1)
	assert(turret.cooldown == 3 and turret.fire_interval == 1.5)
	collect(K.TWIN)
	assert(pickups.timer_labels[K.TWIN].text == "Twin Flame · 10s")
	assert(pickups.twin == lamp.position)
	pickups._process(0.25)
	assert(is_equal_approx(pickups.twin.distance_to(lamp.position), 80.0))
	pickups._process(0.25)
	turret._advance_cooldown(0)
	assert(turret.boosted and turret.ghost_boost)
	pickups._process(9.5)
	turret._advance_cooldown(0)
	assert(not pickups.bonuses.has(K.TWIN) and not turret.boosted)
	assert(not pickups.timer_labels[K.TWIN].visible)
	pickups.reset()
	collect(K.AFTERGLOW)
	assert(pickups.bonuses[K.AFTERGLOW] == 12.0)
	lamp.position = turret.position
	turret._advance_cooldown(0)
	lamp.position.x -= 200
	turret._advance_cooldown(1)
	assert(turret.boosted)
	turret._advance_cooldown(1.9)
	assert(turret.boosted)
	turret._advance_cooldown(0.2)
	assert(not turret.boosted)
	collect(K.GUARDIAN)
	for i in 3:
		lamp.take_damage(4)
		lamp.take_damage(4)
		assert(lamp.health == lamp.max_health)
		for frame in 33:
			pickups._process(1.0 / 60.0)
	lamp.take_damage(4)
	assert(lamp.health == lamp.max_health - 4)
	collect(K.BLACK_HOLE)
	assert(pickups.timer_labels[K.BLACK_HOLE].text == "Black Hole · forming")
	enemy.position = lamp.position + Vector2(220, 0)
	pickups._process(1.0)
	assert(pickups.timer_labels[K.BLACK_HOLE].text == "Black Hole · 10s")
	assert(enemy.position.distance_to(lamp.position) == 220)
	pickups._process(1.0)
	assert(is_equal_approx(enemy.position.distance_to(lamp.position), 140))
	pickups._process(8.5)
	assert(pickups.vortex.visible and pickups.vortex.position == lamp.position)
	assert(enemy.position.distance_to(lamp.position) < 220)
	var center: Vector2 = lamp.position
	var hp: float = lamp.health
	enemy.position = center + Vector2.RIGHT * 70
	lamp.position = enemy.position
	enemy._process(0.1)
	assert(enemy.captured and enemy.modulate.a < 1 and lamp.health == hp)
	enemy.position.x += 1
	enemy._process(0.1)
	assert(not enemy.captured and enemy.modulate == Color.WHITE and lamp.health < hp)
	lamp.position = center
	hp = lamp.health
	enemy.position = center + Vector2.RIGHT * 35
	enemy.heading = Vector2.LEFT
	enemy._process(0.3)
	assert(enemy.captured and lamp.health == hp, "Swept contact is harmless inside the ring")
	enemy.position = center
	var pulled: Vector2 = enemy.position
	pickups._process(0.5)
	assert(not pickups.bonuses.has(K.BLACK_HOLE) and not pickups.vortex.visible)
	assert(enemy.position == pulled)
	enemy._process(0.5)
	assert(lamp.health == hp and not enemy.captured)
	enemy._process(0.1)
	assert(lamp.health < hp, "The half-second escape window ends")
	collect(K.BLACK_HOLE)
	pickups._process(2.0)
	var trapped = game.encounters.ENEMY_SCENE.instantiate()
	game.add_child(trapped)
	trapped.position = lamp.position + Vector2(51, 0)
	pickups._process(0.1)
	assert(trapped.health == 1.0 and trapped.position.distance_to(lamp.position) == 35)
	pickups._process(0.1)
	assert(trapped.health == 0.75)
	trapped.frozen = true
	pickups._process(0.2)
	assert(trapped.health == 0.75)
	trapped.queue_free()
	check_vortex_targets()
	pickups.reset()
	assert(not pickups.vortex.visible and not enemy.captured and enemy.modulate == Color.WHITE)
	enemy.health = 82
	collect(K.FIREFLIES)
	enemy.position = pickups._orbit(4, lamp.elapsed + 0.1, lamp.position)
	pickups._process(0.1)
	assert(enemy.health == 79)
	collect(K.WILDFIRE)
	enemy.position = lamp.position
	pickups._process(0.1)
	assert(enemy.health == 78)
	pickups.reset()
	var audio = root.get_node("GameAudio")
	audio.stop_combat()
	audio.muted = false
	audio.volume = 0.5
	audio.mix[&"effects"] = 1.0
	collect(K.THUNDER)
	assert(pickups.bonuses[K.THUNDER] == 10.0 and not audio.active.has(&"pickup"))
	pickups._process(0.01)
	assert(enemy.health == 60)
	assert(audio.active.has(&"lightning") and not audio.active.has(&"bolt"))
	night.start_event(NIGHT.Event.SPIRIT)
	paused = true
	var left: float = night.event_left
	var thunder: float = pickups.bonuses[K.THUNDER]
	await process_frame
	await process_frame
	assert(night.event_left == left and pickups.bonuses[K.THUNDER] == thunder)
	paused = false
	pickups._update_bonuses(8.5)
	assert(pickups.bonuses.has(K.THUNDER))
	pickups._update_bonuses(1.5)
	assert(not pickups.bonuses.has(K.THUNDER))
	lamp.elapsed = 890
	night._process(0.1)
	assert(night.event == NIGHT.Event.NONE)
	check_area_damage(enemy)
	game.end_run(true)
	assert(night.sky == -1 and pickups.bonuses.is_empty() and pickups.trail.is_empty())
	assert(not pickups.event_hint.visible and not pickups.timers.visible and not turret.boosted)
	game.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://night-check-%d.json" % OS.get_process_id()))
	print("PASS: forecasts, navigation, effects, events, pickups, pause, final hush and reset")
	quit()


func check_vortex_targets() -> void:
	var cinder := preload("res://ashen/cinder.gd").new()
	var fragment := preload("res://ashen/cinder.gd").new()
	fragment.fragment = true
	var burrower := preload("res://ashen/burrower.gd").new()
	var charger := preload("res://enemies/charger.gd").new()
	var giant := preload("res://ashen/giant.gd").new()
	var targets := [cinder, fragment, burrower, charger, giant]
	for target in targets:
		target.target = lamp
		target.position = lamp.position + Vector2(72, 0)
		game.add_child(target)
	pickups._tick_area_effects(false, 1.0)
	for i in targets.size():
		assert(is_equal_approx(targets[i].position.x, lamp.position.x + [56, 40, 64, 64, 67.2][i]))
		assert(targets[i].captured)
	var planted := giant.position
	giant.cooldown = 0.0
	giant._attack(0.0)
	assert(giant.windup > 0 and not giant.paths.is_empty())
	var origin := planted + giant._anvil()
	var warning := giant.paths.duplicate(true)
	pickups._tick_area_effects(false, 1.0)
	assert(giant.position == planted and giant.captured)
	giant._attack(giant.WINDUP)
	var slam = game.get_child(-1)
	assert(slam.get_script() == giant.SLAM and slam.position == origin and slam.paths == warning)
	pickups._tick_area_effects(false, 1.0)
	assert(is_equal_approx(giant.position.x, planted.x - 4.8) and slam.position == origin)
	slam.free()
	charger.position = lamp.position
	charger.state = charger.State.CHARGING
	charger.state_remaining = 0.5
	var before: float = lamp.health
	charger._process(0.1)
	assert(charger.state == charger.State.RECOVERY and lamp.health == before)
	pickups._release_vortex(0.5)
	for target in targets:
		assert(target.black_hole == null)
		target._process(0.5)
		assert(not target.captured)
		target.queue_free()


func check_companion(night) -> void:
	pickups._refresh_status()
	assert(night.companion_left == 60 and pickups.spirit_timer.text == "Healing spirit · 60s")
	lamp.position = Vector2(300, 300)
	var distance: float = night.companion_position.distance_to(lamp.position)
	lamp.health = lamp.max_health - 0.1
	paused = true
	night._process(6)
	assert(night.companion_left == 60 and lamp.health < lamp.max_health)
	paused = false
	night.start_event(NIGHT.Event.ECLIPSE)
	night._process(4.9)
	assert(lamp.health < lamp.max_health and night.companion_position.distance_to(lamp.position) < distance)
	night._process(0.1)
	assert(lamp.health == lamp.max_health and night.heal_flash > 0)
	lamp.health = 1
	night._process(55.1)
	assert(is_equal_approx(lamp.health, 1 + lamp.max_health * 0.33))
	pickups._refresh_status()
	assert(night.companion_left == 0 and not pickups.spirit_timer.visible)
	for fps in [30, 60, 200]:
		lamp.health = 1
		night.start_event(NIGHT.Event.SPIRIT)
		night._advance_event(17)
		for frame in 60 * fps:
			night._advance_companion(1.0 / fps)
		assert(night.companion_left == 0 and is_equal_approx(lamp.health, 1 + lamp.max_health * 0.36))
	lamp.health = lamp.max_health
	night.start_event(NIGHT.Event.SPIRIT)
	night._advance_event(17)
	night.reset()
	assert(night.companion_left == 0 and night.heal_flash == 0)


func check_area_damage(enemy) -> void:
	for fps in [60, 200]:
		pickups.reset()
		enemy.position = lamp.position
		enemy.health = 200.0
		collect(K.WILDFIRE)
		for i in fps * 12:
			pickups._update_bonuses(1.0 / fps)
		assert(enemy.health == 80.0 and pickups.trail.is_empty(), "Wildfire burns 120 times")
		collect(K.BLACK_HOLE)
		for i in fps * 11:
			pickups._update_bonuses(1.0 / fps)
		assert(enemy.health == 55.0, "Black Hole hits the core 100 times")
	# A late frame can span ticks from two independently collected effects.
	collect(K.BLACK_HOLE)
	pickups._update_bonuses(1.05)
	collect(K.WILDFIRE)
	pickups._update_bonuses(0.27)
	assert(enemy.health == 51.0, "Four pulls and three burns")
