class_name Pray
extends Control
## PRAY（カードガチャ）。回数ごとのボタンで灰を払って引き、結果を画面いっぱいの窓に出す（0061）。
## 10枚まではカードの絵、それより多いとカードごとのまとめ。OK か Esc で窓を閉じる。
## SSR は一拍止めて前ぶれを光らせてから、フラッシュ・光線・輪・揺れで出す。SR は輪と小さなフラッシュ（0063）。
## 見せている途中にクリック・Enter・Space で残りを飛ばす。
## マウスを重ねたカード（開いたときは1枚目）の名前と、引いた時点の Lv の効果を下の帯に出す。初めて手に入れたカードには NEW の札（0062）。
## 窓の下には残りの灰と「もう1回」「もう10連」も出し、窓を閉じずに同じ回数で引き直せる（0080）。
## 初めて手に入れたカードは、並べる途中で1枚ずつ真ん中に大きく出す（CardCloseup。0084）。飛ばしても大写しは飛ばさない。
## ラン中の PRAY（#149）は in_run にして、PRAY の画面は出さず結果の窓だけを盤面の上に出す。灰はランの灰で、「もう〇」は出さない。
## デッキがいっぱいのとき（#150）は、窓の下の帯の上にデッキの枠を並べ、押した枠と入れ替える。OK は「入れない」になる。

signal back_pressed
signal zukan_pressed
## ラン中の結果の窓を閉じた。
signal closed
## デッキがいっぱいのとき、入れ替える枠を押した。
signal slot_picked(slot: int)

const RARITY_COLORS: Dictionary[String, Color] = {
	"N": Color("a7b0bb"), "R": Color("4aa8ff"), "SR": Color("b878ff"), "SSR": Color("ffc53d"),
}
const TILE_LIMIT := 10
const TILE_DELAY := 0.09
const POP_SECONDS := 0.45
## 「NEW」「UP」「灰+n」の色（試作の --hot）。
const TAG_COLOR := Color("ffe27a")
## SSR の前ぶれと、出た瞬間の光の秒数。SSR のあとのカードは、この2つが終わるまで待つ。
const SSR_GLOW_SECONDS := 0.45
const BURST_SECONDS := 0.55
## フラッシュの濃さと秒数、SSR の揺れの大きさ（px）。
const SSR_FLASH := 0.5
const SR_FLASH := 0.25
const FLASH_SECONDS := 0.3
const SHAKE_PX := 4.0
## NEW の札の明滅（不透明度の下限と、1往復の秒数）。
const NEW_DIM := 0.45
const NEW_BLINK_SECONDS := 0.9

var _rng := RandomNumberGenerator.new()
var _buttons: Dictionary[int, Button] = {}
var _pulled_with := 1
## 見せている途中の Tween と光。飛ばすときに止めて消す。
var _presenting: Array[Tween] = []
## 並べている途中（飛ばす前）か。飛ばすと残りのカードはすぐ出し、大写しだけ続ける。
var _sequence := false
## 次のカードまでの待ち。飛ばすときに終わらせて並べる続きへ進める。
var _wait_tween: Tween
## 窓を開くたびに増やす。閉じたあとに前の並べる続きが動かないように見る。
var _run := 0
## 出している大写し。テストが見る。
var closeup: CardCloseup
var _effects: Array[Node] = []
## 持っている灰（0071）。引くと前の数から数える。
var _ash := AshCount.new()
## 結果の窓の中の、残りの灰と「もう〇」のボタン（0080）。
var _window_ash := AshCount.new()
var _again: Button
## ラン中の PRAY か。add_child の前に入れる。
var in_run := false


