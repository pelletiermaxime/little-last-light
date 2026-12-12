extends Node

signal changed
signal hdr_changed
const FPS_LIMITS: Array[int] = [60, 100, 0]
const DISPLAY_MODES: Array[String] = ["Fullscreen", "Borderless fullscreen", "Windowed"]
const WINDOW_MODES: Array[int] = [DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN, DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_WINDOWED]
var fps_limit := 0
var vsync := true
# Preserve the player's choice when moving to a screen that cannot use it.
var hdr_preferred := true
var hdr_available := false
var hdr_enabled := false
var hdr_peak := 0.0
var display_mode := "Windowed"
var windowed_size := Vector2i.ZERO
var windowed_maximized := false
var settings_path := "user://display-settings.cfg"
var resize_timer: Timer
const VISUAL_OPTIONS := ["strong_danger_cues", "reduce_effects", "show_turret_ranges"]
enum Quality { LOW, MEDIUM, HIGH }
const QUALITY_NAMES := ["Low", "Medium", "High"]
var quality := Quality.MEDIUM if OS.has_feature("web") else Quality.HIGH
var strong_danger_cues := false
var reduce_effects := false
var show_turret_ranges := true

func cycle_quality() -> void:
	quality = ((quality + 1) % QUALITY_NAMES.size()) as Quality
	save_settings()
	changed.emit()

func set_visual_option(key: String, value: bool) -> void:
	if key not in VISUAL_OPTIONS:
		return
	set(key, value)
	save_settings()
	changed.emit()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()
	# The root Window applies its initial project settings as it enters the tree.
	# Restore after that initialization, before listening for user resizing.
	call_deferred("_restore_window")

func _restore_window() -> void:
	apply()
	if desktop_controls():
		# Output support can change without a resize or a change in peak
		# brightness, including when the player previously switched HDR off.
		if RenderingServer.get_current_rendering_method() != "gl_compatibility":
			var monitor := Timer.new()
			monitor.wait_time = 0.5
			monitor.timeout.connect(refresh_hdr)
			add_child(monitor)
			monitor.start()
		resize_timer = Timer.new()
		resize_timer.one_shot = true
		resize_timer.wait_time = 0.4
		add_child(resize_timer)
		resize_timer.timeout.connect(remember_window_size)
		get_window().size_changed.connect(func(): resize_timer.start())

func remember_window_size() -> void:
	if desktop_controls() and _capture_window_state(get_window().mode, get_window().size):
		save_settings()

func _capture_window_state(mode: int, size: Vector2i) -> bool:
	# Maximized dimensions must not replace the size used when unmaximizing.
	# Fullscreen and minimized windows retain the last normal window state.
	if mode not in [Window.MODE_WINDOWED, Window.MODE_MAXIMIZED]:
		return false
	var maximized := mode == Window.MODE_MAXIMIZED
	var state_changed := maximized != windowed_maximized
	windowed_maximized = maximized
	if not maximized and size != windowed_size:
		windowed_size = size
		state_changed = true
	return state_changed

func fitted_window_size(available: Vector2i) -> Vector2i:
	var preferred := windowed_size
	if preferred.x <= 0 or preferred.y <= 0:
		preferred = Vector2i(Vector2(available) * 0.85)
	return preferred.min((available - Vector2i(32, 64)).max(Vector2i.ONE)).max(Vector2i.ONE)

func desktop_controls() -> bool:
	return not OS.has_feature("web") and DisplayServer.get_name() != "headless"

func refresh_hdr() -> void:
	if not desktop_controls() or RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return
	var window := get_window()
	var id := window.get_window_id()
	var supported := DisplayServer.window_is_hdr_output_supported(id)
	var request := supported and hdr_preferred
	if window.hdr_output_requested != request:
		window.hdr_output_requested = request
		window.use_hdr_2d = request
	var enabled := request and DisplayServer.window_is_hdr_output_enabled(id)
	# Zero denotes the normal sRGB canvas. Linear HDR can legitimately have
	# no brightness above reference white on a screen at maximum brightness.
	var peak := clampf(window.get_output_max_linear_value(), 1.0, 3.0) if request else 0.0
	if hdr_available == supported and hdr_enabled == enabled and hdr_peak == peak:
		return
	hdr_available = supported
	hdr_enabled = enabled
	hdr_peak = peak
	RenderingServer.global_shader_parameter_set("hdr_peak", peak)
	hdr_changed.emit()

