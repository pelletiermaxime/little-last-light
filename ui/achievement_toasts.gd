extends CanvasLayer

const STYLE = preload("res://ui/ui_style.gd")
const WIDTH := 340.0
const MARGIN := 16.0
var game: Node2D
var panel: PanelContainer
var label: Label
var queue: Array[String] = []
var remaining := 0.0


func setup(owner_game: Node2D) -> void:
	game = owner_game
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", STYLE.panel())
	add_child(panel)
	label = STYLE.label("", 16, Color("#ffd17b"))
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	panel.add_child(label)
	panel.hide()
	game.achievements.unlocked.connect(show_unlock)
	get_viewport().size_changed.connect(_layout)


func show_unlock(id: String) -> void:
	queue.append(id)
	# The final unlock fires just before the run ends. Wait for the results
	# layout before deciding whether there's room for its notification.
	if remaining <= 0.0 and id != "defeat_snuffer":
		_next()


func _next() -> void:
	if queue.is_empty():
		panel.hide()
		return
	if queue[0] == "defeat_snuffer" and game.phase == game.Phase.RESULTS:
		var results = game.get_node("ResultsScreen")
		# On compact screens the card would cover the notification. In that
		# case, keep it queued until the player returns to preparation.
		var space: float = results.card.get_global_rect().position.x
		if results.showing_records or results.overlay.modulate.a < 1.0 or space < WIDTH + MARGIN:
			panel.hide()
			return
	var id: String = queue.pop_front()
	for entry in game.achievements.CATALOG:
		if entry.id == id:
			label.text = "ACHIEVEMENT UNLOCKED\n%s\n%s" % [entry.name, entry.description]
	remaining = 4.0
	panel.show()
	_layout()
	game.get_node("/root/GameAudio").play(&"upgrade")


func _layout() -> void:
	var size := get_viewport().get_visible_rect().size
	panel.size = Vector2(minf(WIDTH, size.x - MARGIN * 2.0), 0)
	panel.position = Vector2(size.x - panel.size.x - MARGIN, MARGIN)
	if game.phase == game.Phase.RESULTS:
		panel.position = Vector2(MARGIN, size.y - panel.size.y - MARGIN)


func _process(delta: float) -> void:
	if remaining <= 0.0:
		if not queue.is_empty():
			_next()
		return
	remaining -= delta
	if remaining <= 0.0:
		_next()
