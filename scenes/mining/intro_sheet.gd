class_name IntroSheet
extends Control
## 初めてのランの始めに出す「遊び方」の1枚（0081）。出している間、ランは止まる（Mining が見る）。
## 「はじめる」のクリックか Esc で閉じてランが動き出す（ボタンはキーボードで選ばない。0083）。

signal closed

const LINES: Array[String] = [
	"火種を掘って焚き火に届けると火がつき、ランが始まる",
	"① ブロックにマウスを重ねると掘れる",
	"② 掘った素材は焚き火に飛んで温度が上がる（金やダイヤほど高い）",
	"③ 時間内に目標温度まで上げると次のフェーズ",
	"④ [WASD]・[↑←↓→]で動く。スクロールとブロックに挟まれたら終わり",
	"⑤ PRAY（[Space]）で灰を払ってカードを引くと、そのランの間デッキで効く",
	"⑥ [Esc]で一時停止",
]

var start_button := Button.new()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"Dialog"
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	var heading := Label.new()
	heading.text = "遊び方"
	heading.theme_type_variation = &"Heading"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	for line in LINES:
		var row := KeyChip._row(line)
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		column.add_child(row)
	start_button.text = "はじめる"
	start_button.custom_minimum_size = Vector2(120, 0)
	start_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start_button.pressed.connect(close)
	column.add_child(start_button)


func close() -> void:
	closed.emit()
	queue_free()


## Esc（一時停止のキー）でも閉じて始める。一時停止は開かない。
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		# ボタンの音は Audio が鳴らす（0099）。キーで閉じたときはここで鳴らす。
		Audio.play(&"menu_select")
		close()
