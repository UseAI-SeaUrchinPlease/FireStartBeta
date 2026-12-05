class_name Title
extends Control
## PLAY でランを始める。PRAY（ガチャ）はまだ押せない。

signal play_pressed


func _ready() -> void:
	%RecordLabel.text = "灰 %d　　最高フェーズ %d" % [MetaProgress.ash, MetaProgress.best_phase]
	%PlayButton.pressed.connect(_on_play)
	%PlayButton.grab_focus()


func _on_play() -> void:
	Audio.play(&"menu_select")
	play_pressed.emit()
