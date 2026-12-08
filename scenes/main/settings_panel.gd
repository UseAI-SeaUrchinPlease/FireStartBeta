class_name SettingsPanel
extends VBoxContainer
## 設定（0073）: 全体・BGM・効果音の音量のスライダー。動かすとすぐ鳴り方が変わり、動かし終えるたびに保存する。
## タイトルは小窓の中に、一時停止は中身を切り替えて置く。「戻る」・Esc・P で閉じる。

signal closed

const ROWS: Array[Array] = [["master", "全体"], ["bgm", "BGM"], ["se", "効果音"]]
## キーボードの左右で動く量（%）。マウスでは 1% 刻み。
const KEY_STEP := 5.0
const SLIDER_WIDTH := 200.0
## 動かし終えたときに試しに鳴らす音量。BGM はゲームの曲で確かめる。
const PREVIEW_KEYS: Array[String] = ["master", "se"]

var sliders: Dictionary[String, HSlider] = {}
var back_button := Button.new()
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
		slider.gui_input.connect(_on_slider_input.bind(slider))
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
	back_button.text = "戻る"
	back_button.custom_minimum_size = Vector2(120, 0)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back_button.pressed.connect(close)
	add_child(back_button)
	hide()


func _ready() -> void:
	_link_focus()


## 今の音量を出して開き、全体のスライダーを選ぶ。
func open() -> void:
	for key in sliders:
		sliders[key].set_value_no_signal(Audio.volumes[key])
		_show_percent(key)
	show()
	sliders["master"].grab_focus()


func close() -> void:
	Audio.play(&"menu_select")
	hide()
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		close()


func _on_value_changed(value: float, key: String) -> void:
	Audio.set_volume(key, roundi(value))
	_show_percent(key)
	# キーボード・ホイール・溝のクリックは1回で動き終わる。ドラッグは離したときに確かめる。
	if not _dragging:
		_commit(key)


## Slider は左右のキーで step（1%）しか動かないので、KEY_STEP ずつ動かして元の処理を止める。
func _on_slider_input(event: InputEvent, slider: HSlider) -> void:
	for side: Array in [["ui_left", -1.0], ["ui_right", 1.0]]:
		if event.is_action_pressed(side[0], true):
			slider.value += KEY_STEP * side[1]
			accept_event()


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


## 上下でスライダーと「戻る」を回り、外へは出ない（左右はスライダーの値を変える）。
func _link_focus() -> void:
	var order: Array[Control] = []
	for row in ROWS:
		order.append(sliders[row[0]])
	order.append(back_button)
	for i in order.size():
		var here := order[i]
		var below := order[(i + 1) % order.size()]
		var above := order[i - 1]
		here.focus_neighbor_bottom = here.get_path_to(below)
		here.focus_neighbor_top = here.get_path_to(above)
		here.focus_next = here.get_path_to(below)
		here.focus_previous = here.get_path_to(above)
	back_button.focus_neighbor_left = back_button.get_path_to(back_button)
	back_button.focus_neighbor_right = back_button.get_path_to(back_button)
