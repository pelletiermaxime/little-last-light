extends SceneTree

# godot --windowed --resolution 1280x800 --script tests/sound_lab.gd
# Append -- --eclipse to hear the two Eclipse cues together on startup.
# Append -- --pulse to compare Frostbell sounds at the base firing rate.
# Append -- --beam to compare Watchlight beams with the charge.
# Independent of the game scene. No progress, network or saved mix changes.
const LIB := preload("res://tests/sound_library.gd")
const MENU := preload("res://ui/night_menu.gd")
const PORTRAIT := preload("res://ui/codex_portrait.gd")
const GOLD := MENU.GOLD
const MINT := Color("#77e1c9")
const INK := Color("#0e2034")
const BOARD := Vector2(1240, 738)
var audio
var board := Control.new()
var cards := Control.new()
var mixer := Control.new()
var waveform := Control.new()
var flat := AudioStreamPlayer.new()
var spatial := AudioStreamPlayer2D.new()
var preview
var sounds := {}
var extra := {}
var entries := {}
var tabs := {}
var presets := {}
var pads := {}
var tracks := {}
var compare := {}
var description: Label
var title: Label
var info: Label
var transport: Button
var repeat: Button
var status: Label
var selected := "stormglass"
var scene := "Chain"
var woodland := false
var lightning := "Chain"
var choices := {}
var choice_buttons := {}
var original_button: Button
var woodland_button: Button
var variants := {}
var peaks := PackedFloat32Array()
var listening := false
var mixing := false
var elapsed := 0.0
var solo := ""


func _initialize() -> void:
	_open.call_deferred()


func _open() -> void:
	root.title = "Little Last Light   ·   Sound lab"
	root.content_scale_size = Vector2i.ZERO
	root.min_size = Vector2i(900, 550)
	audio = root.get_node("GameAudio")
	audio.muted = false
	audio.volume = 0.5
	audio.mix = audio.DEFAULT_MIX.duplicate()
	for cue in audio.SOUNDS:
		sounds[String(cue)] = audio.SOUNDS[cue]
	sounds.merge(LIB.EXTRA)
	for cue in LIB.EXTRA:
		var player := AudioStreamPlayer.new()
		player.stream = sounds[cue][0]
		root.add_child(player)
		extra[cue] = player
	for page in LIB.PAGES.values():
		entries.merge(page)
	assert(entries.size() == sounds.size())
	root.add_child(flat)
	root.add_child(spatial)
	spatial.attenuation = 0.0
	spatial.max_distance = 100000.0
	root.add_child(board)
	board.size = BOARD
	root.size_changed.connect(_fit)
	_fit()
	RenderingServer.set_default_clear_color(Color("#040d1a"))
	_build()
	if "--beam" in OS.get_cmdline_user_args():
		selected = "watchlight"
		scene = "Beam"
	elif "--pulse" in OS.get_cmdline_user_args():
		selected = "pulse"
		scene = "Pulse"
	elif "--eclipse" in OS.get_cmdline_user_args():
		selected = "eclipse_cast"
		scene = "Eclipse"
	_page("Clouds" if scene == "Chain" else "Towers")
	_preset(scene)
	_select(selected, false)
	root.window_input.connect(_handle_input)
	if scene in ["Beam", "Pulse", "Eclipse"]:
		_play_loop()


func _fit() -> void:
	var available := root.get_visible_rect().size
	board.scale = Vector2.ONE * minf(available.x / BOARD.x, available.y / BOARD.y)
	board.position = (available - BOARD * board.scale) / 2.0


func _put(parent: Control, item: Control, x: float, y: float, w: float, h: float) -> void:
	parent.add_child(item)
	item.position = Vector2(x, y)
	item.size = Vector2(w, h)


func _label(parent: Control, caption: String, x: float, y: float, w: float, px := 15, tint := MENU.SILVER) -> Label:
	var item := Label.new()
	item.text = caption
	item.add_theme_font_size_override("font_size", px)
	item.add_theme_color_override("font_color", tint)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(parent, item, x, y, w, px + 8)
	return item


func _button(parent: Control, caption: String, x: float, y: float, w: float, h: float, action: Callable) -> Button:
	var b := Button.new()
	b.text = caption
	MENU.option(b, 4)
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(action)
	_put(parent, b, x, y, w, h)
	return b


func _mark(b: Button, on: bool, color := GOLD) -> void:
	b.add_theme_stylebox_override("normal", MENU.box(Color(color, 0.17) if on else INK, color if on else Color("#263e54")))
	b.add_theme_color_override("font_color", color if on else MENU.SILVER)
	if b.toggle_mode:
		b.add_theme_stylebox_override("pressed", MENU.box(Color(color, 0.25), color))
		b.add_theme_color_override("font_pressed_color", color)


