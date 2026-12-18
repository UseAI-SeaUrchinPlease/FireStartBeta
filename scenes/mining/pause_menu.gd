class_name PauseMenu
extends Control
## Esc で開く一時停止（0078）。止まった盤面の上に浮かぶ 480×300 の小窓（0077）。
## 左に「一時停止」と持っている能力のアイコン、右に「再開 / 設定 / あきらめる」。
## 「設定」は窓の中身を音量の設定に切り替え、閉じたら戻す（0073）。
## 能力は SSR から順にアイコンを並べ、角に LvN。マウスを重ねると横の吹き出しに名前と効果を出す（0077）。

signal gave_up
## Shift を押しながら見出し「一時停止」をクリックした（数値設定を開く。0059）。
signal tuning_requested

## 開くときに、この大きさから元の大きさへふくらませる。
const OPEN_SCALE := 0.9
const OPEN_SECONDS := 0.1

var settings := SettingsPanel.new()
## 能力の吹き出し。テストが見る。
var tip := CardTip.new()
@onready var _window: Control = %Window


func _ready() -> void:
	%ResumeButton.pressed.connect(close)
	%SettingsButton.pressed.connect(_open_settings)
	%GiveUpButton.pressed.connect(_on_give_up)
	_window.add_child(settings)
	settings.closed.connect(_close_settings)
	var heading: Label = %Menu.get_node("Cards/Title")
	heading.mouse_filter = Control.MOUSE_FILTER_STOP
	heading.gui_input.connect(_on_heading_input)
	add_child(tip)


func show_abilities(abilities: Array[Dictionary]) -> void:
	for child in %AbilityList.get_children():
		child.free()
	if abilities.is_empty():
		var none := Label.new()
		none.text = "まだ何もない"
		%AbilityList.add_child(none)
		return
	for ability in abilities:
		var slot := TextureRect.new()
		slot.texture = CardView.icon_for(ability.id)
		slot.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		slot.mouse_entered.connect(func() -> void: tip.show_card(ability.id, ability.level, slot.get_global_rect()))
		# ボタンではないが、乗るとカードの乗った音を鳴らす（0099）。
		slot.add_to_group(Audio.CARD_GROUP)
		slot.mouse_entered.connect(Audio.hover.bind(slot))
		slot.mouse_exited.connect(tip.hide)
		slot.set_meta("id", ability.id)
		# 発動のアイコン（0066）と同じく、角に小さく LvN。
		var level := Label.new()
		level.name = "Level"
		level.text = Cards.level_text(ability.id, ability.level)
		level.position = Vector2(0, 17)
		level.add_theme_font_size_override("font_size", 10)
		level.add_theme_color_override("font_color", CardView.ART_TEXT)
		level.add_theme_color_override("font_outline_color", Color.BLACK)
		level.add_theme_constant_override("outline_size", 3)
		level.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(level)
		%AbilityList.add_child(slot)


func open() -> void:
	settings.hide()
	tip.hide()
	%Menu.show()
	show()
	get_tree().paused = true
	_window.pivot_offset = _window.size / 2.0
	_window.scale = Vector2(OPEN_SCALE, OPEN_SCALE)
	_window.create_tween().tween_property(_window, "scale", Vector2.ONE, OPEN_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close() -> void:
	hide()
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		# ボタンの音は Audio が鳴らす（0099）。キーで閉じたときはここで鳴らす。
		Audio.play(&"menu_select")
		close()


func _open_settings() -> void:
	tip.hide()
	%Menu.hide()
	settings.open()


func _close_settings() -> void:
	%Menu.show()


func _on_heading_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.shift_pressed:
		tuning_requested.emit()


func _on_give_up() -> void:
	hide()
	get_tree().paused = false
	gave_up.emit()
