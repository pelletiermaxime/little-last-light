extends CanvasLayer

const STYLE = preload("res://ui/ui_style.gd")
const MENU := preload("res://ui/night_menu.gd")
const FULL_SUN_HOLD := 3.4
const RESULTS_FADE := 1.2
var main: Node2D
var overlay: ColorRect
var card: PanelContainer
var title: Label
var stats: HBoxContainer
@onready var forest := $Overlay/Forest
@onready var crest := $Overlay/Card/Content/SummaryPage/Crest
@onready var rule := $Overlay/Card/Content/SummaryPage/Rule
var best: Label
var save_notice: Label
var summary_page: VBoxContainer
var content: VBoxContainer
var continue_button: Button
var page_button: Button
var showing_records := false
@onready var run_stats = $Overlay/Card/Content/RunStats
@onready var defense = run_stats.get_node("DefenseStats")
@onready var actions: BoxContainer = $Overlay/Card/Content/Actions
@onready var defense_button: Button = actions.get_node("DefenseButton")
var dawn_tween: Tween
var defeat_tween: Tween
var normal_overlay_color: Color


func _ready() -> void:
	show()
	main = get_parent()
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	overlay = $Overlay
	normal_overlay_color = overlay.color
	card = $Overlay/Card
	summary_page = $Overlay/Card/Content/SummaryPage
	title = $Overlay/Card/Content/SummaryPage/Title
	stats = $Overlay/Card/Content/SummaryPage/Stats
	best = $Overlay/Card/Content/SummaryPage/Best
	content = $Overlay/Card/Content/RecordsHost
	save_notice = $Overlay/Card/Content/SaveNotice
	page_button = actions.get_node("PageButton")
	continue_button = actions.get_node("ContinueButton")
	MENU.link(page_button)
	MENU.link(defense_button, MENU.ICE)
	defense_button.pressed.connect(func(): show_page(false, not defense.visible))
	$Overlay/Card/Content/RecordsCrest.motif = crest.Motif.BOOK
	MENU.heading($Overlay/Card/Content/RecordsHeading, 32, MENU.PALE)
	rule.draw.connect(func(): MENU.rule(rule, rule.size / 2.0, rule.size.x * 0.46, MENU.GOLD if main.last_run.get("victory", false) else MENU.ICE))
	card.minimum_size_changed.connect(_layout.call_deferred)
	page_button.pressed.connect(func(): show_page(not showing_records))
	continue_button.pressed.connect(main.continue_to_preparation)
	get_viewport().size_changed.connect(_layout)
	overlay.hide()


func show_page(records: bool, report := false) -> void:
	var was_report: bool = defense.visible
	var changed: bool = showing_records != records or was_report != report
	var detail := records or report
	if overlay.visible and changed:
		get_node("/root/GameAudio").play(&"confirm" if detail else &"back")
	showing_records = records
	summary_page.visible = not detail
	content.visible = records
	run_stats.visible = report
	defense.visible = report
	defense_button.visible = not records
	page_button.visible = not report
	defense_button.text = "Back to summary" if report else "Run stats"
	actions.vertical = not report
	continue_button.size_flags_horizontal = Control.SIZE_FILL if report else Control.SIZE_EXPAND_FILL
	actions.move_child(defense_button, 0 if report else -1)
	for button in [defense_button, continue_button]:
		button.custom_minimum_size.x = 216 if report else 0
	if report:
		run_stats.present(main.last_run)
	$Overlay/Card/Content/RecordsCrest.visible = records
	$Overlay/Card/Content/RecordsHeading.visible = records
	page_button.text = "Back to summary" if records else ("Leaderboard & publish record" if not main.leaderboard_profile.pending.is_empty() else "Leaderboard")
	if detail:
		card.add_theme_stylebox_override("panel", MENU.panel(22))
	else:
		var panel := MENU.box(Color.TRANSPARENT)
		panel.set_content_margin_all(20)
		card.add_theme_stylebox_override("panel", panel)
	forest.visible = not detail
	overlay.color = MENU.VEIL if detail else Color.TRANSPARENT
	if changed and overlay.visible:
		if records:
			main.get_node("Controls").focus_default()
		elif report and run_stats.selected_button():
			run_stats.selected_button().grab_focus()
		elif report or was_report:
			defense_button.grab_focus()
		else:
			page_button.grab_focus()
	call_deferred("_layout")


func _layout() -> void:
	if not is_inside_tree() or not overlay.visible:
		return
	var viewport_size := get_viewport().get_visible_rect().size
	var width := 560 if showing_records else 448
	if defense.visible:
		run_stats.arrange(viewport_size.x < viewport_size.y)
		width = int(run_stats.custom_minimum_size.x) + 44
	card.size = Vector2(minf(width, viewport_size.x - 32), 0)
	STYLE.fit_card(card, viewport_size)
	if summary_page.visible:
		forest.arrange(viewport_size, card)