func _slider(parent: Control, x: float, y: float, w: float, value: float, change: Callable) -> HSlider:
	var slider := HSlider.new()
	slider.value = value
	slider.value_changed.connect(change)
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_put(parent, slider, x, y, w, 28)
	return slider


func _build() -> void:
	var icon := TextureRect.new()
	icon.texture = preload("res://art/lantern.svg")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_put(board, icon, 16, 10, 58, 58)
	var heading := _label(board, "Sound lab", 82, 12, 220, 35, MENU.PALE)
	heading.add_theme_font_override("font", MENU.serif())
	_label(board, "Towers", 282, 25, 68, 15, MENU.NOTE)
	original_button = _button(board, "A   In game", 350, 18, 108, 40, _switch.bind(false))
	woodland_button = _button(board, "B   Woodland", 465, 18, 119, 40, _switch.bind(true))
	status = _label(board, "", 605, 25, 173, 14, MINT)
	var master := _label(board, "Volume   50%", 780, 25, 124)
	_slider(board, 900, 22, 152, 50, func(value):
		master.text = "Volume   %d%%" % value
		audio.volume = value / 100.0
		audio._mix_active()
		_levels()
	)
	_button(board, "Stop all   [Esc]", 1078, 18, 142, 40, _stop)
	for x in [16, 628]:
		var panel := Panel.new()
		panel.add_theme_stylebox_override("panel", MENU.panel(0))
		_put(board, panel, x, 84, 596, 638)
	_label(board, "Sound library", 38, 101, 260, 23, MENU.PALE)
	_label(board, "%d sounds   /   Click to hear one alone" % sounds.size(), 308, 110, 285, 14, MENU.NOTE)
	_label(board, "Mix bench", 650, 101, 220, 23, MENU.PALE)
	_label(board, "Scripted loops   /   Live controls", 976, 110, 238, 14, MENU.NOTE)
	for i in LIB.PAGES.size():
		var tab: String = LIB.PAGES.keys()[i]
		tabs[tab] = _button(board, tab, 38 + i * 93, 147, 87, 36, _page.bind(tab))
	var step := 558.0 / LIB.SCENES.size()
	for i in LIB.SCENES.size():
		var key: String = LIB.SCENES.keys()[i]
		var caption := "Shot" if key == "One shot" else key
		presets[key] = _button(board, caption, 650 + i * step, 147, step - 6, 36, _preset.bind(key))
		presets[key].add_theme_font_size_override("font_size", 13)
	_put(board, cards, 38, 199, 552, 318)
	title = _label(board, "", 38, 531, 280, 20, GOLD)
	info = _label(board, "", 329, 536, 264, 14, MENU.NOTE)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	description = _label(board, "", 38, 565, 548, 15)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_put(board, waveform, 38, 624, 320, 60)
	waveform.draw.connect(_draw_wave)
	_button(board, "Replay", 377, 632, 102, 44, _listen)
	repeat = _button(board, "Repeat", 489, 632, 101, 44, _repeat)
	repeat.toggle_mode = true
	_put(board, mixer, 650, 201, 552, 458)
	transport = _button(board, "Play loop", 650, 661, 185, 44, _play_loop)
	_mark(transport, true, MINT)
	_button(board, "Reset mix", 848, 661, 116, 44, _reset_mix)
	_label(board, "M   Mute      S   Solo", 1048, 671, 156, 14, MENU.NOTE)
	_stop()


func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _page(page: String) -> void:
	_clear(cards)
	pads.clear()
	variants.clear()
	for key in tabs:
		_mark(tabs[key], key == page)
	for cue in LIB.PAGES[page]:
		var i := pads.size()
		var entry: Array = entries[cue]
		var b := _button(cards, "", i % 2 * 281, floori(i / 2.0) * 54, 271, 48, _select.bind(cue))
		b.tooltip_text = entry[1]
		if entry.size() == 3:
			var art := PORTRAIT.new(entry[2], MENU.ICE)
			art.revealed = true
			_put(b, art, 5, 2, 44, 44)
		else:
			_label(b, "%02d" % (i + 1), 15, 12, 31, 15, MENU.NOTE)
		_label(b, entry[0], 57, 11, 195, 16)
		var triangle := Polygon2D.new()
		triangle.polygon = PackedVector2Array([Vector2(247, 18), Vector2(256, 24), Vector2(247, 30)])
		triangle.color = GOLD
		b.add_child(triangle)
		pads[cue] = b
		_mark(b, cue == selected)
	if page == "Clouds":
		for name in LIB.LIGHTNING:
			var button := _button(cards, name, variants.size() * 140, 122, 132, 48, _choose_lightning.bind(name))
			button.tooltip_text = "Woodland Stormglass   /   " + name
			variants[name] = button
		_refresh_switch()


