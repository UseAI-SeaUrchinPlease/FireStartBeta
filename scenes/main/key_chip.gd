class_name KeyChip
extends PanelContainer
## 操作キーの札（0172）。文では角かっこで囲んだ所だけ札にする。


func _init(key: String) -> void:
	theme_type_variation = &"KeyChip"
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.text = key
	label.theme_type_variation = &"Note"
	label.add_theme_color_override("font_color", Color("e8e0d0"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)


static func _row(line: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part in line.split("["):
		var text := part
		if part.contains("]"):
			row.add_child(KeyChip.new(part.get_slice("]", 0)))
			text = part.get_slice("]", 1)
		if not text.is_empty():
			var label := Label.new()
			label.text = text
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(label)
	return row


## 子の並びもボタンの面と一緒に沈める。
static func _sink(button: Button, content: Control) -> void:
	button.draw.connect(func() -> void:
		var down := button.get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]
		content.position.y = 2 if down else 0
	)
