extends CanvasLayer

@onready var menu = $SettingsMenu
@onready var volume_button: Button = menu.volume_button
@onready var mute_button: Button = menu.sound_button
@onready var display_mode_button: Button = menu.display_mode_button
@onready var fps_button: Button = menu.fps_button
@onready var vsync_button: Button = menu.vsync_button
@onready var reset_button: Button = menu.get_node("Center/Panel/Padding/Content/ResetProgressButton")
@onready var reset_confirmation: VBoxContainer = menu.get_node("Center/Panel/Padding/Content/ResetConfirmation")
@onready var reset_cancel: Button = reset_confirmation.get_node("CancelButton")
@onready var reset_confirm: Button = reset_confirmation.get_node("ConfirmButton")
@onready var reset_warning: Label = reset_confirmation.get_node("Warning")
@onready var reset_warning_text: String = reset_warning.text
var return_focus: Control
var reset_pending := false
var assistance_open := false
var visual_open := false
var mix_open := false
@onready var mix_button: Button = menu.options.get_node("Sound/MixButton")
@onready var mix_page: VBoxContainer = menu.get_node("Center/Panel/Padding/Content/MixPage")
const VISUAL_CONTROLS := {"StrongDangerCues": "strong_danger_cues", "ReduceEffects": "reduce_effects", "ShowTurretRanges": "show_turret_ranges"}
@onready var visual_page: VBoxContainer = menu.get_node("Center/Panel/Padding/Content/VisualPage")
@onready var visual_button: Button = menu.options.get_node("Sound/VisualButton")
@onready var assistance_button: Button = menu.options.get_node("Sound/AssistanceButton")
var behind: CanvasLayer
@onready var assistance_page: VBoxContainer = menu.get_node("Center/Panel/Padding/Content/AssistancePage")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	menu.hide()
	mix_button.pressed.connect(func(): _show_mix(true))
	mix_page.get_node("BackButton").pressed.connect(func(): _show_mix(false))
	for group in GameAudio.mix:
		var button: Button = mix_page.get_node(String(group).capitalize())
		button.pressed.connect(func():
			GameAudio.set_mix(group, fmod(GameAudio.mix[group] + 0.25, 1.25))
		)
	GameAudio.settings_changed.connect(_refresh_mix)
	_refresh_mix()
	reset_button.pressed.connect(_ask_reset)
	reset_cancel.pressed.connect(_cancel_reset)
	reset_confirm.pressed.connect(_confirm_reset)
	assistance_button.pressed.connect(func(): _show_assistance(true))
	assistance_page.get_node("BackButton").pressed.connect(func(): _show_assistance(false))
	assistance_page.get_node("DamageTaken").pressed.connect(func():
		var main = get_parent()
		main.set_damage_taken(main.DAMAGE_FACTORS[(main.DAMAGE_FACTORS.find(main.damage_taken_factor) + 1) % main.DAMAGE_FACTORS.size()])
		_refresh_assistance()
	)
	visual_button.pressed.connect(func(): _show_visual(true))
	visual_page.get_node("BackButton").pressed.connect(func(): _show_visual(false))
	visual_page.get_node("Quality").pressed.connect(DisplaySettings.cycle_quality)
	DisplaySettings.changed.connect(_refresh_quality)
	_refresh_quality()
	for control in VISUAL_CONTROLS:
		visual_page.get_node(control).toggled.connect(func(value: bool): DisplaySettings.set_visual_option(VISUAL_CONTROLS[control], value))
	for pair in [["CheapUpgrades", "cheap_upgrades"], ["ShortNight", "short_night"], ["SlowEnemies", "slow_enemies"]]:
		assistance_page.get_node(pair[0]).toggled.connect(func(enabled: bool):
			get_parent().set_assist(pair[1], enabled)
			_refresh_assistance()
		)


func _refresh_mix() -> void:
	for group in GameAudio.mix:
		var label := String(group).capitalize()
		mix_page.get_node(label).text = "%s  %d%%" % [label, roundi(GameAudio.mix[group] * 100)]


func _show_mix(opened: bool) -> void:
	mix_open = opened
	_refresh_reset_view()
	if opened:
		mix_page.get_node("Effects").grab_focus()
	else:
		mix_button.grab_focus()