func toggle_hdr() -> void:
	refresh_hdr()
	if not hdr_available:
		return
	hdr_preferred = not hdr_preferred
	refresh_hdr()
	save_settings()

func set_fps_limit(value: int) -> void:
	if value not in FPS_LIMITS:
		return
	fps_limit = value
	Engine.max_fps = value
	save_settings()
	changed.emit()

func set_vsync(value: bool) -> void:
	vsync = value
	if desktop_controls():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	save_settings()
	changed.emit()

func set_display_mode(value: String) -> void:
	if value not in DISPLAY_MODES:
		return
	if desktop_controls():
		_capture_window_state(get_window().mode, get_window().size)
	display_mode = value
	_apply_display_mode()
	save_settings()
	changed.emit()

func apply() -> void:
	Engine.max_fps = fps_limit
	if desktop_controls():
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
		_apply_display_mode()
		refresh_hdr()
	changed.emit()

func _apply_display_mode() -> void:
	if not desktop_controls():
		return
	_apply_window(get_window(), DisplayServer.screen_get_usable_rect())

func _apply_window(window: Window, available: Rect2i) -> void:
	# Use Window properties so later Godot updates cannot restore stale geometry.
	window.mode = WINDOW_MODES[DISPLAY_MODES.find(display_mode)]
	if display_mode == "Windowed":
		windowed_size = fitted_window_size(available.size)
		window.borderless = false
		window.size = windowed_size
		window.position = available.position + (available.size - windowed_size) / 2
		if windowed_maximized:
			window.mode = Window.MODE_MAXIMIZED

func load_settings() -> void:
	var config := ConfigFile.new()
	hdr_preferred = true
	if config.load(settings_path) != OK:
		return
	for key in VISUAL_OPTIONS:
		set(key, bool(config.get_value("visual", key, key == "show_turret_ranges")))
	var saved_quality = config.get_value("visual", "quality", quality)
	if saved_quality is int and saved_quality in Quality.values():
		quality = saved_quality
	var saved_fps := int(config.get_value("display", "fps_limit", 0))
	fps_limit = saved_fps if saved_fps in FPS_LIMITS else 0
	vsync = bool(config.get_value("display", "vsync", true))
	hdr_preferred = bool(config.get_value("display", "hdr", true))
	var saved_mode := str(config.get_value("display", "mode", "Windowed"))
	display_mode = saved_mode if saved_mode in DISPLAY_MODES else "Windowed"
	windowed_size = config.get_value("display", "windowed_size", Vector2i.ZERO)
	windowed_maximized = bool(config.get_value("display", "windowed_maximized", false))
	# Replace the old fixed default once; keep previously chosen custom sizes.
	if not config.has_section_key("display", "window_size_version") and windowed_size == Vector2i(1280, 720):
		windowed_size = Vector2i.ZERO

func save_settings() -> void:
	var config := ConfigFile.new()
	for key in VISUAL_OPTIONS:
		config.set_value("visual", key, get(key))
	config.set_value("visual", "quality", quality)
	config.set_value("display", "fps_limit", fps_limit)
	config.set_value("display", "vsync", vsync)
	config.set_value("display", "hdr", hdr_preferred)
	config.set_value("display", "mode", display_mode)
	config.set_value("display", "windowed_size", windowed_size)
	config.set_value("display", "windowed_maximized", windowed_maximized)
	config.set_value("display", "window_size_version", 1)
	var error := config.save(settings_path)
	if error != OK:
		push_warning("Could not save display preferences: %s" % error_string(error))
