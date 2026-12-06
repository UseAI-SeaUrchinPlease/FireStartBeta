class_name GameOver
extends Control
## ランの結果を出し、ボタンでタイトルへ戻る。見出しと原因は真ん中、結果は項目名を左・値を右に揃えた表（0067）。

signal back_pressed

const CAUSE_TEXT: Dictionary[Mining.Cause, String] = {
	Mining.Cause.COLD: "温度が目標に届かなかった",
	Mining.Cause.CAUGHT: "スクロールに追いつかれた",
	Mining.Cause.GAVE_UP: "あきらめた",
}


func _ready() -> void:
	# ゲームオーバーの画面は効果音だけ（0060）。
	Audio.stop_music()
	%BackButton.pressed.connect(_on_back)
	%BackButton.grab_focus()


func show_result(result: Dictionary, ash_gain: int, ash_total: int) -> void:
	var seconds := floori(result.seconds)
	%CauseLabel.text = CAUSE_TEXT[result.cause]
	var rows := [
		["到達フェーズ", str(result.phase)],
		["集めた温度", "%d℃" % floori(result.total_heat)],
		["時間", "%d:%02d" % [seconds / 60, seconds % 60]],
		["得た灰", "+%d" % ash_gain],
		["灰の残高", str(ash_total)],
	]
	for child in %Stats.get_children():
		child.free()
	for row in rows:
		for i in 2:
			var label := Label.new()
			label.text = row[i]
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			%Stats.add_child(label)


func _on_back() -> void:
	Audio.play(&"menu_select")
	back_pressed.emit()
