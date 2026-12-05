class_name Title
extends Control
## PLAY でランを始め、PRAY でガチャへ、図鑑でカード図鑑へ行く。

signal play_pressed
signal pray_pressed
signal zukan_pressed


func _ready() -> void:
	%RecordLabel.text = "灰 %d　　最高フェーズ %d" % [MetaProgress.ash, MetaProgress.best_phase]
	%PlayButton.pressed.connect(_on_play)
	%PrayButton.pressed.connect(_on_pray)
	%ZukanButton.pressed.connect(_on_zukan)
	%PlayButton.grab_focus()


func _on_play() -> void:
	Audio.play(&"menu_select")
	play_pressed.emit()


func _on_pray() -> void:
	Audio.play(&"menu_select")
	pray_pressed.emit()


func _on_zukan() -> void:
	Audio.play(&"menu_select")
	zukan_pressed.emit()
