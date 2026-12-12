extends Control

const FOREST = preload("res://forest.gd")
const GOLD := Color("#ffcf7c")
const PALE := Color("#fff1ce")
const TEXT := Color("#d0ddeb")
const DIM := Color("#95acbf")
const INK := Color("#192130")
const GREEN := Color("#92e4bb")
const RULE := Color("#293d4e")
const CONFIG := "user://launcher.cfg"

var forest := FOREST.new()
var serif := SystemFont.new()
var settings := ConfigFile.new()
var page := Control.new()
var options := Control.new()
var play: Button
var alternate: Button
var status: Label
var error_label: Label
var progress: ProgressBar
var refresh: Button
var gear: Button
var heading: Label
var tag: Label
var date: Label
var notes: VBoxContainer
var rollback: Button
var auto: Button
var dev_path := ""
var job := -1
var job_path := ""
var action := ""
var state := {}
var installed := {}
var latest := {}
var previous := {}
var current_notes := ""
var poll_time := 0.0
var boot := true
var quick_left := 0.0
var install_play := false
var shortcuts := ""
var shortcut_buttons: Array[Button] = []


func _ready() -> void:
	serif.font_names = PackedStringArray(["Georgia", "Liberation Serif", "Times New Roman", "DejaVu Serif"])
	get_window().min_size = Vector2i(740, 453)
	var screen := DisplayServer.screen_get_usable_rect()
	if screen.size.x > 0 and (screen.size.x < 1130 or screen.size.y < 738):
		get_window().size = Vector2i(Vector2(1130,692)*minf(screen.size.x/1170.0,screen.size.y/750.0))
		get_window().move_to_center()
	settings.load(CONFIG)
	forest.motion = _pref("motion", true)
	add_child(forest)
	var dev := _bin().path_join("development.txt")
	if FileAccess.file_exists(dev):
		dev_path = FileAccess.get_file_as_string(dev).strip_edges()
	_make_controls()
	var args := OS.get_cmdline_user_args()
	install_play = args.has("--install-play")
	if install_play:
		auto.button_pressed = args.has("--auto=1")
		_save("auto",auto.button_pressed)
	_start("check","auto" if auto.button_pressed and not install_play and not args.has("--updated") else "-")


func _bin() -> String:
	return OS.get_executable_path().get_base_dir()


func _pref(key: String, fallback: bool) -> bool:
	return settings.get_value("launcher", key, fallback)


func _save(key: String, value: bool) -> void:
	settings.set_value("launcher", key, value)
	if settings.save(CONFIG) != OK:
		_error("Could not save preferences.")


func _box(color: Color, radius: int, stroke := Color.TRANSPARENT) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	if stroke.a > 0:
		box.border_color = stroke
		box.set_border_width_all(1)
	return box


func _place(parent: Node, node: Control, bounds: Rect2) -> void:
	parent.add_child(node)
	node.position = bounds.position
	node.size = bounds.size


func _label(parent: Node, content: String, bounds: Rect2, px: int, color: Color, center := false) -> Label:
	var l := Label.new()
	l.text = content
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(parent,l,bounds)
	return l


func _button(parent: Node, content: String, bounds: Rect2, callback: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = content
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 22 if primary else 15)
	b.add_theme_color_override("font_color", INK if primary else TEXT)
	b.add_theme_color_override("font_hover_color", INK if primary else GOLD)
	b.add_theme_color_override("font_pressed_color",INK if primary else PALE)
	b.add_theme_color_override("font_focus_color",INK if primary else GOLD)
	b.add_theme_color_override("font_disabled_color",Color("#93a3b2"))
	var bg := _box(GOLD, 9, Color("#fff0b8")) if primary else _box(Color("#142637"),7,RULE)
	if primary:
		bg.shadow_size = 8
		bg.shadow_color = Color("#08090890")
		bg.border_width_bottom = 4
		bg.border_color = Color("#cd8b44")
	b.add_theme_stylebox_override("normal",bg)
	b.add_theme_stylebox_override("hover",_box(Color("#ffe3a4"),9,PALE) if primary else _box(Color("#203447"),7,Color("#93784c")))
	b.add_theme_stylebox_override("pressed",_box(Color("#e8aa59") if primary else RULE,8))
	b.add_theme_stylebox_override("focus",_box(Color.TRANSPARENT,8,PALE))
	b.add_theme_stylebox_override("disabled",_box(Color("#172535"),8,RULE))
	b.pressed.connect(callback)
	_place(parent,b,bounds)
	return b


