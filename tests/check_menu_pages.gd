extends SceneTree

var scene: Node2D

func _initialize() -> void:
	call_deferred("check")

func settle() -> void:
	for frame in range(6):
		await process_frame

func visible_inside(control: Control) -> void:
	assert(control.is_visible_in_tree(), "Action must be visible")
	assert(Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(control.get_global_rect()), "Action must fit in the viewport")

func records_layout(panel, card: Control, back: Button) -> Array:
	return [card.get_global_rect(), panel.scores_rows.get_child(0).global_position,
		panel.previous_page.get_global_rect(), panel.next_page.get_global_rect(),
		panel.refresh_scores.get_global_rect(), back.get_global_rect()]

func check() -> void:
	root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(640, 480)
	var path := "/tmp/lll-menu-pages-%d.json" % OS.get_process_id()
	scene = load("res://main.tscn").instantiate()
	scene.save_path = path
	root.add_child(scene)
	current_scene = scene
	scene.set_process(false)
	var panel = scene.get_node("GameHUD").leaderboard
	panel.api_url = ""
	await settle()
	scene.start_run()
	scene.lantern.elapsed = 236
	scene.lantern.energy = 1383
	scene.end_run(true)
	var results = scene.get_node("ResultsScreen")
	await settle()
	assert(scene.find_children("*", "ScrollContainer", true, false).is_empty(), "All upgrade groups fit without scrolling")
	visible_inside(results.continue_button)
	visible_inside(results.page_button)
	visible_inside(results.defense_button)
	results.defense_button.pressed.emit()
	await settle()
	visible_inside(results.card)
	visible_inside(results.defense_button)
	visible_inside(results.continue_button)
	results.defense_button.pressed.emit()
	await settle()
	assert(not panel.is_visible_in_tree(), "Summary has its own page")
	results.page_button.pressed.emit()
	await settle()
	visible_inside(panel.publish)
	visible_inside(panel.username)
	visible_inside(results.continue_button)
	assert(not panel.notice.text.is_empty(), "Offline publishing notice stays in the layout")
	panel.rankings_button.pressed.emit()
	var scores: Array = []
	for index in range(10):
		scores.append({"rank": index + 1, "username": "Long_username_1234567", "durationMs": 474629, "energyInvested": 3290})
	panel._scores_completed(HTTPRequest.RESULT_SUCCESS, 200, [], JSON.stringify(scores).to_utf8_buffer())
	await settle()
	assert(panel.scores_rows.get_child_count() == 3)
	visible_inside(panel.next_page)
	visible_inside(panel.refresh_scores)
	visible_inside(results.continue_button)
	var controls = scene.get_node("Controls")
	var controller_event := InputEventJoypadButton.new()
	controller_event.device = 3
	controller_event.button_index = JOY_BUTTON_LEFT_STICK
	controller_event.pressed = true
	root.push_input(controller_event)
	panel.next_page.grab_focus()
	var event := InputEventJoypadButton.new()
	event.device = 3
	event.button_index = JOY_BUTTON_A
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)
	assert(panel.page_index == 1 and panel.scores_rows.get_child(0).get_node("Rank").text == "#4", "Controller advances exactly one leaderboard page")
	await settle()
	var full_page := records_layout(panel, results.card, results.continue_button)
	panel._change_page(2)
	await settle()
	assert(panel.scores_rows.get_child_count() == 1 and panel.next_page.disabled)
	assert(records_layout(panel, results.card, results.continue_button) == full_page, "Post-run Records stays still on the last page")
	results.continue_button.pressed.emit()
	var prep = scene.get_node("PreparationUI")
	for view in prep.View.values():
		prep.open_view(view)
		await settle()
		if view == prep.View.RECORDS:
			panel._scores_completed(HTTPRequest.RESULT_SUCCESS, 200, [], JSON.stringify(scores.slice(0, 4)).to_utf8_buffer())
			await settle()
			full_page = records_layout(panel, prep.card, prep.back_button)
			panel.next_page.pressed.emit()
			await settle()
			assert(panel.scores_rows.get_child_count() == 1)
			assert(records_layout(panel, prep.card, prep.back_button) == full_page, "Main menu Records stays still on the last page")
			panel.previous_page.pressed.emit()
			await settle()
			assert(records_layout(panel, prep.card, prep.back_button) == full_page, "Previous restores the scores without moving controls")
		visible_inside(prep.forest_map.canvas if view == prep.View.MAP else prep.card)
		if view == prep.View.UPGRADES:
			for tab in prep.workshop.tabs.values():
				if tab.disabled:
					continue
				tab.grab_focus()
				await settle()
				for button in controls.menu_controls():
					visible_inside(button)
		else:
			for button in controls.menu_controls():
				visible_inside(button)
	scene.free()
	DirAccess.remove_absolute(path)
	print("PASS: grouped upgrades fit without scrolling, visible results footer, ranking pages, controller pagination, all preparation menus fit at 640x480")
	quit()
