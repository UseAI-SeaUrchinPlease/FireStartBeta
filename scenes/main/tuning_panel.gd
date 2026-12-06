class_name TuningPanel
extends CanvasLayer
## 数値設定の画面（0059）。タイトルと一時停止の上に重ねる。直した値はすぐ Rules に入り、そのつど保存する。
## 開いている間はフォーカスを中に閉じ込め、Esc でこの画面だけを閉じる（一時停止の Esc / P も効かない）。

signal closed

const LAYER := 20
const FONT_SIZE := 12
const CHANGED_COLOR := Color("ffd060")
const NOTE_COLOR := Color(1, 1, 1, 0.55)
const CHECK_COLOR := Color("ff6060")

## 行ごとの部品 {key: {spin, reset, note}}。
var rows := {}
var _root: Control
var _status: Label
var _export: TextEdit
var _first: Control
var _focus_before: Control
var _refreshing := false


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


func open() -> void:
	# シーンを直接動かしたとき（Main を通らない）は、ここで今の値を初期値として控える。
	if Tuning.defaults.is_empty():
		Tuning.capture_defaults()
	_focus_before = get_viewport().gui_get_focus_owner()
	_status.text = ""
	_export.visible = false
	_refresh()
	visible = true
	_first.grab_focus()


func close() -> void:
	visible = false
	if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()
	closed.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()


## 外のボタンへフォーカスが出たら戻す（タイトルの PLAY を Enter で押してしまわないように）。
func _on_focus_changed(control: Control) -> void:
	if visible and not _root.is_ancestor_of(control):
		_first.grab_focus.call_deferred()


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.85)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	_root.add_child(margin)
	var column := VBoxContainer.new()
	margin.add_child(column)

	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "数値設定"
	title.add_theme_font_size_override("font_size", 16)
	header.add_child(title)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.add_theme_font_size_override("font_size", FONT_SIZE)
	header.add_child(_status)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	for row in Tuning.ROWS:
		_add_row(grid, row)

	_export = TextEdit.new()
	_export.editable = false
	_export.custom_minimum_size = Vector2(0, 56)
	_export.add_theme_font_size_override("font_size", FONT_SIZE)
	column.add_child(_export)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	column.add_child(footer)
	_add_button(footer, "全部を初期値に戻す", _on_reset_all)
	_add_button(footer, "直した値を書き出す", _on_export)
	_add_button(footer, "閉じる", close)


func _add_row(grid: GridContainer, row: Dictionary) -> void:
	var label := Label.new()
	label.text = row.label
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	grid.add_child(label)
	var spin := SpinBox.new()
	spin.step = row.step
	spin.min_value = row.min
	spin.allow_greater = row.get("max", 0.0) <= 0.0
	spin.max_value = row.get("max", 0.0) if not spin.allow_greater else 9999.0
	spin.custom_minimum_size = Vector2(96, 0)
	spin.add_theme_font_size_override("font_size", FONT_SIZE)
	spin.get_line_edit().add_theme_font_size_override("font_size", FONT_SIZE)
	spin.value_changed.connect(_on_value_changed.bind(row.key))
	grid.add_child(spin)
	var reset := Button.new()
	reset.text = "戻す"
	reset.add_theme_font_size_override("font_size", FONT_SIZE)
	reset.pressed.connect(_on_reset.bind(row.key))
	grid.add_child(reset)
	var note := Label.new()
	note.add_theme_font_size_override("font_size", FONT_SIZE)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	grid.add_child(note)
	rows[row.key] = {"row": row, "label": label, "spin": spin, "reset": reset, "note": note}
	if _first == null:
		_first = spin.get_line_edit()


func _add_button(parent: Control, text: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", FONT_SIZE)
	button.pressed.connect(callback)
	parent.add_child(button)


## 部品を Rules の今の値に合わせる。直した行は色を変え、「戻す」を押せるようにし、注意を出す。
func _refresh() -> void:
	_refreshing = true
	for key: String in rows:
		var parts: Dictionary = rows[key]
		var changed := Tuning.is_changed(key)
		parts.spin.set_value_no_signal(Tuning.get_value(key))
		parts.label.modulate = CHANGED_COLOR if changed else Color.WHITE
		parts.reset.disabled = not changed
		var check := Tuning.check_note(key)
		var note: String = check if check != "" else parts.row.get("note", "")
		if changed and check == "":
			note = "初期値 %s。%s" % [Tuning.format(Tuning.defaults[key]), note]
		parts.note.text = note
		parts.note.add_theme_color_override("font_color", CHECK_COLOR if check != "" else NOTE_COLOR)
	_refreshing = false


func _on_value_changed(value: float, key: String) -> void:
	if _refreshing:
		return
	Tuning.set_value(key, value)
	_save()


func _on_reset(key: String) -> void:
	Tuning.reset(key)
	_save()


func _on_reset_all() -> void:
	Tuning.reset_all()
	_save()


func _on_export() -> void:
	var text := Tuning.export_text()
	_export.visible = true
	if text == "":
		_export.text = ""
		_status.text = "初期値と違う値はありません"
		return
	_export.text = text
	DisplayServer.clipboard_set(text)
	_status.text = "コピーしました（下の欄からも写せます）"


func _save() -> void:
	_refresh()
	_status.text = "" if Tuning.save() else "保存できませんでした"