func show_results() -> void:
	var hud = main.get_node("GameHUD")
	var run: Dictionary = main.last_run
	var won: bool = run.victory
	var grove_complete: bool = run.get("grove_complete", false)
	var defeat: bool = not won and not run.voluntary
	forest.configure(false, won, defeat)
	crest.motif = crest.Motif.DAWN if won else (crest.Motif.EMBER if defeat else crest.Motif.MOON)
	crest.queue_redraw()
	rule.queue_redraw()
	title.text = "Dawn has come" if won else ("The light went out" if defeat else "Run ended")
	if grove_complete:
		title.text = "The fire fades"
	MENU.heading(title, 40 if won else 36, MENU.PALE if won else Color("#d6edff"))
	MENU.action(continue_button, MENU.GOLD if won else MENU.ICE)
	var record: Label = summary_page.get_node("Record")
	record.text = "The Snuffer defeated" if won else ""
	if run.new_best:
		record.text = "The Snuffer defeated  ·  New fastest clear!" if won else "New personal best!"
	if grove_complete:
		record.text = "The Furnace defeated"
	record.visible = not record.text.is_empty()
	var caption := "Clear time" if won else ("Run time" if run.voluntary or run.duration > main.night_duration() else "Time survived")
	stats.update_values(hud.format_time(run.duration), run.energy, caption)
	var bonus: Label = summary_page.get_node("Bonus")
	var rewards: Array[String] = []
	if run.boss_bonus > 0:
		var boss := "Smoldering One" if run.forest == main.forests.GROVE else "Drencher"
		rewards.append("Includes %d energy from the %s" % [int(run.boss_bonus), boss])
	if not main.earned_towers.is_empty():
		var names: Array = main.earned_towers.map(func(kind): return kind.capitalize())
		rewards.append(" & ".join(names) + " unlocked  ·  Codex / Towers")
	bonus.visible = not rewards.is_empty()
	bonus.text = "\n".join(rewards)
	summary_page.get_node("Balance").text = "%d energy available" % int(main.banked_energy)
	if run.assisted:
		best.text = "Assisted run · No records or leaderboard entry"
	elif run.new_best:
		best.text = ""
	elif won:
		best.text = "Fastest clear   " + hud.format_time(main.version_clears.get(main.game_version, 0.0))
	else:
		best.text = "Best survival   " + hud.format_time(main.best_time)
	best.visible = not best.text.is_empty()
	if won and not get_node("/root/DisplaySettings").reduce_effects:
		overlay.modulate.a = 0.0
		dawn_tween = create_tween()
		# Leave the full sun and drifting pollen in view after the last dawn note.
		dawn_tween.tween_interval(main.clearing.SUNRISE_SECONDS + FULL_SUN_HOLD)
		dawn_tween.tween_property(overlay, "modulate:a", 1.0, RESULTS_FADE).set_trans(Tween.TRANS_SINE)
	hud.leaderboard.reparent(content)
	hud.leaderboard.refresh()
	hud.scroll.hide()
	main.get_node("BuildController")._update_interface()
	show_page(false)
	overlay.show()
	_layout()
	# Banking and focus are ready while the flame goes out.
	if main.lantern.health <= 0 and not get_node("/root/DisplaySettings").reduce_effects:
		overlay.modulate.a = 0.0
		defeat_tween = create_tween()
		defeat_tween.tween_property(overlay, "modulate:a", 1.0, main.lantern.get_node("Light").OUT_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	continue_button.grab_focus()


func hide_results() -> void:
	if is_instance_valid(defeat_tween):
		defeat_tween.kill()
	overlay.modulate.a = 1.0
	if is_instance_valid(dawn_tween):
		dawn_tween.kill()
	overlay.color = normal_overlay_color
	card.remove_theme_stylebox_override("panel")
	var hud = main.get_node("GameHUD")
	hud.leaderboard.reparent(main.get_node("PreparationUI").records_host)
	hud.scroll.show()
	overlay.hide()
	continue_button.release_focus()


func _process(_delta: float) -> void:
	if overlay.visible:
		save_notice.text = main.save_message
		save_notice.visible = not main.save_message.is_empty()


func handle_dawn_input(event: InputEvent) -> bool:
	if not is_instance_valid(dawn_tween) or not dawn_tween.is_running():
		return false
	# Movement held through the final dodge shouldn't cut the sunrise short.
	if event.is_echo() or event is InputEventJoypadMotion:
		return true
	if not event.is_pressed():
		return false
	# A skip should never activate an invisible Continue or Leaderboard button.
	var hidden_button := overlay.modulate.a < 0.5
	dawn_tween.kill()
	overlay.modulate.a = 1.0
	return hidden_button


func _unhandled_input(event: InputEvent) -> void:
	if main.phase != main.Phase.RESULTS or event.is_echo():
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if event.is_action_pressed("start_run") or event.is_action_pressed("cancel_placement"):
		if (showing_records or defense.visible) and event.is_action_pressed("cancel_placement"):
			show_page(false)
		else:
			main.continue_to_preparation()
		get_viewport().set_input_as_handled()
