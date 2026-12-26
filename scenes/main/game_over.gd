class_name GameOver
extends Control
## ランの結果と、その右にリーダーボードの上位 10 件を出し（#154）、「もう一度」で新しいランを始め、「タイトルへ」でタイトルへ戻る（0110）。見出しと原因は真ん中、結果は項目名を左・値を右に揃えた表（0067）。ヒントは出さない（#153）。

signal back_pressed
## 「もう一度」を押した。main.gd がタイトルを通らずに新しいランを始める（0110）。
signal retry_pressed

## デッキの枠に重ねたときの吹き出し（0103）。テストが見る。
var tip := CardTip.new()
## ラン中の曲が消えてから曲を鳴らすまでの待ち（0114）。テストが見る。
var music_timer := Timer.new()
## 結果の表の右に並べるリーダーボード（#154）。タイムアタックはゴール時だけ出す。テストが見る。
var leaderboard := LeaderboardView.new()
## 10 位以内に入ったときに出す、名前を入れる窓（#154）。出していなければ null。テストが見る。
var entry: LeaderboardEntry
## このランの結果。リーダーボードを読めたら、10 位以内に入るかを見る。
var _result: Dictionary = {}
## 名前を入れる窓は 1 回だけ出す（登録したあとの読み直しでは出さない）。
var _entry_offered := false

const CAUSE_ID: Dictionary[Mining.Cause, String] = {
	Mining.Cause.COLD: "cold",
	Mining.Cause.CAUGHT: "caught",
	Mining.Cause.GAVE_UP: "gave_up",
	Mining.Cause.GOAL: "goal",
}
## 数値設定を変えたラン・デッキを直したランは比べられないので登録しない（0059、0111）。
const NOT_ELIGIBLE_TEXT := "数値設定を変えたランは登録できません"

const CAUSE_TEXT: Dictionary[Mining.Cause, String] = {
	Mining.Cause.COLD: "温度が目標に届かなかった",
	Mining.Cause.CAUGHT: "スクロールに追いつかれた",
	Mining.Cause.GAVE_UP: "あきらめた",
	Mining.Cause.GOAL: "ゴールに到達した",
}


func _ready() -> void:
	# ラン中の曲を消し、消えきってから専用の曲を鳴らす（0114。効果音 game_over は鳴らさない）。
	# ラン中の曲が消えきる前にも重ねない。待つ間に画面を離れたら、Timer ごと消えて鳴らさない。
	Audio.stop_music()
	music_timer.one_shot = true
	music_timer.wait_time = Rules.music_fade_seconds
	music_timer.timeout.connect(Audio.play_game_over_music)
	add_child(music_timer)
	music_timer.start()
	leaderboard.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	%Body.add_child(leaderboard)
	leaderboard.loaded.connect(_on_leaderboard_loaded)
	%RetryButton.pressed.connect(_on_retry)
	%BackButton.pressed.connect(_on_back)


