extends VBoxContainer

const MENU := preload("res://ui/night_menu.gd")
const STYLE := preload("res://ui/ui_style.gd")
const PORTRAIT := preload("res://ui/codex_portrait.gd")
const TYPES := preload("res://screens/defense_stats.gd").TYPES
const REPORT := preload("res://screens/run_stats.gd")
const FORESTS := preload("res://game/forest_progress.gd")
enum Tab { OVERVIEW, TOWERS, ENEMIES }

var filters := HBoxContainer.new()
var forest_buttons := {}
var forest := ""
var combined: Dictionary
var lifetime_energy := 0.0
var history_note: Label
var highlights := GridContainer.new()
var tabs := HBoxContainer.new()
var selected: Button
var body := VBoxContainer.new()
var stats: Dictionary
var energy := 0.0
var compact := false
var active_style := MENU.box(Color("#342b23"), MENU.GOLD)
var idle_style := MENU.box(Color("#11263b"), Color("#254158"))


func _ready() -> void:
	name = "StatisticsPage"
	add_theme_constant_override("separation", 9)
	add_child(filters)
	_add_filter("", "All forests")
	for id in FORESTS.REGIONS:
		if FORESTS.REGIONS[id].playable:
			_add_filter(id, FORESTS.REGIONS[id].title)
	add_child(highlights)
	add_child(tabs)
	add_child(body)
	history_note = _label(self, "Earlier progress without a forest breakdown appears only in All forests.", MENU.NOTE, 14, HORIZONTAL_ALIGNMENT_CENTER)
	tabs.add_theme_constant_override("separation", 8)
	for title in ["Overview", "Towers", "Enemies"]:
		var button := Button.new()
		button.text = title
		button.custom_minimum_size.y = 42
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		MENU.option(button, 3)
		button.pressed.connect(select.bind(tabs.get_child_count()))
		tabs.add_child(button)
	selected = tabs.get_child(0)


func _add_filter(id: String, title: String) -> void:
	var button := Button.new()
	button.accessibility_name = title
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	MENU.link(button)
	button.pressed.connect(filter_by.bind(id))
	button.draw.connect(func():
		if forest == id:
			var center := Vector2(button.size.x / 2, button.size.y - 4)
			MENU.rule(button, center, button.size.x * 0.4, MENU.FOREST_COLORS.get(id, MENU.ICE))
	)
	filters.add_child(button)
	forest_buttons[id] = button


func refresh(game: Node2D, touch: bool) -> void:
	# Preparation refreshes every frame. Only rebuild after a run or layout change.
	var narrow := touch and get_viewport_rect().size.x < 620
	if is_same(combined, game.statistics.data) and compact == narrow and lifetime_energy == game.forests.lifetime:
		return
	combined = game.statistics.data
	lifetime_energy = game.forests.lifetime
	compact = narrow
	for button: Button in forest_buttons.values():
		button.text = button.accessibility_name.replace(" ", "\n") if compact else button.accessibility_name
		button.custom_minimum_size.y = 58 if compact else 44
	var runs := 0
	var earned := 0.0
	for region in combined.by_forest.values():
		runs += region.runs
		earned += region.energy
	history_note.visible = runs < combined.runs or earned + 0.01 < lifetime_energy
	# Keep the tabs and Back button still when swapping between full rankings.
	var longest := maxi(combined.towers.size(), combined.sources.size())
	body.custom_minimum_size.y = 0 if compact else maxi(298, 26 + longest * 28)
	highlights.columns = 2 if compact else 4
	filter_by(forest)


