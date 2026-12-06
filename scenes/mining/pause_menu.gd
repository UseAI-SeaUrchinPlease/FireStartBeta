class_name PauseMenu
extends Control
## Esc か P で開く一時停止。左に持っているカード、右に「再開 / あきらめる」。

signal gave_up
## Shift を押しながら見出し「一時停止」をクリックした（数値設定を開く。0059）。
signal tuning_requested

@onready var _resume_button: Button = %ResumeButton


func _ready() -> void:
	%ResumeButton.pressed.connect(close)
	%GiveUpButton.pressed.connect(_on_give_up)
	var heading: Label = $Menu/Cards/Title
	heading.mouse_filter = Control.MOUSE_FILTER_STOP
	heading.gui_input.connect(_on_heading_input)


func show_cards(lines: PackedStringArray) -> void:
	%CardList.text = "\n".join(lines) if not lines.is_empty() else "カードはまだない"


func open() -> void:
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


func _on_heading_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.shift_pressed:
		tuning_requested.emit()


func _on_give_up() -> void:
	Audio.play(&"menu_select")
	hide()
	get_tree().paused = false
	gave_up.emit()
