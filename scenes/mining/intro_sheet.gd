class_name IntroSheet
extends Control
## 初めてのランとタイトルで出す「遊び方」の1枚（0081、0199）。ラン中は出している間止まる（Mining が見る）。
## ボタンのクリックか Esc で閉じる（ボタンはキーボードで選ばない。0083）。

signal closed

const LINES: Array[String] = [
	"① 光る火種にマウスを重ね続けて、焚き火に火をつける",
	"② ブロックを同じように掘る。素材が焚き火に届くと温度が上がる",
	"③ 時間内に目標温度に届くと次のフェーズ。時間切れで負け",
	"④ WASD・矢印で移動。スクロールに追われ、左端の外に出ると負け",
	"⑤ 灰はランの始めとフェーズクリアで手に入る",
	"⑥ 着火後、PRAY（Space）で灰を使ってカードを引く",
	"⑦ そのランの間、デッキのカードだけが効く（採掘速度など）",
	"　 PRAY の窓でドラッグして入れ替え、OK で再開。HOLD は効かない",
	"Esc で一時停止",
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
	column.add_theme_constant_override("separation", 3)
	panel.add_child(column)
	var heading := Label.new()
	heading.text = "遊び方"
	heading.theme_type_variation = &"Heading"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	for line in LINES:
		var label := Label.new()
		label.text = line
		column.add_child(label)
	start_button.text = "はじめる"
	start_button.custom_minimum_size = Vector2(120, 0)
	start_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	start_button.pressed.connect(close)
	column.add_child(start_button)


func close() -> void:
	closed.emit()
	queue_free()


## Esc（一時停止のキー）でも閉じる。一時停止は開かない。
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		# ボタンの音は Audio が鳴らす（0099）。キーで閉じたときはここで鳴らす。
		Audio.play(&"menu_select")
		close()
