class_name GameOver
extends Control
## ランの結果を出し、ボタンでタイトルへ戻る。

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
	%StatsLabel.text = "到達フェーズ　%d\n集めた温度　%d℃\n時間　%d:%02d\n得た灰　+%d\n灰の残高　%d" % [
		result.phase, floori(result.total_heat), seconds / 60, seconds % 60, ash_gain, ash_total,
	]


func _on_back() -> void:
	Audio.play(&"menu_select")
	back_pressed.emit()
