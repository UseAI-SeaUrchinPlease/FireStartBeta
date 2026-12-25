class_name TextWrap
extends RefCounted
## 折り返した最後の行に1文字だけ残るとき、右の余白を増やして折り直す（0171）。

## 折り返す Label / RichTextLabel の文を入れる。欄の大きさが変わったときも折り直す。
static func set_text(label: Control, value: String) -> void:
	_restore(label)
	if label is Label:
		label.text = value
	elif label is RichTextLabel:
		label.text = value
	if label.has_meta(&"wrap_width"):
		label.remove_meta(&"wrap_width")
	# Container が幅を決めたあとに測る。待つ間に欄が消えることもある。
	var fit := _fit.bind(label.get_instance_id())
	if not label.resized.is_connected(fit):
		label.resized.connect(fit, Object.CONNECT_DEFERRED)
	fit.call_deferred()


## RichTextLabel の行の範囲は、最後に文末の位置も含む。絵は1文字分として数える。
static func has_orphan(label: Control) -> bool:
	if label is RichTextLabel:
		var lines: int = label.get_line_count()
		if lines <= 1:
			return false
		var last: Vector2i = label.get_line_range(lines - 1)
		return mini(last.y, label.get_total_character_count()) - last.x == 1
	if label is Label:
		var count: int = label.get_total_character_count()
		if label.get_line_count() <= 1 or count < 2:
			return false
		var last: Rect2 = label.get_character_bounds(count - 1)
		var before: Rect2 = label.get_character_bounds(count - 2)
		return last.has_area() and before.has_area() and last.position.y != before.position.y
	return false


static func _fit(instance_id: int) -> void:
	var label := instance_from_id(instance_id) as Control
	if not is_instance_valid(label) or not label.is_inside_tree() or label.size.x <= 0 or label.get_meta(&"wrap_width", -1.0) == label.size.x:
		return
	_restore(label)
	# Label の文字の位置は、高さが足りない間は取れない。大きさが決まったら測る。
	if label is Label and label.get_visible_line_count() < label.get_line_count():
		return
	label.set_meta(&"wrap_width", label.size.x)
	if not has_orphan(label):
		return
	var original: StyleBox = label.get_theme_stylebox("normal")
	var style: StyleBox = original.duplicate()
	var margin := original.get_margin(SIDE_RIGHT)
	var lines: int = label.get_line_count()
	var font_size := label.get_theme_font_size("font_size" if label is Label else "normal_font_size")
	# 2文字ぶんは残し、行が増えるところまでに収める。
	var limit := floori(label.size.x - original.get_minimum_size().x) - font_size * 2
	var saved: StyleBox = original if label.has_theme_stylebox_override("normal") else null
	for extra in range(1, limit + 1):
		style.content_margin_right = margin + extra
		label.add_theme_stylebox_override("normal", style)
		if label.get_line_count() > lines:
			break
		if not has_orphan(label):
			label.set_meta(&"wrap_style", [saved])
			return
	if saved:
		label.add_theme_stylebox_override("normal", saved)
	else:
		label.remove_theme_stylebox_override("normal")


static func _restore(label: Control) -> void:
	# 元から指定されていた余白を戻す。
	if label.has_meta(&"wrap_style"):
		var original: StyleBox = label.get_meta(&"wrap_style")[0]
		if original:
			label.add_theme_stylebox_override("normal", original)
		else:
			label.remove_theme_stylebox_override("normal")
		label.remove_meta(&"wrap_style")