func _icon(b: Button, kind: String) -> void:
	var c := GOLD if b.is_hovered() else DIM
	var o := b.size/2
	if kind == "refresh":
		b.draw_arc(o, 9, -0.48, 4.8, 30, c, 2, true)
		b.draw_colored_polygon(PackedVector2Array([o+Vector2(5,-9), o+Vector2(-1,-14),o+Vector2(-1,-4)]),c)
	elif kind == "settings":
		b.draw_arc(o, 7.8, 0, TAU, 28, c, 2.6, true)
		b.draw_circle(o,3,c,true,-1,true)
		for i in 8:
			var dir := Vector2.from_angle(i*TAU/8)
			b.draw_line(o+dir*7,o+dir*11,c,3,true)
	else:
		b.draw_line(o+Vector2(-7,-7),o+Vector2(7,7),c,2,true)
		b.draw_line(o+Vector2(-7,7),o+Vector2(7,-7),c,2,true)


func _switch(parent: Node, title: String, key: String, y: int, default_on: bool) -> Button:
	var b := _button(parent,"",Rect2(678,y,413,42),func(): pass)
	b.toggle_mode = true
	b.flat = true
	b.button_pressed = _pref(key,default_on)
	b.tooltip_text = title
	b.draw.connect(func():
		var bg := GOLD if b.button_pressed else Color("#35485c")
		b.draw_style_box(_box(bg,11),Rect2(369,10,44,22))
		b.draw_circle(Vector2(402 if b.button_pressed else 380,21),8,INK if b.button_pressed else DIM,true,-1,true)
	)
	_label(b,title,Rect2(0,0,348,42),16,TEXT)
	b.toggled.connect(func(value):
		if key in ["menu","desktop"]:
			_sync_shortcuts(key+("-on" if value else "-off"),b,value)
			return
		_save(key,value)
		if key == "motion":
			forest.motion = value
	)
	return b


func _sync_shortcuts(command := "query", changed: Button = null, requested := false) -> void:
	if shortcuts.is_empty():
		return
	var flags := OS.execute(shortcuts,[command])
	for i in shortcut_buttons.size():
		var b := shortcut_buttons[i]
		b.disabled = flags < 0 or flags > 3
		b.set_pressed_no_signal(not b.disabled and (flags & (1 << i)) != 0)
		if b == changed and (b.disabled or b.button_pressed != requested):
			_error("Could not change that shortcut. Check for another shortcut with the same name.")


func _make_controls() -> void:
	_place(self,page,Rect2(0,0,0,0))
	_place(self,options,Rect2(0,0,0,0))
	options.hide()
	heading = _label(self,"What's new",Rect2(678,33,304,52),34,PALE)
	heading.add_theme_font_override("font",serif)
	refresh = _button(self,"",Rect2(1001,39,40,40),func(): _start("check"))
	refresh.tooltip_text = "Check for updates"
	refresh.draw.connect(_icon.bind(refresh,"refresh"))
	gear = _button(self,"",Rect2(1051,39,40,40),_toggle_options)
	gear.tooltip_text = "Launcher settings"
	gear.draw.connect(func(): _icon(gear,"close" if options.visible else "settings"))
	tag = _label(page,"",Rect2(678,99,85,28),15,GOLD,true)
	tag.add_theme_stylebox_override("normal",_box(Color("#332c27"),5,Color("#624f34")))
	date = _label(page,"",Rect2(779,99,310,28),15,DIM)
	for y in [150,596]:
		var rule := ColorRect.new()
		rule.color = RULE
		_place(page,rule,Rect2(678,y,413,1))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_place(page,scroll,Rect2(678,169,424,408))
	var track := _box(Color("#172936"),3)
	track.content_margin_left = 3
	track.content_margin_right = 3
	scroll.get_v_scroll_bar().add_theme_stylebox_override("scroll",track)
	scroll.get_v_scroll_bar().add_theme_stylebox_override("grabber",_box(Color("#687c8d"),3))
	notes = VBoxContainer.new()
	notes.custom_minimum_size.x = 398
	notes.add_theme_constant_override("separation",15)
	scroll.add_child(notes)
	auto = _switch(page,"Automatic updates","auto",621,true)
	auto.tooltip_text = "Install new releases when the launcher opens"
	if OS.has_feature("windows") and FileAccess.file_exists(_bin().path_join("Shortcuts.exe")):
		shortcuts = _bin().path_join("Shortcuts.exe")
		auto.tooltip_text = "Keep the launcher and game updated when you open Little Last Light"
		shortcut_buttons.append(_switch(options,"Start menu shortcut","menu",510,false))
		shortcut_buttons.append(_switch(options,"Desktop shortcut","desktop",557,false))
	_switch(options,"Quick play","quick",105,false)
	_label(options,"Start the game automatically after a short countdown.",Rect2(678,147,425,28),14,DIM)
	_switch(options,"Animated fireflies","motion",192,true)
	_label(options,"Installation",Rect2(678,273,400,36),21,PALE)
	rollback = _button(options,"No earlier version",Rect2(678,327,413,46),_rollback)
	_label(options,"Switching versions pauses automatic updates.\nYour game saves stay in their original folder.",Rect2(678,385,420,58),14,DIM)
	_button(options,"Open install folder",Rect2(678,465,413,44),func(): OS.shell_open(OS.get_user_data_dir()))
	if not dev_path.is_empty() and shortcuts.is_empty():
		_button(options,"Launch development build",Rect2(678,523,413,44),_development)
	_button(options,"Back to release notes",Rect2(678,620,413,44),_toggle_options)
	play = _button(self,"Checking…",Rect2(160,557,320,61),_primary,true)
	play.draw.connect(_decorate_play)
	alternate = _button(self,"",Rect2(160,633,320,37),_secondary)
	alternate.hide()
	status = _label(self,"Checking for updates",Rect2(24,631,592,32),15,PALE,true)
	status.add_theme_constant_override("outline_size",5)
	status.add_theme_color_override("font_outline_color",Color("#030914"))
	progress = ProgressBar.new()
	progress.show_percentage = false
	progress.add_theme_stylebox_override("background",_box(RULE,4))
	progress.add_theme_stylebox_override("fill",_box(GOLD,4))
	_place(self,progress,Rect2(160,624,320,5))
	progress.hide()
	error_label = _label(self,"",Rect2(58,456,524,84),16,PALE,true)
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var bg := _box(Color("#160f18ef"),8,Color("#e59c5d"))
	bg.set_content_margin_all(10)
	error_label.add_theme_stylebox_override("normal",bg)
	error_label.hide()


