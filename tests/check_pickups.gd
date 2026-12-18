extends SceneTree

var failures := 0
var freeze_redraws := 0
var path := "/tmp/lll-pickups-%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("check")

func expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + message)

func check() -> void:
	var scene = load("res://main.tscn").instantiate()
	scene.save_path = path
	root.add_child(scene)
	scene.set_process(false)
	scene.lantern.set_process(false)
	scene.lantern.set_physics_process(false)
	var pickups = scene.pickups
	pickups.set_process(false)
	pickups.rng.seed = 1
	pickups._process(20.0)
	expect(not pickups.active, "No pickups during preparation")
	scene.start_run()
	scene._set_turrets_active(false)
	scene.lantern.elapsed = 11.9
	pickups._process(0.1)
	expect(not pickups.active, "Opening leaves twelve seconds to settle")
	scene.lantern.elapsed = 12.0
	pickups._process(0.1)
	expect(pickups.active and pickups.remaining == 18.0, "First marker gets its full lifetime")
	expect(pickups.pickup_position.distance_to(scene.lantern.position) >= 160.0, "Marker requires movement")
	expect(pickups.status.visible, "First pickup shows its effect")
	pickups.reset()
	var hints := {
		pickups.Kind.KINDLING: "Double your energy generation for 12 seconds.",
		pickups.Kind.FLARE: "Clear nearby shadows and damage bosses.",
		pickups.Kind.SENTINEL: "Summon a powerful turret for 15 seconds.",
		pickups.Kind.STILLNESS: "Freeze all enemies for 5 seconds.",
		pickups.Kind.OVERCHARGE: "Double turret speed for 8 seconds.",
		pickups.Kind.TWIN: "A ghost lantern boosts towers beyond your reach for 10 seconds.",
		pickups.Kind.THUNDER: "Lightning hits groups of shadows for 10 seconds.",
		pickups.Kind.FIREFLIES: "Five lights circle you and burn enemies, even bosses, for 12 seconds.",
		pickups.Kind.AFTERGLOW: "Boosts linger for 3 seconds after you leave.",
		pickups.Kind.WILDFIRE: "Leave a burning trail for 12 seconds.",
		pickups.Kind.GUARDIAN: "Block the next three hits for up to 18 seconds.",
		pickups.Kind.BLACK_HOLE: "After 1s, pull in Pursuers for 10s. Darkened Pursuers can't hurt you.",
	}
	var colors := []
	expect(pickups.ICONS.get_width() == pickups.ICONS.get_height() * hints.size(), "A square icon for each pickup")
	for kind in pickups.Kind.values():
		pickups._spawn()
		pickups.kind = kind
		pickups._refresh_status()
		expect(pickups.status.text == pickups.NAMES[kind].to_upper() and pickups.description.text == hints[kind], "First offer shows the pickup name and one short effect")
		var color: Color = pickups.status.get_theme_color("font_color")
		expect(color == pickups.COLORS[kind] and not colors.has(color), "Pickup names share their marker's distinct color")
		colors.append(color)
		pickups._refresh_status()
		expect(pickups.status.visible and pickups.description.visible, "Explanation stays visible on its first marker")
		pickups._spawn()
		pickups.kind = kind
		pickups._refresh_status()
		expect(not pickups.status.visible and not pickups.description.visible, "Repeated offers skip the hint")
	expect(pickups.discovered.is_empty(), "Seeing pickup hints does not reveal entries in the refuge")
	for attempt in range(100):
		pickups._spawn()
		expect(pickups._spawn_rect().has_point(pickups.pickup_position), "Spawn remains inside safe arena")
		expect(pickups.pickup_position.distance_to(scene.lantern.position) >= 160.0, "Spawn avoids lantern")
	pickups.kind = pickups.Kind.KINDLING
	scene.lantern.position = pickups.pickup_position
	pickups._process(0.1)
	expect(not pickups.active and pickups.kindling_remaining == 12.0, "Walking into Kindling collects once for twelve seconds")
	pickups._collect()
	scene.energy_level = 2
	scene.lantern.brightness = 2
	expect(is_equal_approx(scene.lantern.current_energy_rate(), 7.2), "Kindling combines with permanent gain and brightness")
	scene.lantern._process(14.0)
	expect(is_equal_approx(scene.lantern.energy, 93.6), "Expiry frame pays twelve doubled and two ordinary seconds")
	expect(pickups.kindling_remaining == 0.0 and is_equal_approx(scene.lantern.current_energy_rate(), 3.6), "Income returns to normal")
	# Real enemies establish radius, damage amount and single application.
	var enemies: Array[Node2D] = []
	for distance in [0.0, 320.0, 321.0]:
		var enemy = scene.encounters.ENEMY_SCENE.instantiate()
		enemy.max_health = 20.0
		scene.add_child(enemy)
		enemy.position = scene.lantern.position + Vector2(distance, 0)
		enemy.set_process(false)
		enemies.append(enemy)
	pickups.active = true
	pickups.kind = pickups.Kind.FLARE
	pickups.remaining = 18.0
	pickups.pickup_position = scene.lantern.position
	pickups._process(0.1)
	pickups._collect()
	expect(enemies[0].health == 0 and enemies[1].health == 0 and enemies[2].health == 20, "Flare clears tough shadows through the edge of its radius, leaving outsiders intact")
	# A temporary turret uses the normal shot path without entering the layout.
	pickups.active = true
	pickups.kind = pickups.Kind.SENTINEL
	pickups._collect()
	var sentinel = pickups.sentinel
	sentinel.set_process(false)
	expect(sentinel.position == pickups.pickup_position and sentinel.damage == 4.0, "Sentinel appears at collection spot with minimum four damage")
	expect(not sentinel.is_in_group("turrets"), "Sentinel is excluded from saving, refunds and leaderboard layout")
	var targets_before: float = enemies[2].health
	enemies[2].position = sentinel.position + Vector2(180, 0)
	sentinel._process(0.01)
	expect(enemies[2].health == targets_before - 4.0, "Sentinel fires actual turret damage")
	sentinel._process(0.34)
	expect(enemies[2].health == targets_before - 4.0, "Sentinel respects shot cooldown")
	sentinel._process(0.02)
	expect(enemies[2].health == targets_before - 8.0, "Sentinel fires again after 0.35 seconds")
	sentinel._process(12.0)
	expect(not sentinel.is_queued_for_deletion(), "Sentinel stays active beyond twelve seconds")
	sentinel._process(3.0)
	expect(sentinel.is_queued_for_deletion(), "Sentinel expires after fifteen seconds")
	scene.damage_level = 2
	pickups.active = true
	pickups._collect()
	expect(pickups.sentinel.damage == 8.0, "Sentinel scales to twice upgraded turret damage")
	expect(pickups.discovered == ["KINDLING", "FLARE", "SENTINEL"], "Collecting a second Sentinel counts only once")
	pickups.sentinel.set_process(false)
	# Stillness stops real processing, including a locked charger warning.
	scene._clear_enemies()
	# Isolate the frost canvas from the regularly animated pickup offer.
	pickups.next_spawn = INF
	var display = root.get_node("DisplaySettings")
	display.reduce_effects = false
	display.changed.emit()
	scene.encounters._spawn_charger()
	var charger = get_nodes_in_group("chargers")[0]
	charger.state = charger.State.WARNING
	charger.state_remaining = 0.4
	charger.position = scene.lantern.position + Vector2(80, 0)
	expect(not charger.health_bar_visible(), "Hide a full-health charger bar")
	charger.apply_slow(0.6, 1.5)
	pickups.kind = pickups.Kind.STILLNESS
	pickups.active = true
	pickups._collect()
	var frozen_position: Vector2 = charger.position
	expect(charger.frozen and pickups.frost_wave.visible, "Stillness shows ice immediately and starts one wave")
	var droplet = preload("res://hazards/enemy_droplet.gd").new()
	droplet.target = scene.lantern
	droplet.position = charger.position
	droplet.velocity = Vector2(60, 0)
	scene.add_child(droplet)
	expect(pickups.frost_wave.z_index < charger.z_index and charger.z_index < scene.lantern.get_node("Light").z_index, "Wave stays below warnings and lantern")
	for frame in range(5):
		await process_frame
	expect(charger.position == frozen_position and charger.state_remaining == 0.4, "Stillness stops charger movement and attack clock")
	expect(droplet.position.x > frozen_position.x and droplet.z_index > charger.z_index, "An overlapping projectile stays visible and moves during Stillness")
	droplet.retire()
	scene.encounters._spawn_enemy()
	var newcomer = get_nodes_in_group("enemies")[-1]
	expect(newcomer.frozen and newcomer.process_mode == Node.PROCESS_MODE_DISABLED, "Freeze an arrival before its first frame")
	expect(newcomer.rime != null and newcomer.rime.locked, "Stillness encases an arrival before its first frame")
	expect(not newcomer.health_bar_visible(), "Full-health pursuers have no bar")
	newcomer.position = scene.lantern.position
	pickups._process(0.1)
	var health_before: float = scene.lantern.health
	for frame in range(5):
		await process_frame
	expect(newcomer.process_mode == Node.PROCESS_MODE_DISABLED and scene.lantern.health == health_before, "New arrivals join freeze and deal no contact damage")
	charger.take_damage(1.0)
	expect(charger.health_bar_visible() and charger.frozen, "Damaged charger keeps its ice and shows its health")
	newcomer.max_health = 5.0
	newcomer.health = 5.0
	newcomer.take_damage(1.0)
	expect(newcomer.health_bar_visible() and newcomer.frozen, "Damaged pursuer shows health while frozen")
	pickups._process(0.7)
	expect(not pickups.frost_wave.visible and pickups.timers.visible, "Wave ends before countdown and ice")
	for effect in [pickups.Kind.STILLNESS, pickups.Kind.SENTINEL]:
		var timer: Label = pickups.timer_labels[effect]
		expect(timer.visible and timer.text.contains(pickups.NAMES[effect]) and timer.get_theme_color("font_color") == pickups.COLORS[effect], "Overlapping timers keep their pickup colors")
	await process_frame
	await process_frame
	newcomer.body.draw.connect(func(): freeze_redraws += 1)
	pickups.draw.connect(func(): freeze_redraws += 1)
	for i in 5:
		pickups._process(0.01)
		await process_frame
	expect(freeze_redraws == 0, "Steady Stillness reuses cached bodies without redrawing the pickup layer")
	expect(charger.health < charger.max_health, "Frozen enemies can still take turret damage")
	pickups._process(4.0)
	expect(charger.process_mode == Node.PROCESS_MODE_DISABLED, "Stillness stays active beyond four seconds")
	pickups._process(1.0)
	expect(charger.process_mode == Node.PROCESS_MODE_INHERIT and newcomer.process_mode == Node.PROCESS_MODE_INHERIT, "Expiration restores enemy processing")
	expect(not charger.frozen and not newcomer.frozen and charger.slow_remaining == 1.5, "Thaw reveals the previous unexpired slow")
	expect(charger.rime.visible and not charger.rime.locked, "Thaw keeps frost on the slowed Charger")
	expect(not newcomer.rime.visible and newcomer.body.material == null, "Thaw clears all frost on an unslowed enemy")
	display.reduce_effects = true
	display.changed.emit()
	pickups.active = true
	pickups.kind = pickups.Kind.STILLNESS
	pickups._collect()
	expect(newcomer.frozen and not pickups.frost_wave.visible, "Reduced effects keep ice but suppress the wave")
	display.reduce_effects = false
	display.changed.emit()
	charger.queue_free()
	await process_frame
	pickups._process(0.1)
	expect(pickups.stillness_remaining > 0, "Enemies killed while frozen do not break cleanup")
	# New arrivals can resize the freeze dictionary after earlier enemies die.
	# Bound this probe so the regression fails instead of hanging in thaw/draw.
	for batch in range(100):
		for index in range(10):
			scene.encounters._spawn_enemy()
		pickups._freeze_enemies()
		var visited := 0
		for entry in pickups.frozen_enemies:
			visited += 1
			if visited > pickups.frozen_enemies.size():
				printerr("FAIL: frozen enemy iteration repeats after deaths and new arrivals")
				quit(1)
				return
		for enemy in get_nodes_in_group("enemies"):
			if enemy != newcomer:
				enemy.take_damage(10000.0)
		await process_frame
	pickups._process(5.0)
	expect(newcomer.process_mode == Node.PROCESS_MODE_INHERIT and pickups.frozen_enemies.is_empty(), "Stillness expires after multiple frozen enemies die")
	pickups.active = true
	pickups._collect()
	pickups._spawn()
	pickups.kindling_remaining = 8.0
	paused = true
	var snapshot: Array = [pickups.remaining, pickups.kindling_remaining, pickups.next_spawn, pickups.stillness_remaining, pickups.sentinel.remaining]
	pickups.set_process(true)
	for frame in range(5):
		await process_frame
	expect(snapshot == [pickups.remaining, pickups.kindling_remaining, pickups.next_spawn, pickups.stillness_remaining, pickups.sentinel.remaining], "Actual pause freezes marker and all effect clocks")
	pickups.set_process(false)
	paused = false
	pickups.pickup_position = scene.lantern.position + Vector2(160, 0)
	pickups._process(18.0)
	expect(not pickups.active and pickups.notice == "Ember faded", "Ignored marker expires without collection")
	for elapsed in [180.0, 360.0, 600.0]:
		pickups.active = false
		scene.lantern.elapsed = elapsed
		pickups.next_spawn = elapsed
		pickups._process(1.0)
		expect(pickups.active and pickups.remaining == 18.0, "Codex keep spawning throughout the run")
		expect(pickups.next_spawn >= elapsed + 24.0 and pickups.next_spawn <= elapsed + 34.0, "Late powerups retain the normal cadence")
	pickups.active = true
	pickups.remaining = 10.0
	pickups.kindling_remaining = 8.0
	paused = true
	scene.end_run(true)
	expect(not is_instance_valid(pickups.sentinel) and pickups.stillness_remaining == 0 and pickups.frozen_enemies.is_empty(), "End Run removes Sentinel and clears freeze ownership")
	expect(not pickups.timers.visible and not pickups.frost_wave.visible, "End Run clears pickup timers and frost wave")
	expect(not paused and not pickups.active and pickups.kindling_remaining == 0 and scene.get_node("MajorEffects").flare_left == 0 and not pickups.status.visible, "Paused End Run clears all pickup state and visuals")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	expect(not saved.has("pickups") and not saved.has("kindling_remaining"), "Temporary effects stay out of saves")
	scene.continue_to_preparation()
	scene.start_run()
	expect(pickups.next_spawn == 12.0 and not pickups.active, "Restart resets cadence")
	expect(pickups.explained_kinds.is_empty(), "Restart enables first-offer explanations again")
	pickups.active = true
	pickups.kindling_remaining = 8.0
	scene.lantern.take_damage(1000)
	expect(not pickups.active and pickups.kindling_remaining == 0, "Death also clears effects")
	scene.free()
	var restored = load("res://main.tscn").instantiate()
	restored.save_path = path
	root.add_child(restored)
	var prep = restored.get_node("PreparationUI")
	await process_frame
	prep.codex_button.pressed.emit()
	var page = prep.codex_page.powerups
	expect(page.is_visible_in_tree() and page.progress.text == "4 / 12 discovered", "Discoveries survive death and a fresh game instance")
	expect(root.gui_get_focus_owner() == prep.codex_page.selected, "Focus starts on the selected Codex section")
	for kind in restored.pickups.Kind.values():
		var revealed: bool = page.grid.get_child(kind).get_child(1).is_visible_in_tree()
		expect(revealed == (kind <= restored.pickups.Kind.STILLNESS), "Only the four collected pickups are revealed")
	prep.go_back()
	expect(root.gui_get_focus_owner() == prep.codex_button, "Back returns to Codex in the refuge")
	restored.free()
	DirAccess.remove_absolute(path)
	if failures == 0:
		print("PASS: pickup spawn bounds/cadence throughout the run, collection, income expiry, explosion radius, pause, expiration, end/death/restart and save isolation")
	quit(1 if failures else 0)