func filter_by(id: String) -> void:
	forest = id
	stats = combined if id.is_empty() else combined.by_forest[id]
	energy = lifetime_energy if id.is_empty() else stats.energy
	for key in forest_buttons:
		var button: Button = forest_buttons[key]
		var tint: Color = MENU.FOREST_COLORS.get(key, MENU.ICE)
		button.add_theme_color_override("font_color", tint if key == forest else MENU.NOTE)
		button.queue_redraw()
	for child in highlights.get_children():
		child.free()
	_highlight("Playtime", _time(stats.playtime), MENU.GOLD)
	_highlight("Tower damage", _number(stats.damage), MENU.ICE)
	_highlight("HP lost", _number(stats.lost), MENU.WARNING)
	_highlight("Deaths", _number(stats.deaths), MENU.PALE)
	select(selected.get_index())


func select(index: int) -> void:
	selected = tabs.get_child(index)
	for button: Button in tabs.get_children():
		var active := button == selected
		button.add_theme_stylebox_override("normal", active_style if active else idle_style)
		button.add_theme_color_override("font_color", MENU.GOLD if active else MENU.SILVER)
	for child in body.get_children():
		child.free()
	body.add_theme_constant_override("separation", 4)
	if index == Tab.OVERVIEW:
		_overview()
	else:
		_ranking(index == Tab.TOWERS)


static func _time(seconds: float) -> String:
	var whole := int(seconds)
	return "%d:%02d:%02d" % [whole / 3600, whole / 60 % 60, whole % 60]


static func _number(value: float) -> String:
	var parts := REPORT._hp(value).split(".")
	var whole := parts[0]
	for i in range(whole.length() - 3, 0, -3):
		whole = whole.insert(i, ",")
	parts[0] = whole
	return ".".join(parts)


static func _percent(value: float, total: float) -> String:
	if total <= 0:
		return "—"
	var ratio := value / total
	return "<1%" if ratio > 0 and ratio < 0.005 else "%d%%" % mini(100, roundi(100 * ratio))


func _label(parent: Control, value: String, tint: Color, px := 16, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := STYLE.label(value, px, tint)
	label.horizontal_alignment = align
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	label.size_flags_vertical = SIZE_SHRINK_CENTER
	parent.add_child(label)
	return label


func _highlight(title: String, value: String, tint: Color) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.mouse_filter = MOUSE_FILTER_PASS
	var style := MENU.box(Color("#102338"))
	style.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", style)
	highlights.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	panel.add_child(column)
	_label(column, title, MENU.NOTE, 14, HORIZONTAL_ALIGNMENT_CENTER)
	var number := _label(column, value, tint)
	MENU.heading(number, 24 if compact or value.length() > 10 else 28, tint)


func _overview() -> void:
	var columns := BoxContainer.new()
	columns.vertical = compact
	columns.add_theme_constant_override("separation", 16 if compact else 46)
	body.add_child(columns)
	_section(columns, "Across all forests" if forest.is_empty() else FORESTS.REGIONS[forest].title, {
		"Runs started": _number(stats.runs),
		"Dawns reached": _number(stats.clears),
		"Energy earned": _number(floorf(energy)),
		"Enemies defeated": _number(stats.kills),
		"Bosses defeated": _number(stats.bosses),
		"Powerups collected": _number(stats.pickups),
		"HP healed": _number(stats.healed),
		"Guardian blocked": _number(stats.blocked) + " HP",
	})
	_section(columns, "Single-run records", {
		"Longest run": _time(stats.longest),
		"Fastest dawn": _time(stats.fastest_clear) if stats.fastest_clear > 0 else "—",
		"Most energy": _number(floorf(stats.most_energy)),
		"Most enemies defeated": _number(stats.most_kills),
		"Most tower damage": _number(stats.most_damage),
		"Most powerups": _number(stats.most_pickups),
		"Most HP healed": _number(stats.most_healed),
		"Most HP blocked": _number(stats.most_blocked),
	})


func _section(parent: Control, title: String, rows: Dictionary) -> void:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 7)
	parent.add_child(column)
	var heading := _label(column, title, MENU.GOLD)
	MENU.heading(heading, 23, MENU.GOLD)
	for key in rows:
		var line := HBoxContainer.new()
		column.add_child(line)
		_label(line, key, MENU.SILVER)
		var number := _label(line, rows[key], MENU.PALE, 16, HORIZONTAL_ALIGNMENT_RIGHT)
		number.autowrap_mode = TextServer.AUTOWRAP_OFF
		number.size_flags_horizontal = SIZE_SHRINK_END