func _refresh_switch() -> void:
	_mark(original_button, not woodland and choices.is_empty())
	_mark(woodland_button, woodland, MINT)
	for name in choice_buttons:
		_mark(choice_buttons[name], not woodland and _choice(_comparison_cue()) == name, MINT)
	for name in variants:
		_mark(variants[name], woodland and name == lightning, MINT)


func _stream(cue: String) -> AudioStream:
	if woodland:
		if cue == "stormglass":
			return LIB.LIGHTNING[lightning]
		if cue in LIB.WOODLAND:
			return LIB.WOODLAND[cue]
	if cue in choices:
		return LIB.OPTIONS[cue][choices[cue]]
	return sounds[cue][0]


func _choose_lightning(name: String) -> void:
	lightning = name
	selected = "stormglass"
	_switch(true)


func _switch(use_woodland: bool) -> void:
	woodland = use_woodland
	choices.clear()
	_refresh_switch()
	if selected in LIB.WOODLAND or selected == "stormglass":
		_select(selected, not mixing)


func _comparison_cue() -> String:
	return "watchlight" if scene == "Beam" else "pulse"


func _choice(cue: String) -> String:
	return choices.get(cue, LIB.OPTIONS[cue].keys()[0])


func _choose_sound(choice: String) -> void:
	var cue := _comparison_cue()
	woodland = false
	if LIB.OPTIONS[cue][choice] == sounds[cue][0]:
		choices.erase(cue)
	else:
		choices[cue] = choice
	_refresh_switch()
	_select(cue, not mixing)
	if mixing:
		_stop()
		_play_loop()


func _select(cue: String, play := true) -> void:
	selected = cue
	for key in pads:
		_mark(pads[key], key == selected)
	var stream := _stream(cue)
	title.text = entries[cue][0]
	if woodland and cue == "stormglass":
		title.text += "   /   " + lightning
	if not woodland and cue in LIB.OPTIONS:
		title.text += "   /   " + _choice(cue)
	description.text = entries[cue][1]
	if woodland and cue == "stormglass" and lightning == "Chain":
		description.text = "A thunder roll and two electric jumps. In a volley only the first charge brings thunder."
	info.text = "%s   /   %.2f s   /   %.1f dB" % [cue, stream.get_length(), sounds[cue][1]]
	# Decode the amplitude envelope directly from the selected asset.
	var decoder := stream.instantiate_playback()
	decoder.start()
	peaks.clear()
	var count := maxi(1, roundi(stream.get_length() * AudioServer.get_mix_rate() / 106.0))
	for i in 106:
		var peak := 0.0
		for frame in decoder.mix_audio(1.0, count):
			peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
		peaks.append(peak)
	decoder.stop()
	waveform.queue_redraw()
	if play:
		_listen()


func _draw_wave() -> void:
	var progress := 0.0
	if listening:
		progress = preview.get_playback_position() / preview.stream.get_length()
	for i in peaks.size():
		var height := clampf(sqrt(peaks[i]) * 28, 1, 29)
		var ink := GOLD if i < progress * peaks.size() else Color("#548097")
		waveform.draw_rect(Rect2(i * 3, 30 - height, 2, height * 2), ink)


func _repeat() -> void:
	_mark(repeat, repeat.button_pressed)
	if repeat.button_pressed and not listening:
		_listen()


func _listen() -> void:
	_stop()
	listening = true
	# Centered positional cues use a different stereo gain than flat streams.
	spatial.position = root.get_visible_rect().get_center()
	preview = spatial if selected in audio.POSITIONAL else flat
	preview.stream = _stream(selected)
	_levels()
	if AudioServer.get_driver_name() != "Dummy":
		preview.play()
	status.text = entries[selected][0]


func _levels() -> void:
	if listening:
		preview.volume_db = _preview_level(selected)
	for cue in extra:
		extra[cue].volume_db = _preview_level(cue)


func _preview_level(cue: String) -> float:
	var group: StringName = &"ambience" if cue in ["rainfall", "thunder", "wind", "wick"] else audio._group(cue)
	return sounds[cue][1] + linear_to_db(audio.gain(group))


