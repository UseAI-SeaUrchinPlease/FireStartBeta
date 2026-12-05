class_name PauseMenu
extends Control
## Esc か P で開く一時停止。左に持っているカード、右に「再開 / あきらめる」。

signal gave_up

@onready var _resume_button: Button = %ResumeButton


func _ready() -> void:
	%ResumeButton.pressed.connect(close)
	%GiveUpButton.pressed.connect(_on_give_up)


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


func _on_give_up() -> void:
	Audio.play(&"menu_select")
	hide()
	get_tree().paused = false
	gave_up.emit()
