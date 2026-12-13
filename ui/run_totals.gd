extends HBoxContainer
## Reuse the same measurements on pause, defeat and victory.
const MENU := preload("res://ui/night_menu.gd")
var duration: Label
var energy: Label
var time_caption: Label


func _ready() -> void:
	var time_column := _column("Time survived")
	duration = time_column.get_child(0)
	time_caption = time_column.get_child(1)
	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(1, 44)
	divider.size_flags_vertical = SIZE_SHRINK_CENTER
	divider.color = MENU.RULE
	add_child(divider)
	energy = _column("Energy earned").get_child(0)
	energy.add_theme_color_override("font_color", MENU.GOLD)


func _column(caption: String) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	for line in ["", caption]:
		var label := Label.new()
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 30 if line.is_empty() else 15)
		label.add_theme_color_override("font_color", MENU.SILVER if line.is_empty() else Color("#b0c5d6"))
		label.text = line
		column.add_child(label)
	return column


func update_values(clock: String, amount: float, caption: String) -> void:
	duration.text = clock
	energy.text = "+%d" % int(amount)
	time_caption.text = caption