func _stop() -> void:
	elapsed = 0.0
	listening = false
	mixing = false
	flat.stop()
	spatial.stop()
	for player in audio.players.values() + extra.values():
		player.stop()
	audio.active.clear()
	audio.cooldowns.clear()
	audio.duck_left = 0
	status.text = "Ready"
	transport.text = "Play loop"
	waveform.queue_redraw()
	mixer.queue_redraw()


func _preset(key: String) -> void:
	var resume := mixing
	_stop()
	_clear(mixer)
	scene = key
	solo = ""
	tracks.clear()
	compare.clear()
	choice_buttons.clear()
	for name in presets:
		_mark(presets[name], name == scene, MINT)
	var pattern: Array = LIB.SCENES[key]
	_label(mixer, pattern[1], 0, 0, 545, 15, MENU.NOTE)
	_label(mixer, "LAYER", 0, 35, 160, 12, MINT)
	_label(mixer, "TIMING   /   %.1f s" % pattern[0], 183, 35, 138, 12, MINT)
	_label(mixer, "LEVEL", 334, 35, 78, 12, MINT)
	for cue in pattern[2]:
		var y := 61 + tracks.size() * 30
		var track := {"y": y, "times": pattern[2][cue]}
		tracks[cue] = track
		_label(mixer, entries[cue][0], 0, y + 3, 176, 14)
		track.slider = _slider(mixer, 331, y, 114, 100, func(_v): _update_tracks())
		track.mute = _button(mixer, "M", 463, y, 39, 28, _update_tracks)
		track.mute.toggle_mode = true
		track.solo = _button(mixer, "S", 511, y, 39, 28, _solo.bind(cue))
		# Muting the output bus keeps the original timing, pitch and priority
		# decisions intact, and can reveal a running loop mid-phrase.
		var player = extra[cue] if cue in extra else audio.players[cue]
		if player.bus == &"Master":
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, "Lab_" + cue)
			player.bus = "Lab_" + cue
		track.bus = AudioServer.get_bus_index("Lab_" + cue)
	if scene in ["Pulse", "Beam"]:
		var cue := _comparison_cue()
		var portrait := PORTRAIT.new(entries[cue][2], MINT)
		portrait.revealed = true
		_put(mixer, portrait, 210, 140, 132, 132)
		var options: Dictionary = LIB.OPTIONS[cue]
		var hint := _label(mixer, "%s is the in-game sound. Try your selection in Swarm, too." % options.keys()[0], 0, 300, 552, 15, MENU.PALE)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for choice in options:
			choice_buttons[choice] = _button(mixer, choice, 140 * choice_buttons.size(), 347, 132, 46, _choose_sound.bind(choice))
		_refresh_switch()
	elif scene == "Eclipse":
		var eye := PORTRAIT.new("eclipse", Color("#c591ff"))
		eye.revealed = true
		_put(mixer, eye, 206, 174, 140, 140)
		var hint := _label(mixer, "Use Solo to hear the opening or the pull on its own.", 0, 329, 552, 16, MENU.PALE)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	elif scene == "Chain":
		for i in 3:
			var portrait := PORTRAIT.new("pursuer", MENU.ICE)
			portrait.revealed = true
			_put(mixer, portrait, 44 + i * 178, 198, 108, 108)
		var hint := _label(mixer, "Each strike hits the center, then jumps to either side.", 0, 326, 552, 16, MENU.PALE)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	elif scene == "One shot":
		for i in 2:
			var portrait := PORTRAIT.new("damage" if i == 0 else "pursuer", GOLD if i == 0 else MENU.ICE)
			portrait.revealed = true
			_put(mixer, portrait, 53 if i == 0 else 379, 162, 120, 120)
		var hint := _label(mixer, "Compare the two layers of a single attack", 0, 306, 552, 16, MENU.PALE)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for cue in ["shot", "hit", ""]:
			var text := "Both together" if cue == "" else ("Tower only" if cue == "shot" else "Hit only")
			compare[cue] = _button(mixer, text, 10 + 180 * compare.size(), 354, 171, 46, _compare.bind(cue))
	if not mixer.draw.is_connected(_draw_tracks):
		mixer.draw.connect(_draw_tracks)
	_update_tracks()
	if resume:
		_play_loop()


func _solo(cue: String) -> void:
	solo = "" if solo == cue else cue
	_update_tracks()


func _compare(cue: String) -> void:
	_reset_mix()
	solo = cue
	_update_tracks()
	_stop()
	_play_loop()


