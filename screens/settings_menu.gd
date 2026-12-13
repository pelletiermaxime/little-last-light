extends Control

signal closed

const MENU := preload("res://ui/night_menu.gd")
var touch_layout := false

@onready var content := $Center/Panel/Padding/Content
@onready var options := $Center/Panel/Padding/Content/Options
@onready var volume_button: Button = options.get_node("Sound/VolumeButton")
@onready var sound_button: Button = options.get_node("Sound/SoundButton")
@onready var display_mode_button: Button = options.get_node("Display/DisplayModeButton")
@onready var fps_button: Button = options.get_node("Display/FPSButton")
@onready var vsync_button: Button = options.get_node("Display/VSyncButton")
@onready var hdr_button: Button = options.get_node("Display/HDRButton")

func _ready() -> void:
	$Background.color = MENU.VEIL
	$Center/Panel.add_theme_stylebox_override("panel", MENU.panel(0))
	content.get_node("Crest").motif = preload("res://ui/night_crest.gd").Motif.SETTINGS
	for title in content.find_children("Title", "Label"):
		MENU.heading(title, 32, MENU.PALE)
	for label in options.find_children("*Heading", "Label"):
		MENU.section(label)
	for label in content.find_children("Note", "Label"):
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color", MENU.NOTE)
	for button in content.find_children("*", "Button"):
		match button.name:
			"ResetProgressButton", "ConfirmButton":
				MENU.link(button, MENU.WARNING)
			"BackButton", "CancelButton":
				MENU.action(button, MENU.GOLD)
			_:
				MENU.option(button)
	MENU.action($BackButton, MENU.ICE)
	$BackButton.text = "‹   Back"
	for button in [volume_button, display_mode_button, fps_button]:
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	volume_button.draw.connect(_meter.bind(volume_button, ""))
	for group in GameAudio.mix:
		var channel: Button = content.get_node("MixPage/" + String(group).capitalize())
		channel.alignment = HORIZONTAL_ALIGNMENT_LEFT
		channel.draw.connect(_meter.bind(channel, group))
	for button in [sound_button, vsync_button, hdr_button]:
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.draw.connect(_switch.bind(button))
	for button in [options.get_node("Sound/MixButton"), options.get_node("Sound/AssistanceButton"), options.get_node("Sound/VisualButton")]:
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.draw.connect(_arrow.bind(button))
		for state in ["normal", "hover", "pressed", "focus"]:
			button.get_theme_stylebox(state).content_margin_right = 36
	content.get_node("AssistancePage/Status").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.get_node("ResetConfirmation/Warning").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var note: Label = options.get_node("Display/DisplayNote")
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_color_override("font_color", MENU.NOTE)
	if OS.has_feature("web"):
		note.text = "Your browser controls display mode and VSync."
	GameAudio.settings_changed.connect(_refresh_audio_labels)
	DisplaySettings.changed.connect(_refresh_display_labels)
	DisplaySettings.hdr_changed.connect(_refresh_display_labels)
	hdr_button.pressed.connect(DisplaySettings.toggle_hdr)
	resized.connect(_fit_content)
	$Center/Panel.minimum_size_changed.connect(_fit_content.call_deferred)
	refresh()
	_fit_content.call_deferred()
	if is_visible_in_tree():
		volume_button.grab_focus()


func _meter(button: Button, channel: String) -> void:
	if button.size.x < 274:
		return
	var level: float = GameAudio.volume if channel.is_empty() else GameAudio.mix[channel]
	for i in 4:
		var p := Vector2(button.size.x - 77 + i * 16, button.size.y / 2 - 2)
		button.draw_rect(Rect2(p, Vector2(13, 4)), MENU.GOLD if i < roundi(level * 4) else Color("#40617e"))


func _switch(button: Button) -> void:
	if button.disabled:
		return
	var on: bool = not GameAudio.muted if button == sound_button else (DisplaySettings.vsync if button == vsync_button else DisplaySettings.hdr_enabled)
	var p := Vector2(button.size.x - 34, button.size.y / 2)
	button.draw_line(p - Vector2(9, 0), p + Vector2(9, 0), MENU.GOLD if on else MENU.NOTE, 2, true)
	button.draw_circle(p + Vector2(9 if on else -9, 0), 6, MENU.GOLD if on else MENU.NOTE, true, -1, true)


func _arrow(button: Button) -> void:
	var p := Vector2(button.size.x - 22, button.size.y / 2)
	button.draw_polyline(PackedVector2Array([p + Vector2(-4,-5), p + Vector2(1,0), p + Vector2(-4,5)]), MENU.ICE, 1.6, true)

