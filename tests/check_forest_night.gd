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


func check() -> void:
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
	night._advance_event(17)
	assert(enemy.target == lamp and lamp.energy > 60)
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
	assert(pickups.timer_labels[K.BLACK_HOLE].text == "Black Hole · 10s")
	enemy.position = lamp.position + Vector2(220, 0)
	pickups._process(9.5)
	assert(pickups.vortex.visible and pickups.vortex.position == lamp.position)
	assert(enemy.position.distance_to(lamp.position) < 220)
	var pulled: Vector2 = enemy.position
	pickups._process(0.5)
	assert(not pickups.bonuses.has(K.BLACK_HOLE) and not pickups.vortex.visible)
	assert(enemy.position == pulled)
	collect(K.BLACK_HOLE)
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
	pickups.reset()
	assert(not pickups.vortex.visible)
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
		for i in fps * 10:
			pickups._update_bonuses(1.0 / fps)
		assert(enemy.health == 55.0, "Black Hole hits the core 100 times")
	# A late frame can span ticks from two independently collected effects.
	collect(K.BLACK_HOLE)
	pickups._update_bonuses(0.05)
	collect(K.WILDFIRE)
	pickups._update_bonuses(0.27)
	assert(enemy.health == 51.0, "Four pulls and three burns")
