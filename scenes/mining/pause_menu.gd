class_name PauseMenu
extends Control
## Esc で開く一時停止（0078）。左に持っている能力、右に「再開 / 設定 / あきらめる」。
## 「設定」は一時停止の中身を音量の設定に切り替え、閉じたら戻す（0073）。
## 能力は SSR から順に、アイコン・名前と Lv（レア度の色）・今の効果（小さく薄く）の2行で出す（0065）。

signal gave_up
## Shift を押しながら見出し「一時停止」をクリックした（数値設定を開く。0059）。
signal tuning_requested

var settings := SettingsPanel.new()
@onready var _resume_button: Button = %ResumeButton


func _ready() -> void:
	%ResumeButton.pressed.connect(close)
	%SettingsButton.pressed.connect(_open_settings)
	%GiveUpButton.pressed.connect(_on_give_up)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(settings)
	add_child(center)
	settings.closed.connect(_close_settings)
	var heading: Label = $Menu/Cards/Title
	heading.mouse_filter = Control.MOUSE_FILTER_STOP
	heading.gui_input.connect(_on_heading_input)


func show_abilities(abilities: Array[Dictionary]) -> void:
	for child in %AbilityList.get_children():
		child.free()
	if abilities.is_empty():
		var none := Label.new()
		none.text = "まだ何もない"
		%AbilityList.add_child(none)
		return
	for ability in abilities:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var icon := TextureRect.new()
		icon.texture = CardView.icon_for(ability.id)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		row.add_child(icon)
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", -2)
		row.add_child(text)
		var title := Label.new()
		title.text = "%s Lv%d" % [ability.name, ability.level]
		title.add_theme_color_override("font_color", Pray.RARITY_COLORS[ability.rarity])
		text.add_child(title)
		var effect := Label.new()
		effect.text = ability.effect
		effect.theme_type_variation = &"Note"
		text.add_child(effect)
		%AbilityList.add_child(row)


func open() -> void:
	settings.hide()
	$Menu.show()
	show()
	get_tree().paused = true
	_resume_button.grab_focus()


func close() -> void:
	Audio.play(&"menu_select")
	hide()
	get_tree().paused = false


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()


func _open_settings() -> void:
	Audio.play(&"menu_select")
	$Menu.hide()
	settings.open()


func _close_settings() -> void:
	$Menu.show()
	%SettingsButton.grab_focus()


func _on_heading_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.shift_pressed:
		tuning_requested.emit()


func _on_give_up() -> void:
	Audio.play(&"menu_select")
	hide()
	get_tree().paused = false
	gave_up.emit()