func _ready() -> void:
	# 図鑑から戻ったときは、鳴っているガチャの曲を続ける（0060）。ラン中は Mining が入れ替える。
	if not in_run:
		Audio.play_pray_music()
	_rng.randomize()
	%BackButton.pressed.connect(_on_back)
	%ZukanButton.pressed.connect(_on_zukan)
	%Header.add_child(_ash.setup(MetaProgress.ash, true))
	%OkButton.pressed.connect(close_results)
	%Bottom.add_child(_window_ash.setup(MetaProgress.ash, true))
	_window_ash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	%Bottom.move_child(_window_ash, %OkButton.get_index())
	for count in Gacha.PULL_COUNTS:
		var button := _pull_button("1回" if count == 1 else "%d連" % count, Gacha.cost(count))
		button.pressed.connect(_on_pull.bind(count))
		%Pulls.add_child(button)
		_buttons[count] = button
	%NoteLabel.text = "%s　%d枚ごとに R 以上1枚確定\n同じカードは重ねがけ（上限Lv%d。超えた分は灰に戻る）" % [
		_rates_text(), Gacha.GUARANTEE_EVERY, Cards.MAX_LEVEL,
	]
	_refresh()


## 「1回 [灰]5」のボタン。値段は灰の部品で出す（Button の文字には絵を混ぜられないので、子に並べる）。
func _pull_button(label: String, cost: int) -> Button:
	var button := Button.new()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var text := Label.new()
	text.text = label + "　"
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	row.add_child(AshCount.new().setup(cost))
	button.add_child(row)
	button.custom_minimum_size = Vector2(140, row.get_combined_minimum_size().y + 4)
	return button


## 見せている途中のクリック・Enter・Space は、カードのボタンより先に受けて残りを飛ばす。
## 大写しの間は大写しに渡す（演出を飛ばすか閉じる）。
func _input(event: InputEvent) -> void:
	if not %ResultLayer.visible:
		return
	if closeup:
		if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			get_viewport().set_input_as_handled()
			closeup.press()
		return
	if not is_presenting():
		return
	if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed):
		get_viewport().set_input_as_handled()
		skip_presentation()