func _show_assistance(opened: bool) -> void:
	assistance_open = opened
	_refresh_reset_view()
	_refresh_assistance()
	if opened:
		if get_parent().phase == get_parent().Phase.PREPARATION:
			assistance_page.get_node("CheapUpgrades").grab_focus()
		else:
			assistance_page.get_node("BackButton").grab_focus()
	else:
		assistance_button.grab_focus()


func _refresh_assistance() -> void:
	var main = get_parent()
	assistance_page.get_node("DamageTaken").text = "Damage taken: %d%%%s" % [roundi(main.damage_taken_factor * 100), " · invincible" if main.damage_taken_factor == 0 else ""]
	assistance_page.get_node("DamageTaken").disabled = main.phase != main.Phase.PREPARATION
	for pair in [["CheapUpgrades", "cheap_upgrades"], ["ShortNight", "short_night"], ["SlowEnemies", "slow_enemies"]]:
		var button: CheckButton = assistance_page.get_node(pair[0])
		button.set_pressed_no_signal(main.assists[pair[1]])
		button.disabled = main.phase != main.Phase.PREPARATION
	assistance_page.get_node("Status").text = "Eligible progress · assists off" if main.leaderboard_eligible() else "Assisted progress · leaderboards disabled"
	if main.phase != main.Phase.PREPARATION:
		assistance_page.get_node("Status").text += "\nSettings are locked until preparation."
	if not main.save_message.is_empty():
		assistance_page.get_node("Status").text += "\n" + main.save_message

func is_open() -> bool:
	return menu.visible

func _refresh_quality() -> void:
	visual_page.get_node("Quality").text = "Graphics quality: " + DisplaySettings.QUALITY_NAMES[DisplaySettings.quality]


func _show_visual(opened: bool) -> void:
	visual_open = opened
	_refresh_reset_view()
	for control in VISUAL_CONTROLS:
		visual_page.get_node(control).set_pressed_no_signal(DisplaySettings.get(VISUAL_CONTROLS[control]))
	if opened:
		visual_page.get_node("StrongDangerCues").grab_focus()
	else:
		visual_button.grab_focus()

func open(from: Control) -> void:
	return_focus = from
	behind = get_parent().get_node("PauseScreen" if get_tree().paused else "PreparationUI")
	behind.hide()
	menu.refresh()
	menu.show()
	_refresh_reset_view()
	volume_button.grab_focus()
	GameAudio.play(&"confirm")

func close() -> void:
	if mix_open:
		_show_mix(false)
		return
	if visual_open:
		_show_visual(false)
		return
	if assistance_open:
		_show_assistance(false)
		return
	if reset_pending:
		_cancel_reset()
		return
	menu.hide()
	if is_instance_valid(behind):
		behind.show()
		behind = null
	if is_instance_valid(return_focus) and return_focus.is_visible_in_tree():
		return_focus.grab_focus()
	GameAudio.play(&"back")


func _refresh_reset_view() -> void:
	var home := not reset_pending and not assistance_open and not visual_open and not mix_open
	for child in menu.get_node("Center/Panel/Padding/Content").get_children():
		child.visible = home
	menu.content.get_node("Crest").show()
	mix_page.visible = mix_open
	reset_confirmation.visible = reset_pending
	assistance_page.visible = assistance_open
	visual_page.visible = visual_open
	assistance_button.text = "Assistance · assisted progress" if not get_parent().leaderboard_eligible() else "Assistance"
	if menu.touch_layout:
		menu.get_node("Center").scroll_vertical = 0
	reset_button.visible = home and get_parent().phase == get_parent().Phase.PREPARATION
	menu._fit_content.call_deferred()


func _ask_reset() -> void:
	if not is_open() or get_parent().phase != get_parent().Phase.PREPARATION:
		return
	reset_pending = true
	reset_warning.text = reset_warning_text
	_refresh_reset_view()
	reset_cancel.grab_focus()
	GameAudio.play(&"confirm")


func _cancel_reset() -> void:
	reset_pending = false
	_refresh_reset_view()
	reset_button.grab_focus()
	GameAudio.play(&"back")


func _confirm_reset() -> void:
	if not reset_pending:
		return
	if get_parent().reset_progress():
		reset_confirm.disabled = true
		reset_cancel.disabled = true
	else:
		reset_warning.text = "Could not reset progress. Your current progress is unchanged. Check that the save location is writable and try again."

func _unhandled_input(_event: InputEvent) -> void:
	if is_open():
		get_viewport().set_input_as_handled()

func _on_settings_menu_closed() -> void:
	close()
