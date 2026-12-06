class_name GameOver
extends Control
## ランの結果を出し、ボタンでタイトルへ戻る。

signal back_pressed

const CAUSE_TEXT: Dictionary[Mining.Cause, String] = {
	Mining.Cause.COLD: "温度が目標に届かなかった",
	Mining.Cause.CAUGHT: "スクロールに追いつかれた",
	Mining.Cause.GAVE_UP: "あきらめた",
}

## 灰の残高の部品。テストが見る。
var balance: AshCount


func _ready() -> void:
	# ゲームオーバーの画面は効果音だけ（0060）。
	Audio.stop_music()
	%BackButton.pressed.connect(_on_back)
	%BackButton.grab_focus()


func show_result(result: Dictionary, ash_gain: int, ash_total: int) -> void:
	var seconds := floori(result.seconds)
	%CauseLabel.text = CAUSE_TEXT[result.cause]
	%StatsLabel.text = "到達フェーズ　%d\n集めた温度　%d℃\n時間　%d:%02d" % [
		result.phase, floori(result.total_heat), seconds / 60, seconds % 60,
	]
	# 灰は灰の部品で出し、残高は得る前の数から数え上げる（0071）。
	for child in %AshRows.get_children():
		child.free()
	balance = AshCount.new().setup(ash_total - ash_gain, true)
	for row in [["得た灰", AshCount.new().setup(ash_gain, false, "+")], ["灰の残高", balance]]:
		var label := Label.new()
		label.text = row[0]
		%AshRows.add_child(label)
		%AshRows.add_child(row[1])
	balance.count_to(ash_total)


func _on_back() -> void:
	Audio.play(&"menu_select")
	back_pressed.emit()