func _decorate_play() -> void:
	if play.disabled:
		return
	play.draw_style_box(_box(Color.TRANSPARENT,6,Color("#9c5c2260")),Rect2(5,5,310,48))
	for x in [25,295]:
		play.draw_colored_polygon(PackedVector2Array([Vector2(x,23),Vector2(x+4,29),Vector2(x,35),Vector2(x-4,29)]),Color("#9e642d"))

func _toggle_options() -> void:
	boot = false
	quick_left = 0
	options.visible = not options.visible
	if options.visible:
		_sync_shortcuts()
	page.visible = not options.visible
	heading.text = "Settings" if options.visible else "What's new"
	gear.tooltip_text = "Back to release notes" if options.visible else "Launcher settings"
	gear.queue_redraw()
	_render()


func _show_notes(release: Dictionary) -> void:
	var version: String = release.get("Tag","")
	if version == current_notes:
		return
	current_notes = version
	tag.text = version
	date.text = release.get("Date","")
	for child in notes.get_children():
		notes.remove_child(child)
		child.queue_free()
	for line in str(release.get("Notes","")).split("\n",false):
		if line.begins_with("#"):
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",10)
		notes.add_child(row)
		var mark := _label(row,"◆",Rect2(),12,GOLD)
		mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		mark.custom_minimum_size.y = 23
		var body := _label(row,line.trim_prefix("- ").replace("**",""),Rect2(),16,TEXT)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		body.add_theme_constant_override("line_spacing",3)
	notes.get_parent().scroll_vertical = 0


func _start(operation: String, expected := "-") -> void:
	if job >= 0:
		return
	quick_left = 0
	action = operation
	error_label.hide()
	var id := str(OS.get_process_id())+str(Time.get_ticks_usec())
	job_path = "user://job-"+id+".json"
	var tool := _bin().path_join("keeper.exe" if OS.has_feature("windows") else "keeper")
	job = OS.create_process(tool,[OS.get_user_data_dir(),id,action,expected])
	if job < 0:
		_error("The updater is missing. Keep the launcher and keeper together.")
	state.Phase = "Checking for updates" if action=="check" else "Preparing installation"
	state.SetupSize = 0
	state.Received = 0
	_render()


func _error(message: String) -> void:
	quick_left = 0
	error_label.text = message
	error_label.show()