func _ranking(towers: bool) -> void:
	var rows: Dictionary = stats.towers if towers else stats.sources
	var metric := "damage" if towers else "lost"
	var total: float = stats[metric]
	var keys := rows.keys()
	keys.sort_custom(func(a, b): return rows[a][metric] > rows[b][metric])
	if keys.is_empty():
		var message := "Start a run to see your towers here." if towers else "Enemies appear here when you defeat them or take damage."
		var hint := _label(body, message, MENU.NOTE, 17, HORIZONTAL_ALIGNMENT_CENTER)
		hint.size_flags_vertical = SIZE_EXPAND_FILL
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return
	var titles := ["Tower", "Hits / effects", "Boosted", "Damage", "Share"] if towers else ["Enemy or hazard", "Defeated", "Deaths", "HP lost", "Share"]
	var height := 38 if compact else mini(38, floori((body.custom_minimum_size.y - 26) / keys.size()) - 4)
	if not compact:
		_line(titles, MENU.NOTE, "", 0.0, 0)
	for key in keys:
		var info: Array = TYPES.get(key, [key.capitalize(), MENU.NOTE]) if towers else REPORT._info(key)
		var row: Dictionary = rows[key]
		var values := [info[0]]
		if towers:
			var unit: String = {"pulse": "slow", "eclipse": "pull"}.get(key, "hit")
			values.append(_number(row.hits) + " " + unit + ("" if row.hits == 1 else "s"))
			values.append(_percent(row.boost_seconds, row.seconds))
		else:
			values.append("—" if key in ["shadow_strike", "fissure", "other"] else _number(row.kills))
			values.append(_number(row.deaths))
		values.append(_number(row[metric]))
		values.append(_percent(row[metric], total))
		if compact:
			var details := "%s  ·  %s boosted" % [values[1], values[2]]
			if not towers:
				details = "%s defeated  ·  %s %s" % [values[1], values[2], "death" if row.deaths == 1 else "deaths"]
			values = [values[0], "%s %s  ·  %s" % [values[3], "dmg" if towers else "HP lost", values[4]], details]
		_line(values, info[1], key, row[metric] / total if total > 0 else 0.0, height)


func _line(values: Array, tint: Color, key: String, share: float, height: int) -> void:
	var header := key.is_empty()
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	body.add_child(line)
	var icon := PORTRAIT.new(key if key != "sentinel" else "damage", tint)
	icon.revealed = true
	icon.custom_minimum_size = Vector2(38, height)
	icon.size_flags_vertical = SIZE_SHRINK_CENTER
	icon.modulate.a = 0 if header else 1
	line.add_child(icon)
	var cells := BoxContainer.new()
	cells.vertical = compact
	cells.size_flags_horizontal = SIZE_EXPAND_FILL
	cells.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(cells)
	for i in values.size():
		var color := MENU.NOTE if header else (tint if i == 0 else MENU.SILVER)
		var label := _label(cells, values[i], color, 14 if header else 16,
			HORIZONTAL_ALIGNMENT_LEFT if i == 0 or compact else HORIZONTAL_ALIGNMENT_RIGHT)
		label.size_flags_stretch_ratio = [1.55, 1.25, 0.85, 1.1, 0.55][i]
	if not header:
		line.draw.connect(func():
			var bar := Rect2(40, line.size.y - 2, line.size.x - 40, 3)
			line.draw_rect(bar, Color("#1b3043"))
			if share > 0:
				bar.size.x = maxf(2, bar.size.x * share)
				line.draw_rect(bar, tint)
		)
