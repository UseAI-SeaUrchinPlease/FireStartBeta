class_name PauseMenu
extends Control
## Esc で開く一時停止（0078）。止まった盤面の上に浮かぶ 480×300 の小窓（0077）。
## 左に「一時停止」と持っている能力のアイコン、右に「再開 / 設定 / あきらめる」。
## 「設定」は窓の中身を音量の設定に切り替え、閉じたら戻す（0073）。
## 能力は SSR から順にアイコンを並べ、角に LvN。マウスを重ねると横の吹き出しに名前と効果を出す（0077）。
## ホールドしているカード（#195）は、持っている能力とは分けて「ホールド」の横に出す。

signal gave_up
## Shift を押しながら見出し「一時停止」をクリックした（数値設定を開く。0059）。
signal tuning_requested

## 開くときに、この大きさから元の大きさへふくらませる。
const OPEN_SCALE := 0.9
const OPEN_SECONDS := 0.1

var settings := SettingsPanel.new()
## 能力の吹き出し。テストが見る。
var tip := CardTip.new()
## 「ホールド」の見出しとアイコンの行。ホールドが空なら隠す。テストが見る。
var held_row := HBoxContainer.new()
@onready var _window: Control = %Window


func _ready() -> void:
	%ResumeButton.pressed.connect(close)
	%SettingsButton.pressed.connect(_open_settings)
	%GiveUpButton.pressed.connect(_on_give_up)
	var buttons := %Menu.get_node("Buttons")
	var assist := CheckBox.new()
	assist.text = "マウスの手助け"
	assist.add_theme_font_size_override("font_size", 12)
	assist.focus_mode = Control.FOCUS_NONE
	assist.button_pressed = Audio.mouse_assist
	assist.toggled.connect(func(enabled: bool) -> void:
		Audio.mouse_assist = enabled
		Audio.save_settings()
	)
	buttons.add_child(assist)
	var hint := Label.new()
	hint.text = "止めている間は狙ったブロックを追う"
	hint.add_theme_font_size_override("font_size", 10)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	buttons.add_child(hint)
	_window.add_child(settings)
	settings.closed.connect(_close_settings)
	var heading: Label = %Menu.get_node("Cards/Title")
	heading.mouse_filter = Control.MOUSE_FILTER_STOP
	heading.gui_input.connect(_on_heading_input)
	add_child(tip)
	var held_label := Label.new()
	held_label.text = "ホールド"
	held_row.add_theme_constant_override("separation", 8)
	held_row.add_child(held_label)
	held_row.hide()
	%Menu.get_node("Cards").add_child(held_row)


func show_abilities(abilities: Array[Dictionary]) -> void:
	for child in %AbilityList.get_children():
		child.free()
	if abilities.is_empty():
		var none := Label.new()
		none.text = "まだ何もない"
		%AbilityList.add_child(none)
		return
	for ability in abilities:
		%AbilityList.add_child(_icon(ability.id, ability.level))


## ホールドしているカード {id: Lv} を出す。空なら行ごと隠す。
func show_held(held: Dictionary) -> void:
	held_row.visible = not held.is_empty()
	for child in held_row.get_children().slice(1):
		child.free()
	for id: String in held:
		held_row.add_child(_icon(id, held[id]))


## 能力のアイコン。重ねると吹き出しに名前と効果を出す。
func _icon(id: String, lv: int) -> TextureRect:
	var slot := TextureRect.new()
	slot.texture = CardView.icon_for(id)
	slot.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	slot.mouse_entered.connect(func() -> void: tip.show_card(id, lv, slot.get_global_rect()))
	# ボタンではないが、乗るとカードの乗った音を鳴らす（0099）。
	slot.add_to_group(Audio.CARD_GROUP)
	slot.mouse_entered.connect(Audio.hover.bind(slot))
	slot.mouse_exited.connect(tip.hide)
	slot.set_meta("id", id)
	# 発動のアイコン（0066）と同じく、角に小さく LvN。
	var level := Label.new()
	level.name = "Level"
	level.text = Cards.level_text(id, lv)
	level.position = Vector2(0, 17)
	level.add_theme_font_size_override("font_size", 10)
	level.add_theme_color_override("font_color", CardView.ART_TEXT)
	level.add_theme_color_override("font_outline_color", Color.BLACK)
	level.add_theme_constant_override("outline_size", 3)
	level.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(level)
	return slot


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