func _process(delta: float) -> void:
	if quick_left > 0:
		quick_left = maxf(0.0, quick_left-delta)
		if quick_left == 0:
			_launch()
		else:
			_render()
	if job < 0:
		return
	poll_time -= delta
	if poll_time > 0:
		return
	poll_time = 0.12
	var finished := not OS.is_process_running(job)
	if FileAccess.file_exists(job_path):
		var data = JSON.parse_string(FileAccess.get_file_as_string(job_path))
		if data is Dictionary:
			state = data
			installed = data.Current if data.Current else {}
			previous = data.Previous if data.Previous else {}
			if data.Latest:
				latest = data.Latest
			elif action=="check":
				latest = {}
	if not finished:
		_render()
		return
	job = -1
	DirAccess.remove_absolute(ProjectSettings.globalize_path(job_path))
	if state.get("Phase")!="done":
		_error("The updater stopped. Check free disk space and try again.")
	elif state.get("Restart",false):
		get_tree().quit()
		return
	elif state.Error:
		_error(state.Error)
	elif action=="rollback":
		auto.button_pressed = false
		latest = {}
		_toggle_options()
	elif action=="check" and _available() and (auto.button_pressed or (install_play and installed.is_empty())):
		_start("install",latest.Tag)
		return
	elif install_play and not installed.is_empty():
		install_play = false
		_launch()
		return
	elif boot and not installed.is_empty() and _pref("quick",false) and not _available():
		quick_left = 3.0
	boot = false
	install_play = false
	_render()


func _available() -> bool:
	if latest.is_empty():
		return false
	if installed.is_empty():
		return true
	var a := str(latest.Tag).substr(1).split(".")
	var b := str(installed.Tag).substr(1).split(".")
	for i in 3:
		if int(a[i])!=int(b[i]):
			return int(a[i])>int(b[i])
	return false


func _render() -> void:
	var busy := job>=0
	var can_play := not installed.is_empty()
	var v: String = installed.get("Tag","")
	_show_notes(latest if not latest.is_empty() else installed)
	tag.visible = not current_notes.is_empty()
	var setup_size := float(state.get("SetupSize",0))
	progress.visible = busy and (action=="install" or setup_size>0)
	refresh.disabled = busy
	rollback.disabled = busy or previous.is_empty()
	rollback.text = "No earlier version" if previous.is_empty() else "Switch to "+str(previous.Tag)
	play.disabled = busy and (not can_play or action=="rollback" or setup_size>0)
	alternate.hide()
	status.show()
	if busy:
		play.text = "Play "+v if can_play else ("Installing…" if progress.visible else "Checking…")
		status.text = state.Phase
		if progress.visible and not latest.is_empty():
			progress.value = 100.0*float(state.get("Received",0))/(setup_size if setup_size>0 else float(latest.Size))
			status.text += "   ·   %d%%" % int(progress.value)
	elif _available():
		play.text = ("Update to " if can_play else "Install ")+str(latest.Tag)
		if can_play:
			status.hide()
			alternate.text = "Play installed  ·  "+v
			alternate.show()
		else:
			status.text = "Download   ·   %.1f MB" % (float(latest.Size)/1000000.0)
	elif can_play:
		play.text = "Play"
		status.text = v + ("   ·   Offline" if error_label.visible else ("   ·   Updates paused" if latest.is_empty() else "   ·   Up to date"))
		if quick_left>0:
			status.hide()
			alternate.text = "Starting in %ds   ·   Cancel" % ceili(quick_left)
			alternate.show()
	else:
		play.text = "Retry"
		status.text = "No installed version"


func _primary() -> void:
	if job<0 and _available():
		_start("install",latest.Tag)
	elif not installed.is_empty():
		_launch()
	else:
		_start("check")


func _secondary() -> void:
	if quick_left>0:
		quick_left = 0
		_render()
	else:
		_launch()


func _launch() -> void:
	quick_left = 0
	var path := OS.get_user_data_dir().path_join(installed.Folder).path_join(state.Exe)
	if FileAccess.file_exists(path) and OS.create_process(path,[])>0:
		get_tree().quit()
	else:
		_error("Could not open this build. Refresh to check your installation.")
		_render()


func _development() -> void:
	if FileAccess.file_exists(dev_path.path_join("project.godot")) and OS.create_process("godot",["--path",dev_path])>0:
		get_tree().quit()
	else:
		_error("Check the project location and Godot installation.")


func _rollback() -> void:
	if not previous.is_empty():
		# Persist before switching so closing during the swap cannot undo it.
		auto.button_pressed = false
		_start("rollback",previous.Tag)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if options.visible:
			_toggle_options()
		elif quick_left>0:
			_secondary()
	elif event.is_action_pressed("ui_accept") and not play.disabled and not options.visible:
		_primary()