func _update_tracks() -> void:
	for cue in tracks:
		var t: Dictionary = tracks[cue]
		var muted: bool = t.mute.button_pressed
		t.on = (cue == solo if solo else not muted) and t.slider.value > 0
		AudioServer.set_bus_mute(t.bus, not t.on)
		AudioServer.set_bus_volume_db(t.bus, linear_to_db(maxf(0.0001, t.slider.value / 100.0)))
		t.slider.tooltip_text = "%d%%" % t.slider.value
		_mark(t.mute, muted, MENU.WARNING)
		_mark(t.solo, cue == solo, MINT)
	for cue in compare:
		_mark(compare[cue], tracks.shot.on == (cue != "hit") and tracks.hit.on == (cue != "shot"), GOLD)
	mixer.queue_redraw()


func _reset_mix() -> void:
	solo = ""
	for t in tracks.values():
		t.mute.button_pressed = false
		t.slider.set_value_no_signal(100)
	_update_tracks()


func _draw_tracks() -> void:
	var length: float = LIB.SCENES[scene][0]
	if scene == "Chain" and mixing:
		var times: Array = tracks.storm_arc.times
		var strike := times.bsearch(elapsed, false) - 1
		if strike >= 0:
			var age: float = elapsed - times[strike]
			var direction := -1 if strike % 3 == 0 else 1
			for i in 3:
				var flash: float = age - [0.0, 0.085, 0.17][i]
				if flash < 0 or flash >= 0.2:
					continue
				var point := Vector2(276 + [0, direction, -direction][i] * 178, 252)
				var tint := Color(MENU.ICE, 1.0 - flash * 5)
				mixer.draw_circle(point, 48 + 70 * flash, tint, false, 3, true)
				if i > 0:
					mixer.draw_line(Vector2(276, 252), point, tint, 3, true)
	if scene == "One shot":
		var flash := 1.0 - clampf(fposmod(elapsed - 0.2, 1.2) / 0.32, 0, 1) if mixing else 0.0
		var shot := GOLD if tracks.shot.on else MENU.NOTE
		var hit := MENU.ICE if tracks.hit.on else MENU.NOTE
		mixer.draw_line(Vector2(170, 222), Vector2(382, 222), Color(shot, 0.25 + flash * 0.75), 1 + flash * 3)
		MENU.diamond(mixer, Vector2(276, 222), 6 + flash * 6, shot)
		if flash > 0:
			mixer.draw_circle(Vector2(439, 222), 76 - flash * 20, Color(hit, flash), false, 2, true)
	for cue in tracks:
		var t: Dictionary = tracks[cue]
		var y: float = t.y + 14
		mixer.draw_line(Vector2(183, y), Vector2(311, y), MENU.RULE)
		for at in t.times:
			var x: float = 183 + at * 128 / length
			var w := 128.0 if _continuous(cue) else 3.0
			mixer.draw_rect(Rect2(x, y - 5, w, 10), Color(MINT, 0.75 if t.on else 0.13))
	if mixing:
		var x := 183 + elapsed * 128 / length
		mixer.draw_line(Vector2(x, 60), Vector2(x, 60 + tracks.size() * 30), GOLD, 1.5)


func _continuous(cue: String) -> bool:
	return cue in extra and extra[cue].stream.loop


func _play_loop() -> void:
	var stop := mixing
	_stop()
	if stop:
		return
	mixing = true
	audio.rng.seed = 42
	status.text = "Playing   /   " + scene
	transport.text = "Stop loop"
	_levels()
	_schedule(-1, 0)


func _schedule(from: float, to: float) -> void:
	for cue in tracks:
		var times: Array = tracks[cue].times
		for i in times.size():
			var at: float = times[i]
			if at > from and at <= to:
				if cue not in extra:
					# Swap at the next attack so switching sets never cuts a tail
					# or resets the weather, solo, levels or loop playhead.
					var stream := _stream(cue)
					if audio.players[cue].stream != stream:
						audio.players[cue].stream = stream
					audio.play(cue)
				elif AudioServer.get_driver_name() != "Dummy" and (not _continuous(cue) or not extra[cue].playing):
					extra[cue].play()


func _process(delta: float) -> bool:
	if listening:
		elapsed += delta
		var length: float = preview.stream.get_length()
		if elapsed >= length and not repeat.button_pressed and (preview.stream.loop or not preview.playing):
			_stop()
		elif repeat.button_pressed and elapsed >= length + 0.4 and not preview.stream.loop:
			_listen()
		waveform.queue_redraw()
	elif mixing:
		var length: float = LIB.SCENES[scene][0]
		_schedule(elapsed, elapsed + delta)
		elapsed += delta
		if elapsed >= length:
			elapsed = fmod(elapsed, length)
			_schedule(-1, elapsed)
		mixer.queue_redraw()
	return false


func _handle_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: _stop()
			KEY_A: _switch(false)
			KEY_B: _switch(true)