## 結果の表: 到達フェーズ・デッキ（空き枠とホールドも）・獲得灰（始めの灰を含む）・集めた温度・時間（#153）。
func show_result(result: Dictionary) -> void:
	_result = result
	leaderboard.mode = "time_attack" if result.get("time_attack", false) else "endless"
	leaderboard.visible = leaderboard.mode == "endless" or result.cause == Mining.Cause.GOAL
	if leaderboard.visible:
		leaderboard.set_note("" if can_register() else NOT_ELIGIBLE_TEXT)
		leaderboard.fetch()
	var seconds := floori(result.seconds)
	%CauseLabel.text = CAUSE_TEXT[result.cause]
	# デッキの左にホールドの枠を1つ出す（#195、0126）。
	var held: Dictionary = result.get("held", {})
	var deck := DeckView.new()
	deck.with_hold = true
	deck.show_deck(result.deck, result.cards.merged(held), "" if held.is_empty() else held.keys()[0])
	if not tip.is_inside_tree():
		add_child(tip)
	deck.show_tips(tip)
	var rows := [
		["到達フェーズ", str(result.phase)],
		["デッキ", deck],
		["獲得灰", AshCount.new().setup(result.ash_earned)],
		["集めた温度", "%d℃" % floori(result.total_heat)],
		["時間", "%d:%02d" % [seconds / 60, seconds % 60]],
	]
	if result.get("time_attack", false):
		%Heading.text = "タイムアタック クリア" if result.cause == Mining.Cause.GOAL else "タイムアタック 終了"
		if result.cause == Mining.Cause.GOAL:
			music_timer.stop()
			if result.get("new_best", false):
				%CauseLabel.text = "自己ベスト更新！"
			elif not result.time_attack_ranked or result.picked:
				%CauseLabel.text = "数値設定を使ったため記録対象外"
		rows[4] = ["タイム", Rules.format_time_attack(result.time_attack_ms) if result.time_attack_ms > 0 else "0:00.000"]
		rows.append(["自己ベスト", Rules.format_time_attack(result.best_time_attack_ms)])
	else:
		%Heading.text = "ゲームオーバー"
	for child in %Stats.get_children():
		child.free()
	for row in rows:
		var label := Label.new()
		label.text = row[0]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		%Stats.add_child(label)
		if row[1] is Control:
			var part: Control = row[1]
			part.size_flags_horizontal = Control.SIZE_SHRINK_END
			%Stats.add_child(part)
			continue
		var value := Label.new()
		value.text = row[1]
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.theme_type_variation = &"Number"
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		%Stats.add_child(value)


## 赤い帯が出ているラン（数値設定を変えた・デッキを直した）は登録しない。
func can_register() -> bool:
	# 初期値はゲームの起動時に控える（main.gd）。控えていない（画面だけを作るテスト）ときは変えていない扱い。
	var tuned := not Tuning.defaults.is_empty() and not Tuning.changed_keys().is_empty()
	if _result.is_empty() or _result.get("picked", false) or tuned:
		return false
	if _result.get("time_attack", false):
		return _result.cause == Mining.Cause.GOAL and _result.time_attack_ranked and _result.time_attack_ms > 0
	return true


## 読めたリーダーボードに、このランが 10 位以内に入るなら名前を入れる窓を出す。
func _on_leaderboard_loaded(rows: Array[Dictionary]) -> void:
	if _entry_offered or not can_register():
		return
	var phase: int = _result.phase
	var heat := floori(_result.total_heat)
	var rank := Leaderboard.time_attack_rank_of(rows, _result.time_attack_ms) if leaderboard.mode == "time_attack" else Leaderboard.rank_of(rows, phase, heat)
	if rank == 0:
		return
	_entry_offered = true
	var where := Leaderboard.target(LeaderboardView._page_host(), LeaderboardView._page_path())
	entry = LeaderboardEntry.new()
	var seconds: float = _result.time_attack_ms / 1000.0 if leaderboard.mode == "time_attack" else _result.seconds
	entry.setup(where, rank, Leaderboard.run_payload(where.env, "", phase, heat, seconds, CAUSE_ID[_result.cause],
		leaderboard.mode, _result.get("seed", 0)))
	entry.registered.connect(_on_registered)
	entry.tree_exited.connect(func() -> void: entry = null)
	add_child(entry)


func _on_registered(id: int, _rank: int) -> void:
	leaderboard.highlight_id = id
	if leaderboard.mode == "time_attack":
		leaderboard.highlight_name = entry.last_payload.name
		leaderboard.highlight_time_ms = entry.last_payload.time_ms
	leaderboard.fetch()


func _on_retry() -> void:
	# 画面は消されるのがフレームの終わりなので、待ちを先に止めて次の画面の曲を上書きしない。
	music_timer.stop()
	retry_pressed.emit()


func _on_back() -> void:
	music_timer.stop()
	back_pressed.emit()