func _unhandled_input(event: InputEvent) -> void:
	# ラン中は一時停止のキー（Esc）でも閉じる。
	if event.is_action_pressed("ui_cancel") or (in_run and event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		# 大写しの間は Esc で閉じない（0084）。
		if closeup:
			return
		if %ResultLayer.visible:
			close_results()
		else:
			_on_back()


## 今あるカードで実際に出る率（カードのないレア度は抜いて振り直す）。
func _rates_text() -> String:
	var total := 0
	for rarity in Gacha.RARITY_ORDER:
		if _has_rarity(rarity):
			total += Gacha.WEIGHTS[rarity]
	var parts := PackedStringArray()
	for rarity in ["N", "R", "SR", "SSR"]:
		if _has_rarity(rarity):
			parts.append("%s %d%%" % [rarity, roundi(100.0 * Gacha.WEIGHTS[rarity] / total)])
	return " / ".join(parts)


func _has_rarity(rarity: String) -> bool:
	return Cards.ALL.any(func(card: Dictionary) -> bool: return card.rarity == rarity)


func _refresh() -> void:
	if in_run:
		return
	_ash.count_to(MetaProgress.ash)
	_window_ash.count_to(MetaProgress.ash)
	for count in _buttons:
		_enable(_buttons[count], MetaProgress.ash >= Gacha.cost(count))
	if _again:
		_enable(_again, MetaProgress.ash >= Gacha.cost(_pulled_with))


## 文字と値段は子に並べているので、押せないときの文字の色が効かない。子ごと薄くする。
func _enable(button: Button, enabled: bool) -> void:
	button.disabled = not enabled
	button.get_child(0).modulate.a = 1.0 if enabled else 0.4


## 窓の「もう1回」「もう10連」を、引いた回数で作り直す。
func _make_again(count: int) -> void:
	if _again:
		_again.free()
	_again = _pull_button("もう" + ("1回" if count == 1 else "%d連" % count), Gacha.cost(count))
	_again.pressed.connect(_on_pull.bind(count))
	%Bottom.add_child(_again)
	%Bottom.move_child(_again, %OkButton.get_index())


func _on_pull(count: int) -> void:
	var before := MetaProgress.cards.duplicate()
	# PRAY の画面から引いたときも、窓の灰は引く前の数から数えて減らす。
	if not %ResultLayer.visible:
		_window_ash.show_value(MetaProgress.ash)
	var result := MetaProgress.pray(count, _rng)
	if result.is_empty():
		return
	show_results(before, result)
	_pulled_with = count
	if not _again or _again.get_meta("count", 0) != count:
		_make_again(count)
		_again.set_meta("count", count)
	_refresh()


## ラン中の PRAY の結果を出す。窓の灰は払う前の数から、引いたあとの数へ数える。
func show_run_results(before: Dictionary, result: Dictionary, ash_before: int, ash_after: int) -> void:
	_window_ash.show_value(ash_before)
	show_results(before, result)
	_window_ash.count_to(ash_after)


## デッキの枠を並べて、入れ替える枠を選ばせる。deck は枠ごとの id、cards はその Lv。
func offer_slots(deck: Array[String], cards: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.name = "Slots"
	row.add_theme_constant_override("separation", 4)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var label := Label.new()
	label.text = "入れ替える枠"
	label.theme_type_variation = &"Note"
	row.add_child(label)
	for i in deck.size():
		var draw := {"id": deck[i], "level": int(cards.get(deck[i], 1))}
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(DeckView.SLOT, DeckView.SLOT)
		var icon := TextureRect.new()
		icon.texture = CardView.icon_for(deck[i])
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(icon)
		button.mouse_entered.connect(show_info.bind(draw))
		button.pressed.connect(_on_slot_pressed.bind(i))
		row.add_child(button)
	# 帯の中に並べると効果の文が狭くなって切れるので、帯の上の行に出す。
	var column: VBoxContainer = %Bottom.get_parent()
	column.add_child(row)
	column.move_child(row, %Bottom.get_index())
	%OkButton.text = "入れない"


func _on_slot_pressed(slot: int) -> void:
	# 演出の途中で押しても、入れ替えてから閉じる。
	slot_picked.emit(slot)
	close_results()


func show_results(before: Dictionary, result: Dictionary) -> void:
	# 引き直しで、前の結果の光や揺れが残らないようにする。
	skip_presentation()
	for child in %Results.get_children():
		child.queue_free()
	%InfoName.text = ""
	%InfoEffect.text = ""
	var draws: Array[Dictionary] = result.draws
	if draws.size() <= TILE_LIMIT:
		_show_tiles(draws)
		# 開いたときから下の帯に1枚目を出しておき、マウスを重ねたカードに切り替える（0083）。
		show_info(draws[0])
	else:
		_present_summary(before, draws, result.refund)
	$Margin.hide()
	%ResultLayer.show()


## 結果の窓を閉じて、いつもの PRAY 画面に戻す。
func close_results() -> void:
	Audio.play(&"menu_select")
	_run += 1
	skip_presentation()
	%ResultLayer.hide()
	$Margin.visible = not in_run
	for child in %Results.get_children():
		child.queue_free()
	if in_run:
		closed.emit()


func _show_tiles(draws: Array[Dictionary]) -> void:
	var grid := GridContainer.new()
	grid.columns = mini(draws.size(), 5)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	%Results.add_child(grid)
	var slots: Array[Control] = []
	var tiles: Array[CardView] = []
	for draw in draws:
		# GridContainer は子の scale を戻すので、枠だけを置いて中のタイルを弾ませる。
		var slot := Control.new()
		slot.custom_minimum_size = CardView.SIZE
		grid.add_child(slot)
		var tile := _tile(draw)
		slot.add_child(tile)
		tile.pivot_offset = CardView.SIZE / 2.0
		tile.scale = Vector2(0.3, 0.3)
		tile.modulate.a = 0.0
		slots.append(slot)
		tiles.append(tile)
	_present_tiles(slots, tiles, draws)


## カードを順に弾ませて出す。SSR は前ぶれを光らせてから出し、あとのカードは光が終わるまで待つ（0063）。
## 初めてのカードは着いたところで大写しを出し、閉じてから続ける（0084）。
func _present_tiles(slots: Array[Control], tiles: Array[CardView], draws: Array[Dictionary]) -> void:
	var run := _run
	_sequence = true
	for i in draws.size():
		var draw := draws[i]
		var ssr: bool = draw.rarity == "SSR"
		if _sequence and ssr:
			_glow(slots[i])
			await _wait(SSR_GLOW_SECONDS)
			if run != _run:
				return
		# 前ぶれの間に飛ばしたら、カードはもう出ている。
		if _sequence:
			_pop(slots[i], tiles[i], draw)
		if _is_new(draw):
			await _wait(BURST_SECONDS if ssr else POP_SECONDS)
			if run != _run:
				return
			await _show_closeup(draw, tiles[i])
			if run != _run:
				return
		else:
			await _wait(BURST_SECONDS if ssr else TILE_DELAY)
			if run != _run:
				return
	_sequence = false


func _pop(slot: Control, tile: CardView, draw: Dictionary) -> void:
	Audio.play(StringName("rarity_" + draw.rarity))
	if draw.rarity == "SR" or draw.rarity == "SSR":
		_burst(slot, draw.rarity)
	var tween := tile.create_tween()
	_presenting.append(tween)
	tween.tween_property(tile, "scale", Vector2.ONE, POP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(tile, "modulate:a", 1.0, POP_SECONDS * 0.5)


## 11枚以上: 初めてのカードを1枚ずつ大写しにしてから、まとめを出す（0084）。
func _present_summary(before: Dictionary, draws: Array[Dictionary], refund: int) -> void:
	var run := _run
	for draw in draws:
		if _is_new(draw):
			await _show_closeup(draw, null)
			if run != _run:
				return
	_show_summary(before, draws, refund)


func _show_closeup(draw: Dictionary, from: Control) -> void:
	closeup = CardCloseup.new().setup(draw, from)
	%ResultLayer.add_child(closeup)
	await closeup.closed
	closeup = null


## 並べている途中だけ待つ。飛ばしたあとは待たない。
func _wait(seconds: float) -> void:
	if not _sequence:
		return
	_wait_tween = create_tween()
	_wait_tween.tween_interval(seconds)
	await _wait_tween.finished


func _is_new(draw: Dictionary) -> bool:
	return draw.new and draw.refund <= 0


func is_presenting() -> bool:
	return _sequence or _presenting.any(func(tween: Tween) -> bool: return tween.is_valid() and tween.is_running())


## 残りの見せ方を飛ばして、全部のカードをすぐ出す。初めてのカードの大写しは、このあと1枚ずつ出す。
func skip_presentation() -> void:
	_sequence = false
	for tween in _presenting:
		if tween.is_valid():
			tween.kill()
	_presenting.clear()
	for effect in _effects:
		if is_instance_valid(effect):
			effect.queue_free()
	_effects.clear()
	$ResultLayer/Margin.position = Vector2.ZERO
	for tile in %Results.find_children("*", "CardView", true, false):
		tile.scale = Vector2.ONE
		tile.modulate.a = 1.0
	# カードを出し終えてから並べる続きへ進める（大写しが持ち上げるカードを隠したままにするため）。
	if _wait_tween and _wait_tween.is_valid():
		_wait_tween.custom_step(3600.0)


## SSR の前ぶれ: めくる前のカードの場所で光が脈打つ。
func _glow(slot: Control) -> void:
	var glow := PrayBurst.new().setup(PrayBurst.Mode.GLOW, RARITY_COLORS["SSR"])
	_add_effect(glow, slot, SSR_GLOW_SECONDS)


## 出た瞬間の光。SSR は光線と強いフラッシュと揺れ、SR は輪と小さなフラッシュ。
func _burst(slot: Control, rarity: String) -> void:
	var ssr := rarity == "SSR"
	_add_effect(PrayBurst.new().setup(PrayBurst.Mode.BURST, RARITY_COLORS[rarity], ssr), slot, BURST_SECONDS)
	var flash := ColorRect.new()
	flash.color = Color(1, 0.93, 0.75, SSR_FLASH) if ssr else Color(1, 1, 1, SR_FLASH)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	%ResultLayer.add_child(flash)
	_effects.append(flash)
	var fade := flash.create_tween()
	_presenting.append(fade)
	fade.tween_property(flash, "color:a", 0.0, FLASH_SECONDS)
	fade.tween_callback(flash.queue_free)
	if ssr:
		var margin: Control = $ResultLayer/Margin
		var shake := margin.create_tween()
		_presenting.append(shake)
		for offset in [Vector2(SHAKE_PX, -SHAKE_PX), Vector2(-SHAKE_PX, SHAKE_PX * 0.5), Vector2(SHAKE_PX * 0.5, 0), Vector2.ZERO]:
			shake.tween_property(margin, "position", offset, 0.05)


## 光をカードの真ん中に置き、progress を 0 から 1 へ進めて消す。
func _add_effect(effect: PrayBurst, slot: Control, seconds: float) -> void:
	%ResultLayer.add_child(effect)
	effect.position = slot.global_position + CardView.SIZE / 2.0
	_effects.append(effect)
	var tween := effect.create_tween()
	_presenting.append(tween)
	tween.tween_property(effect, "progress", 1.0, seconds)
	tween.tween_callback(effect.queue_free)


func _tile(draw: Dictionary) -> CardView:
	var tile := CardView.new().setup(Cards.find(draw.id), draw.level)
	tile.mouse_entered.connect(show_info.bind(draw))
	if _is_new(draw):
		tile.add_child(_new_badge())
		return tile
	# 見つけたことはあるがデッキになかったカードは Lv1 で入るので、UP は付けない（#150）。
	if draw.refund <= 0 and draw.level <= 1:
		return tile
	var tag := Label.new()
	tag.text = "灰+%d" % draw.refund if draw.refund > 0 else "UP"
	tag.add_theme_font_size_override("font_size", 10)
	tag.add_theme_color_override("font_color", TAG_COLOR)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.position = Vector2(CardView.TEXT_RECT.position.x, CardView.TEXT_RECT.end.y - 28)
	tag.size = Vector2(CardView.TEXT_RECT.size.x, 0)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(tag)
	return tile


## 下の帯に、カードの名前と Lv、引いた時点の Lv の効果を出す。
func show_info(draw: Dictionary) -> void:
	var card := Cards.find(draw.id)
	var level := "MAX" if draw.level >= Cards.MAX_LEVEL else "Lv.%d" % draw.level
	%InfoName.text = "%s　%s %s" % [card.name, card.rarity, level]
	%InfoName.add_theme_color_override("font_color", RARITY_COLORS[card.rarity])
	%InfoEffect.text = Cards.describe(draw.id, draw.level)


## 初めて手に入れたカードの右上に斜めに重ねる、黄色の大きな「NEW」。ゆっくり明滅する。
func _new_badge() -> Label:
	var badge := Label.new()
	badge.name = "NewBadge"
	badge.text = "NEW"
	badge.add_theme_font_size_override("font_size", 16)
	badge.add_theme_color_override("font_color", TAG_COLOR)
	badge.add_theme_color_override("font_outline_color", Color.BLACK)
	badge.add_theme_constant_override("outline_size", 4)
	badge.position = Vector2(CardView.SIZE.x - 36, -6)
	badge.rotation_degrees = 18.0
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween := badge.create_tween().set_loops()
	tween.tween_property(badge, "modulate:a", NEW_DIM, NEW_BLINK_SECONDS / 2.0).set_trans(Tween.TRANS_SINE)
	tween.tween_property(badge, "modulate:a", 1.0, NEW_BLINK_SECONDS / 2.0).set_trans(Tween.TRANS_SINE)
	return badge


func _show_summary(before: Dictionary, draws: Array[Dictionary], refund: int) -> void:
	var heading := Label.new()
	heading.text = "%d連の結果　灰+%d" % [draws.size(), refund]
	%Results.add_child(heading)
	var rows := Gacha.summarize(before, draws)
	for row in rows:
		var label := Label.new()
		var levels := "NEW Lv%d" % row.to if row.from == 0 else "Lv%d→Lv%d" % [row.from, row.to]
		label.text = "%s %s ×%d　%s%s" % [
			row.rarity, Cards.find(row.id).name, row.count, levels, "　灰+%d" % row.refund if row.refund > 0 else "",
		]
		label.theme_type_variation = &"Note"
		label.add_theme_color_override("font_color", RARITY_COLORS[row.rarity])
		%Results.add_child(label)
	Audio.play(StringName("rarity_" + rows[0].rarity))


func _on_zukan() -> void:
	Audio.play(&"menu_select")
	zukan_pressed.emit()


func _on_back() -> void:
	Audio.play(&"menu_select")
	back_pressed.emit()