func refresh() -> void:
	DisplaySettings.refresh_hdr()
	_refresh_audio_labels()
	_refresh_display_labels()
	_fit_content.call_deferred()

func _fit_content() -> void:
	if not is_inside_tree():
		return
	# Keep Back outside the scaled card so it stays thumb-sized on every page.
	var top_inset := 80.0
	var touch := get_node_or_null("../../TouchLayer/TouchControls")
	if touch != null and touch.enabled and not touch_layout:
		_enable_touch_layout()
	options.columns = 1 if size.x < 690 and (touch_layout or size.y > size.x) else 2
	var wide: bool = options.visible and options.columns == 2
	$Center/Panel.custom_minimum_size.x = 0 if touch_layout else (732 if wide else 484)
	if touch_layout:
		var width := minf(740.0 if wide else 520.0, size.x - 32.0)
		$Center.position = Vector2((size.x - width) / 2.0, top_inset)
		$Center.size = Vector2(width, maxf(1.0, size.y - top_inset - 16.0))
		return
	var minimum: Vector2 = $Center/Panel.get_combined_minimum_size()
	var available := (size - Vector2(32, top_inset + 16)).max(Vector2.ONE)
	var factor := minf(1.0, minf(available.x / minimum.x, available.y / minimum.y))
	$Center.scale = Vector2.ONE * factor
	var offset := 0.0 if size.x - minimum.x * factor > 300 else top_inset
	$Center.position = Vector2(0, offset)
	$Center.size = Vector2(size.x, maxf(1.0, size.y - offset * 1.2)) / factor


func _enable_touch_layout() -> void:
	touch_layout = true
	# Retain the existing node paths and signal connections when replacing the
	# desktop centering container with a swipeable phone viewport.
	var panel := $Center/Panel
	$Center.remove_child(panel)
	$Center.free()
	var scroller := ScrollContainer.new()
	scroller.name = "Center"
	scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroller.follow_focus = true
	add_child(scroller)
	move_child(scroller, 1)
	scroller.add_child(panel)
	panel.custom_minimum_size.x = 0
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	for control in panel.find_children("*", "Control", true, false):
		if control.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			control.mouse_filter = Control.MOUSE_FILTER_PASS
	for button in panel.find_children("*", "Button", true, false):
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _on_back_button_pressed() -> void:
	closed.emit()

func _on_volume_button_pressed() -> void:
	GameAudio.set_volume(fmod(GameAudio.volume + 0.25, 1.25))
	_refresh_audio_labels()
	GameAudio.play(&"confirm")


func _on_sound_button_pressed() -> void:
	GameAudio.set_muted(not GameAudio.muted)
	_refresh_audio_labels()
	GameAudio.play(&"confirm")

func _refresh_audio_labels() -> void:
	volume_button.text = "Master volume  %d%%" % roundi(GameAudio.volume * 100)
	sound_button.text = "Sound: Off" if GameAudio.muted else "Sound: On"

func _refresh_display_labels() -> void:
	var desktop := DisplaySettings.desktop_controls()
	display_mode_button.disabled = not desktop
	vsync_button.disabled = not desktop
	hdr_button.text = "HDR: On" if DisplaySettings.hdr_enabled else "HDR: Off"
	hdr_button.disabled = not DisplaySettings.hdr_available
	if hdr_button.disabled and hdr_button.has_focus():
		fps_button.grab_focus()
	for button in [display_mode_button, vsync_button, hdr_button]:
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL
	display_mode_button.text = "Display mode: %s" % DisplaySettings.display_mode if desktop else "Display mode: Browser controlled"
	vsync_button.text = ("VSync: On" if DisplaySettings.vsync else "VSync: Off") if desktop else "VSync: Browser controlled"
	var limit := DisplaySettings.fps_limit
	fps_button.text = "FPS limit: Unlimited" if limit == 0 else "FPS limit: %d" % limit

func _on_display_mode_button_pressed() -> void:
	var modes := DisplaySettings.DISPLAY_MODES
	var next_index := (modes.find(DisplaySettings.display_mode) + 1) % modes.size()
	DisplaySettings.set_display_mode(modes[next_index])
	_refresh_display_labels()
	GameAudio.play(&"confirm")

func _on_fps_button_pressed() -> void:
	var limits := DisplaySettings.FPS_LIMITS
	var next_index := (limits.find(DisplaySettings.fps_limit) + 1) % limits.size()
	DisplaySettings.set_fps_limit(limits[next_index])
	_refresh_display_labels()
	GameAudio.play(&"confirm")

func _on_vsync_button_pressed() -> void:
	DisplaySettings.set_vsync(not DisplaySettings.vsync)
	_refresh_display_labels()
	GameAudio.play(&"confirm")
