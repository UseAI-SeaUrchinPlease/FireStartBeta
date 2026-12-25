class_name SettingsPanel
extends VBoxContainer
## 設定（0073）: 全体・BGM・効果音の音量のスライダー。動かすとすぐ鳴り方が変わり、動かし終えるたびに保存する。
## 捨てる前の確認もここで切り替えて保存する（#300）。
## タイトルは小窓の中に、一時停止は中身を切り替えて置く。「戻る」・Esc で閉じる。動かすのはマウスのドラッグとホイール（1% 刻み）だけ（0083）。

signal closed

const ROWS: Array[Array] = [["master", "全体"], ["bgm", "BGM"], ["se", "効果音"]]
const SLIDER_WIDTH := 200.0
## 動かし終えたときに試しに鳴らす音量。BGM はゲームの曲で確かめる。
const PREVIEW_KEYS: Array[String] = ["master", "se"]

var sliders: Dictionary[String, HSlider] = {}
var back_button := Button.new()
var discard_confirmation := CheckBox.new()
var _percents: Dictionary[String, Label] = {}
var _dragging := false


func _init() -> void:
	add_theme_constant_override("separation", 12)
	var heading := Label.new()
	heading.text = "設定"
	heading.theme_type_variation = &"Heading"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(heading)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	add_child(grid)
	for row in ROWS:
		var key: String = row[0]
		var label := Label.new()
		label.text = row[1]
		grid.add_child(label)
		var slider := HSlider.new()
		slider.max_value = 100
		slider.step = 1
		slider.custom_minimum_size = Vector2(SLIDER_WIDTH, 0)
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.value_changed.connect(_on_value_changed.bind(key))
		slider.drag_started.connect(func() -> void: _dragging = true)
		slider.drag_ended.connect(_on_drag_ended.bind(key))
		grid.add_child(slider)
		sliders[key] = slider
		var percent := Label.new()
		percent.theme_type_variation = &"Number"
		percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		percent.custom_minimum_size = Vector2(48, 0)
		grid.add_child(percent)
		_percents[key] = percent
	discard_confirmation.text = "カードを捨てる前に確認する"
	discard_confirmation.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	discard_confirmation.toggled.connect(_on_discard_confirmation)
	add_child(discard_confirmation)
	back_button.text = "戻る"
	back_button.custom_minimum_size = Vector2(120, 0)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back_button.pressed.connect(close)
	add_child(back_button)
	hide()


## 今の設定を出して開く。
func open() -> void:
	for key in sliders:
		sliders[key].set_value_no_signal(Audio.volumes[key])
		_show_percent(key)
	discard_confirmation.set_pressed_no_signal(Audio.confirm_discard)
	show()


func _on_discard_confirmation(enabled: bool) -> void:
	Audio.confirm_discard = enabled
	Audio.save_settings()


func close() -> void:
	hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		# ボタンの音は Audio が鳴らす（0099）。キーで閉じたときはここで鳴らす。
		Audio.play(&"menu_select")
		close()


func _on_value_changed(value: float, key: String) -> void:
	Audio.set_volume(key, roundi(value))
	_show_percent(key)
	# ホイール・溝のクリックは1回で動き終わる。ドラッグは離したときに確かめる。
	if not _dragging:
		_commit(key)


func _on_drag_ended(value_changed: bool, key: String) -> void:
	_dragging = false
	if value_changed:
		_commit(key)


## 動かし終えた: 保存し、全体と効果音は試しに鳴らす。
func _commit(key: String) -> void:
	Audio.save_settings()
	if key in PREVIEW_KEYS:
		Audio.play(&"menu_select")


func _show_percent(key: String) -> void:
	_percents[key].text = "%d%%" % Audio.volumes[key]

