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
## 吹き出しの効果の文の幅（px）と、アイコンとの間（px）。
const TIP_WIDTH := 200.0
const TIP_GAP := 4.0

var settings := SettingsPanel.new()
## 能力の吹き出し。テストが見る。
var tip := PanelContainer.new()
var _tip_name := Label.new()
var _tip_effect := Label.new()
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
	_build_tip()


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
		slot.mouse_entered.connect(_show_tip.bind(slot, ability))
		# ボタンではないが、乗るとカードの乗った音を鳴らす（0099）。
		slot.add_to_group(Audio.CARD_GROUP)
		slot.mouse_entered.connect(Audio.hover.bind(slot))
		slot.mouse_exited.connect(tip.hide)
		slot.set_meta("id", ability.id)
		# 発動のアイコン（0066）と同じく、角に小さく LvN。
		var level := Label.new()
		level.name = "Level"
		level.text = "Lv%d" % ability.level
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


## 吹き出し: 名前 LvN（レア度の色）と効果（補足の文字）。窓の板と同じ形で、マウスの邪魔をしない。
func _build_tip() -> void:
	tip.theme_type_variation = &"Dialog"
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.z_index = 1
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.add_child(column)
	_tip_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_tip_name)
	_tip_effect.theme_type_variation = &"Note"
	_tip_effect.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_tip_effect.custom_minimum_size = Vector2(TIP_WIDTH, 0)
	_tip_effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_tip_effect)
	tip.hide()
	add_child(tip)


## アイコンの右に出す。画面の右からはみ出すなら左に出す。
func _show_tip(slot: Control, ability: Dictionary) -> void:
	_tip_name.text = "%s Lv%d" % [ability.name, ability.level]
	_tip_name.add_theme_color_override("font_color", Pray.RARITY_COLORS[ability.rarity])
	_tip_effect.text = ability.effect
	tip.reset_size()
	tip.show()
	var rect := slot.get_global_rect()
	var at := Vector2(rect.end.x + TIP_GAP, rect.position.y)
	if at.x + tip.size.x > get_viewport_rect().size.x:
		at.x = rect.position.x - TIP_GAP - tip.size.x
	at.y = minf(at.y, get_viewport_rect().size.y - tip.size.y)
	tip.global_position = at


func _on_heading_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.shift_pressed:
		tuning_requested.emit()


func _on_give_up() -> void:
	hide()
	get_tree().paused = false
	gave_up.emit()
