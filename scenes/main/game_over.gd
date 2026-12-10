class_name GameOver
extends Control
## ランの結果を出し、ボタンでタイトルへ戻る。見出しと原因は真ん中、結果は項目名を左・値を右に揃えた表（0067）。

signal back_pressed

const CAUSE_TEXT: Dictionary[Mining.Cause, String] = {
	Mining.Cause.COLD: "温度が目標に届かなかった",
	Mining.Cause.CAUGHT: "スクロールに追いつかれた",
	Mining.Cause.GAVE_UP: "あきらめた",
}
## 原因の下に出すヒント（0081）。あきらめたときは出さない。
const HINT_TEXT: Dictionary[Mining.Cause, String] = {
	Mining.Cause.COLD: "金やダイヤなど高い素材ほど温度が上がる",
	Mining.Cause.CAUGHT: "前のブロックを掘って道を開けよう",
}
## ガチャを一度も引いていない（カードが0枚）ときに出す一文（0081）。
const PRAY_HINT := "灰で PRAY を引くと、ランで効くカードが手に入る"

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
	var hints := PackedStringArray()
	if HINT_TEXT.has(result.cause):
		hints.append(HINT_TEXT[result.cause])
	if MetaProgress.cards.is_empty():
		hints.append(PRAY_HINT)
	%HintLabel.text = "\n".join(hints)
	%HintLabel.visible = not hints.is_empty()
	var rows := [
		["到達フェーズ", str(result.phase)],
		["集めた温度", "%d℃" % floori(result.total_heat)],
		["時間", "%d:%02d" % [seconds / 60, seconds % 60]],
	]
	for child in %Stats.get_children():
		child.free()
	for row in rows:
		for i in 2:
			var label := Label.new()
			label.text = row[i]
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
			if i == 1:
				label.theme_type_variation = &"Number"
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			%Stats.add_child(label)
	# 灰は同じ表に灰の部品で出し、残高は得る前の数から数え上げる（0071）。
	balance = AshCount.new().setup(ash_total - ash_gain, true)
	for row in [["得た灰", AshCount.new().setup(ash_gain, false, "+")], ["灰の残高", balance]]:
		var label := Label.new()
		label.text = row[0]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		%Stats.add_child(label)
		var ash: AshCount = row[1]
		ash.size_flags_horizontal = Control.SIZE_SHRINK_END
		%Stats.add_child(ash)
	balance.count_to(ash_total)


func _on_back() -> void:
	Audio.play(&"menu_select")
	back_pressed.emit()
