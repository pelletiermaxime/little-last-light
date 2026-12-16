extends SceneTree

func _initialize() -> void:
	call_deferred("check")

func joy(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 3
	event.button_index = button
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)

func stick(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 3
	event.axis = axis
	event.axis_value = value
	root.push_input(event)

func settle() -> void:
	for frame in range(6):
		await process_frame

func check() -> void:
	var scene = load("res://main.tscn").instantiate()
	scene.save_path = "/tmp/lll-navigation-unused-%d.json" % OS.get_process_id()
	root.add_child(scene)
	current_scene = scene
	scene.banked_energy = 10000
	root.size = Vector2i(1280, 800)
	var prep = scene.get_node("PreparationUI")
	var build = scene.get_node("BuildController")
	var controls = scene.get_node("Controls")
	prep.open_view(prep.View.UPGRADES)
	await settle()
	var workshop = prep.workshop
	var original: Rect2 = prep.card.get_global_rect()
	assert(root.gui_get_focus_owner() == workshop.tabs.lantern)
	assert(workshop.tabs.tidecaller.disabled and not workshop.portraits.tidecaller.revealed)
	assert(workshop.tabs.stormglass.disabled and workshop.tabs.eclipse.disabled)
	stick(JOY_AXIS_LEFT_Y, 0.8)
	assert(root.gui_get_focus_owner() == workshop.tabs.all)
	controls._process(0.36)
	assert(root.gui_get_focus_owner() == workshop.tabs.damage)
	stick(JOY_AXIS_LEFT_Y, 0)
	joy(JOY_BUTTON_DPAD_UP)
	joy(JOY_BUTTON_DPAD_RIGHT)
	assert(root.gui_get_focus_owner() == build.damage_button)
	scene.damage_level = 5
	scene.banked_energy = 180
	build._update_interface()
	joy(JOY_BUTTON_A)
	assert(scene.damage_level == 5 and scene.banked_energy == 180)
	joy(JOY_BUTTON_DPAD_DOWN)
	joy(JOY_BUTTON_A)
	assert(scene.fire_rate_level == 0 and scene.banked_energy == 180)
	assert(not workshop.affordable.all and workshop.affordable.pulse)
	joy(JOY_BUTTON_DPAD_LEFT)
	assert(root.gui_get_focus_owner() == workshop.tabs.all)
	joy(JOY_BUTTON_DPAD_DOWN)
	joy(JOY_BUTTON_DPAD_DOWN)
	assert(workshop.category == "pulse")
	scene.slow_levels = {"slow_rate": 2, "slow_strength": 2, "slow_duration": 1}
	build._update_interface()
	joy(JOY_BUTTON_DPAD_RIGHT)
	joy(JOY_BUTTON_DPAD_DOWN)
	assert(root.gui_get_focus_owner() == prep.slow_buttons.slow_strength)
	assert(workshop.preview.kind == "slow_strength")
	joy(JOY_BUTTON_DPAD_DOWN)
	joy(JOY_BUTTON_DPAD_DOWN)
	assert(root.gui_get_focus_owner() == prep.effects.freeze)
	joy(JOY_BUTTON_DPAD_RIGHT)
	joy(JOY_BUTTON_A)
	assert(scene.pulse_effect == "brittle" and scene.banked_energy == 180)
	await settle()
	assert(prep.card.get_global_rect() == original)
	joy(JOY_BUTTON_B)
	prep.open_view(prep.View.UPGRADES)
	assert(root.gui_get_focus_owner() == workshop.tabs.pulse)
	scene.unlocked_towers.append("tidecaller")
	root.size = Vector2i(640, 480)
	root.content_scale_size = Vector2i(640, 480)
	build._update_interface()
	await settle()
	var small: Rect2 = prep.card.get_global_rect()
	for tab in workshop.tabs.values():
		if tab.disabled:
			continue
		tab.grab_focus()
		await settle()
		assert(small == prep.card.get_global_rect() and root.get_visible_rect().encloses(small))
		for kind in workshop.GROUPS[workshop.category]:
			var button: Button = workshop.buttons[kind]
			assert(button.is_visible_in_tree() and small.encloses(button.get_global_rect()))
			button.mouse_entered.emit()
			assert(workshop.preview.kind == kind and workshop.selected == kind)
	assert(scene.banked_energy == 180 and get_nodes_in_group("turrets").size() == 1)
	assert(not get_nodes_in_group("enemies").size())
	joy(JOY_BUTTON_DPAD_RIGHT)
	assert(root.gui_get_focus_owner() == prep.tide_buttons.undertow)
	joy(JOY_BUTTON_DPAD_DOWN)
	joy(JOY_BUTTON_DPAD_DOWN)
	assert(root.gui_get_focus_owner() == prep.tide_buttons.rising_waters)
	joy(JOY_BUTTON_A)
	assert(scene.tide_levels.rising_waters == 1 and scene.banked_energy == 120)
	prep.open_view(prep.View.PLACEMENT)
	build.ember_button.grab_focus()
	joy(JOY_BUTTON_DPAD_DOWN)
	assert(root.gui_get_focus_owner() == build.tide_button)
	joy(JOY_BUTTON_A)
	assert(build.placing and build.preview.turret_type == "tidecaller")
	joy(JOY_BUTTON_B)
	prep.go_back()
	build.start_button.grab_focus()
	joy(JOY_BUTTON_DPAD_RIGHT)
	assert(root.gui_get_focus_owner() == prep.place_button, "Other vertical menus retain their existing navigation")
	scene.unlocked_towers.assign(scene.BOSS_TOWERS)
	prep.open_view(prep.View.UPGRADES)
	var display = root.get_node("DisplaySettings")
	display.reduce_effects = false
	display.changed.emit()
	for key in workshop.portraits:
		workshop.tabs[key].grab_focus()
		await settle()
		var icon = workshop.portraits[key]
		assert(icon.clock > 0 and icon.clock == workshop.preview.portrait.clock)
		assert(icon.charge == workshop.preview.portrait.charge)
		for other in workshop.portraits:
			if other != key:
				assert(workshop.portraits[other].clock == 0)
	display.reduce_effects = true
	display.changed.emit()
	await settle()
	var stopped: float = workshop.preview.motion_time
	await settle()
	assert(stopped == workshop.preview.motion_time and not workshop.preview.is_processing())
	scene.free()
	DirAccess.remove_absolute("/tmp/lll-navigation-unused-%d.json" % OS.get_process_id())
	print("PASS: workshop categories, D-pad/stick, affordability, effects, remembered focus, previews and compact fit")
	quit()
