extends VBoxContainer

const STYLE = preload("res://ui/ui_style.gd")
const MENU = preload("res://ui/night_menu.gd")
const BADGE = preload("res://ui/achievement_badge.gd")
var game: Node2D
var rows: Dictionary = {}
var progress: Label
var status: Label
var retry_button: Button


func setup(owner_game: Node2D) -> void:
	game = owner_game
	add_theme_constant_override("separation", 8)
	progress = STYLE.label("", 16, Color("#ffd17b"))
	progress.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(progress)
	for entry in game.achievements.CATALOG:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		add_child(row)
		var portrait := BADGE.new(entry.id)
		row.add_child(portrait)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = SIZE_EXPAND_FILL
		info.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(info)
		var title := STYLE.label(entry.name, 17)
		info.add_child(title)
		info.add_child(STYLE.label(entry.description, 14, MENU.NOTE))
		var state := STYLE.label("", 14)
		state.autowrap_mode = TextServer.AUTOWRAP_OFF
		state.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(state)
		rows[entry.id] = {"portrait": portrait, "title": title, "state": state}
	status = STYLE.label("", 12, Color("#bfd0d8"))
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(status)
	retry_button = Button.new()
	retry_button.text = "Sync achievements"
	retry_button.custom_minimum_size.y = 44
	MENU.option(retry_button)
	retry_button.pressed.connect(game.achievements.retry_sync)
	add_child(retry_button)
	game.achievements.changed.connect(refresh)
	refresh()


func refresh() -> void:
	var tracker: Node = game.achievements
	var earned: Array = tracker.data.get("unlocked", [])
	progress.text = "%d / %d unlocked" % [earned.size(), tracker.CATALOG.size()]
	for entry in tracker.CATALOG:
		var unlocked: bool = entry.id in earned
		var row: Dictionary = rows[entry.id]
		row.portrait.earned = unlocked
		row.portrait.queue_redraw()
		row.title.add_theme_color_override("font_color", MENU.PALE if unlocked else MENU.SILVER)
		row.state.text = "Unlocked" if unlocked else "Locked"
		row.state.add_theme_color_override("font_color", MENU.GOLD if unlocked else MENU.NOTE)
	status.text = tracker.status_text()
	if not game.leaderboard_eligible():
		status.text += "\nAssisted progress cannot earn new achievements."
	retry_button.disabled = tracker.sending or tracker.api_url.is_empty() or not tracker.readable or not tracker.data.get("started", false)
