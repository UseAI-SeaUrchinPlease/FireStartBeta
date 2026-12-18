class_name Pray
extends Control
## ラン中の PRAY（#149）の結果の窓。盤面の上に画面いっぱいの窓を出す（0061）。OK・Esc・出し終えたあとの Enter で閉じて closed を出す。
## 「もう一度」か、出し終えて 0.3秒たったあとの Space で、閉じずに次の1枚を引く（again_pressed。0112）。
## SSR は一拍止めて前ぶれを光らせてから、フラッシュ・光線・輪・揺れで出す。SR は輪と小さなフラッシュ（0063）。
## 見せている途中にクリック・Enter・Space で残りを飛ばす。
## マウスを重ねたカード（開いたときは1枚目）の名前と、引いた時点の Lv の効果を下の帯に出す。初めて見つけたカード（図鑑にないカード）には NEW の札（0062）。
## 窓の下には残りの灰を、払う前の数から引いたあとの数へ数えて出す。
## 初めて見つけたカードは、並べる途中で1枚ずつ真ん中に大きく出す（CardCloseup。0084）。飛ばしても大写しは飛ばさない。
## 窓の下の帯の上にデッキの枠を並べる（#188）。引いて入ったカードは、押して選んで別の枠を押すか、ドラッグで別の枠へ動かせる
## （行き先のカードは捨てる）。重ねた枠の右上の × でデッキのカードを外す（捨てる）。枠を押しても窓は閉じない。
## デッキがいっぱいのとき（#150）は、入れ替える枠を選ばせる。OK は「入れない」になる。選ばせている間は「もう一度」を押せない。
## デッキの左にホールドの枠（#195、0126）。引いたカードを入れられ、ホールドとデッキは同じ操作で入れ替える（1フェーズの回数まで）。

## 結果の窓を閉じた。
signal closed
## デッキがいっぱいのとき、入れ替える枠を押した。
signal slot_picked(slot: int)
## from の枠のカードを to の枠へ動かす。引いて入ったカードなら to のカードは捨て（#188）、
## ほかはホールドとデッキの入れ替え（#195）。ホールドの枠は deck.size()。
signal moved(from: int, to: int)
## × でデッキの枠のカードを外す（捨てる。#188）。
signal removed(slot: int)
## 「もう一度」を押した（by_button はボタン、でなければ Space）。引けるかは Mining が決める（0112）。
signal again_pressed(by_button: bool)

const RARITY_COLORS: Dictionary[String, Color] = {
	"N": Color("a7b0bb"), "R": Color("4aa8ff"), "SR": Color("b878ff"), "SSR": Color("ffc53d"),
}
const TILE_DELAY := 0.09
const POP_SECONDS := 0.25
## 「NEW」「UP」の色（試作の --hot）。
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
## 出し終えてから、Space の「もう一度」を受けるまでの秒数（連打で灰を使い切らないように。0112）。
const AGAIN_SECONDS := 0.3

## 見せている途中の Tween と光。飛ばすときに止めて消す。
var _presenting: Array[Tween] = []
## 並べている途中（飛ばす前）か。飛ばすと残りのカードはすぐ出し、大写しだけ続ける。
var _sequence := false
## デッキがいっぱいで、入れ替える枠を選ばせている。テストが見る。
var choosing := false
## 窓の下のデッキの枠（show_deck で作る）と、その行の見出し、重ねた枠の右上に出す × のボタン。
var deck_view: DeckView
var _deck_label := Label.new()
var remove_button := Button.new()
## 今の1枚で入ったカードの id。これだけは別の枠へ動かせる。入っていなければ ""。
var _fresh := ""
## このフェーズで、あと何回ホールドとデッキを入れ替えられるか（#195）。
var _swaps_left := 0
## 重ねている枠について、下の帯に出した中身（_slot_key）。枠の中身が変わったら帯を出し直す。
var _shown_key := ""
## 次のカードまでの待ち。飛ばすときに終わらせて並べる続きへ進める。
var _wait_tween: Tween
## 窓を開くたびに増やす。閉じたあとに前の並べる続きが動かないように見る。
var _run := 0
## 出している大写し。テストが見る。
var closeup: CardCloseup
var _effects: Array[Node] = []
## 結果の窓の中の残りの灰（0071）。
var _window_ash := AshCount.new()
## Space の「もう一度」を受けるまでの残り秒数。見せている間は AGAIN_SECONDS に戻す。
var _again_wait := AGAIN_SECONDS
var _deny_tween: Tween
## 揺らす前の「もう一度」の位置。揺れの途中でまた断っても、ここへ戻す。
var _again_x := 0.0


func _ready() -> void:
	%OkButton.pressed.connect(_on_ok)
	%AgainButton.pressed.connect(again_pressed.emit.bind(true))
	# 灰が足りないときは断る音だけにするので、引けたときの押した音は Mining が鳴らす（0099 の PRAY と同じ）。
	%AgainButton.set_meta(Audio.OWN_PRESS_SOUND, true)
	%Bottom.add_child(_window_ash.setup(0, true))
	_window_ash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	%Bottom.move_child(_window_ash, %AgainButton.get_index())


func _process(delta: float) -> void:
	_again_wait = AGAIN_SECONDS if is_presenting() or closeup else maxf(_again_wait - delta, 0.0)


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
	if is_presenting():
		if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed):
			get_viewport().set_input_as_handled()
			skip_presentation()
		return
	# 出し終えたら Space で「もう一度」、Enter で閉じる（0112）。Space を Mining の PRAY に渡さない。
	# 枠を選ばせているときは、押し間違いで引いたカードを失わないよう何もしない（#133）。
	if event.is_action_pressed("pray") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if not choosing and _again_wait <= 0.0:
			again_pressed.emit(false)
	elif event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		if not choosing:
			# ボタンの音は Audio が鳴らす（0099）。キーで閉じたときはここで鳴らす。
			Audio.play(&"menu_select")
			close_results()


func _unhandled_input(event: InputEvent) -> void:
	# 一時停止のキー（Esc）でも閉じる。
	if %ResultLayer.visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		# 大写しの間は Esc で閉じない（0084）。
		if not closeup:
			# ボタンの音は Audio が鳴らす（0099）。キーで閉じたときはここで鳴らす。
			Audio.play(&"menu_select")
			close_results()


## 引いた結果を出す。窓の灰は払う前の数から、引いたあとの数へ数える。
func show_run_results(result: Dictionary, ash_before: int, ash_after: int) -> void:
	_window_ash.show_value(ash_before)
	show_results(result)
	_window_ash.count_to(ash_after)


## 窓の下の帯の上にデッキとホールドの枠を出す（出し直す）。levels は枠のカードの Lv（ホールドも）、held はホールドのカード、
## fresh は今の1枚で入ったカード（なければ ""）、swaps_left はこのフェーズに残るホールドとデッキの入れ替えの回数。
## 枠は HUD のデッキと同じく、レア度の色の枠と枠の下の LvN で出す（#183）。重ねた枠は白い枠、選んだ枠は黄色の枠にする。
func show_deck(deck: Array[String], levels: Dictionary, held: String, fresh: String, swaps_left: int) -> void:
	if not deck_view:
		_make_deck_row()
	_fresh = fresh
	_swaps_left = swaps_left
	deck_view.show_deck(deck, levels, held)
	deck_view.selected = -1
	_dim_hold()
	_place_remove(deck_view.hovered)


## 入れ替えを使い切り、引いて入ったカードもないときは、ホールドの枠を押せない見た目にする（#195）。
## 重ねたまま枠の中身や入れ替えの残りが変わったら（入れ替え・動かす・×・ホールド）、帯を出し直す。
func _dim_hold() -> void:
	deck_view.dim_hold = _swaps_left <= 0 and _fresh == "" and not choosing
	deck_view.queue_redraw()
	if deck_view.hovered >= 0 and _slot_key(deck_view.hovered) != _shown_key:
		_show_slot_info(deck_view.hovered)


func _make_deck_row() -> void:
	var row := HBoxContainer.new()
	row.name = "Slots"
	row.add_theme_constant_override("separation", 4)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_deck_label.text = "デッキ"
	_deck_label.theme_type_variation = &"Note"
	row.add_child(_deck_label)
	deck_view = DeckView.new()
	deck_view.name = "Deck"
	deck_view.with_hold = true
	# ボタンではないので、カードの乗った音と押した音は自分で鳴らす（0099）。
	deck_view.add_to_group(Audio.CARD_GROUP)
	deck_view.gui_input.connect(_on_deck_input)
	deck_view.mouse_exited.connect(_on_deck_exited)
	deck_view.set_drag_forwarding(_drag_from, _can_drop, _drop)
	row.add_child(deck_view)
	remove_button.text = "×"
	remove_button.focus_mode = Control.FOCUS_NONE
	remove_button.add_theme_font_size_override("font_size", 10)
	remove_button.add_theme_constant_override("h_separation", 0)
	remove_button.hide()
	remove_button.pressed.connect(func() -> void: removed.emit(remove_button.get_meta("slot")))
	remove_button.mouse_exited.connect(_on_deck_exited)
	deck_view.add_child(remove_button)
	# 帯の中に並べると効果の文が狭くなって切れるので、帯の上の行に出す。
	var column: VBoxContainer = %Bottom.get_parent()
	column.add_child(row)
	column.move_child(row, %Bottom.get_index())
	# DeckView は木に入ったとき（_ready）にマウスを受けない設定にするので、入れたあとで受けるようにする。
	deck_view.mouse_filter = Control.MOUSE_FILTER_STOP


## 引いたカードがデッキにない・空き枠もないとき、入れ替える枠を選ばせる。
func offer_slots() -> void:
	_deck_label.text = "入れ替える枠"
	%OkButton.text = "入れない"
	%AgainButton.disabled = true
	choosing = true
	_dim_hold()


func _on_deck_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_hover_slot(deck_view.slot_at(event.position))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var slot := deck_view.slot_at(event.position)
		if slot >= 0:
			press_slot(slot)


## マウスが枠の並びから出た。× のボタンに乗ったときは、その枠に重ねたままにする。
func _on_deck_exited() -> void:
	var mouse := get_global_mouse_position()
	if not remove_button.get_global_rect().has_point(mouse) and not deck_view.get_global_rect().has_point(mouse):
		_hover_slot(-1)


## 重ねた枠を白い枠にし、入っているカードを下の帯に出す（ボタンだったときと同じ）。カードの入った枠には右上に × を出す。
func _hover_slot(slot: int) -> void:
	if slot == deck_view.hovered:
		return
	deck_view.hovered = slot
	deck_view.queue_redraw()
	_place_remove(slot)
	if _id_at(slot) != "":
		Audio.hover(deck_view)
	_show_slot_info(slot)


## 重ねた枠の帯。カードの入った枠はそのカード、ホールドの枠はホールドの説明、空いたデッキの枠は空にする（外したカードを出したままにしない）。
func _show_slot_info(slot: int) -> void:
	if slot < 0:
		return
	_shown_key = _slot_key(slot)
	var id := _id_at(slot)
	if id != "":
		show_info({"id": id, "level": int(deck_view.levels.get(id, 1))})
	elif slot < deck_view.deck.size():
		%InfoName.text = ""
		%InfoEffect.text = ""
	if slot == deck_view.deck.size():
		_show_hold_info(id)


## 帯に出す中身が変わったかを見るための、枠のカード・Lv・入れ替えを使い切ったか。
func _slot_key(slot: int) -> String:
	var id := _id_at(slot)
	return "%s|%d|%s" % [id, int(deck_view.levels.get(id, 0)), _swaps_left <= 0]


## ホールドの枠に重ねたときの帯。効かないことと、入れ替えを使い切ったことを出す（#195）。
func _show_hold_info(id: String) -> void:
	if id == "":
		%InfoName.text = "ホールド（効かない）"
		%InfoName.remove_theme_color_override("font_color")
		%InfoEffect.text = "デッキに入れずに1枚取っておける。デッキとの入れ替えは1フェーズに%d回" % Rules.hold_swaps
	else:
		%InfoName.text += "　ホールド（効かない）"
	# 引いて入ったカードがあればホールドは行き先なので暗くしないが、使い切ったことは帯で伝える。
	if _swaps_left <= 0:
		%InfoEffect.text = "このフェーズはもう入れ替えた。" + %InfoEffect.text


## × はデッキのカードの枠にだけ出す（ホールドの枠には出さない）。
func _place_remove(slot: int) -> void:
	remove_button.visible = slot < deck_view.deck.size() and _id_at(slot) != ""
	if remove_button.visible:
		remove_button.set_meta("slot", slot)
		remove_button.reset_size()
		var rect := deck_view.slot_rect(slot)
		remove_button.position = Vector2(rect.end.x, rect.position.y) - remove_button.size / 2.0


func _id_at(slot: int) -> String:
	return deck_view.id_at(slot)


## 枠を押した（テストは直接呼ぶ）。選ばせている間はその枠と入れ替える。
## ほかのときは、引いて入ったカードの枠を押して選び、次に押した枠へ動かす。窓は閉じない（0112、#188）。
func press_slot(slot: int) -> void:
	var selected := deck_view.selected
	if choosing:
		# 演出の途中で押しても入れ替える。
		slot_picked.emit(slot)
		_stop_choosing()
	elif selected >= 0 and _can_move(selected, slot):
		moved.emit(selected, slot)
	elif slot != selected and _can_pick(slot):
		deck_view.selected = slot
		deck_view.queue_redraw()
	elif selected >= 0:
		deck_view.selected = -1
		deck_view.queue_redraw()
	else:
		# 押しても何も起きない枠では音を鳴らさない（0099 のボタンと同じ）。
		return
	Audio.play(&"card_select")


## 動かせるカードの枠か。今の1枚で入ったカードと、入れ替えが残っていればホールドとデッキのカード（並べ替えはしない。#188、#195）。
func _can_pick(slot: int) -> bool:
	return _id_at(slot) != "" and (_id_at(slot) == _fresh or _swaps_left > 0)


## 今の1枚で入ったカードはどの枠へも動かせる。ほかはホールドとデッキのあいだだけ。
func _can_move(from: int, to: int) -> bool:
	if to < 0 or to == from or not _can_pick(from):
		return false
	var hold := deck_view.deck.size()
	return _id_at(from) == _fresh or (from == hold) != (to == hold)


## ドラッグで動かす: 動かせるカードの枠から始め、ほかの枠に落とす。
func _drag_from(at: Vector2) -> Variant:
	var slot := deck_view.slot_at(at)
	if choosing or not _can_pick(slot):
		return null
	# テストはドラッグの外から呼ぶ。
	if get_viewport().gui_is_dragging():
		var preview := TextureRect.new()
		preview.texture = CardView.icon_for(_id_at(slot))
		deck_view.set_drag_preview(preview)
	return {"slot": slot}


func _can_drop(at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("slot") and _can_move(data.slot, deck_view.slot_at(at))


func _drop(at: Vector2, data: Variant) -> void:
	Audio.play(&"card_select")
	moved.emit(data.slot, deck_view.slot_at(at))


## 選ばせている間の OK は「入れない」: 引いたカードは捨てて、窓は開いたまま（0112）。
func _on_ok() -> void:
	if choosing:
		_stop_choosing()
	else:
		close_results()


## 選ばせるのをやめ、見出しと OK と「もう一度」を戻す。デッキの枠は出したまま（#188）。
func _stop_choosing() -> void:
	_deck_label.text = "デッキ"
	%OkButton.text = "OK [Enter]"
	%AgainButton.disabled = false
	choosing = false
	_dim_hold()


## 灰が足りないときは「もう一度」を薄くする（押せる。押すと断る）。
func dim_again(dim: bool) -> void:
	%AgainButton.modulate.a = Hud.PRAY_DIM if dim else 1.0


## 引けないときの「もう一度」: 左右に揺れて断る（HUD の PRAY と同じ）。
func deny_again() -> void:
	var button: Button = %AgainButton
	if _deny_tween and _deny_tween.is_valid():
		_deny_tween.kill()
	else:
		_again_x = button.position.x
	_deny_tween = button.create_tween()
	for offset: float in [Hud.DENY_SHAKE, -Hud.DENY_SHAKE, Hud.DENY_SHAKE / 2.0, 0.0]:
		_deny_tween.tween_property(button, "position:x", _again_x + offset, 0.05)


func show_results(result: Dictionary) -> void:
	skip_presentation()
	# 「もう一度」で出し直すとき、前の並べる続きを止める。
	_run += 1
	_again_wait = AGAIN_SECONDS
	for child in %Results.get_children():
		child.queue_free()
	%InfoName.text = ""
	%InfoEffect.text = ""
	var draws: Array[Dictionary] = result.draws
	_show_tiles(draws)
	# 開いたときから下の帯に1枚目を出しておき、マウスを重ねたカードに切り替える（0083）。
	show_info(draws[0])
	%ResultLayer.show()


func close_results() -> void:
	_run += 1
	skip_presentation()
	%ResultLayer.hide()
	for child in %Results.get_children():
		child.queue_free()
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
	return draw.new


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
	if draw.level <= 1:
		return tile
	var tag := Label.new()
	# 不死鳥は Lv でなく回数が1つ増える（0120）。
	tag.text = "+1" if draw.id == "phoenix" else "UP"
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
	var level := Cards.art_level_text(draw.id, draw.level)
	%InfoName.text = "%s　%s %s" % [card.name, card.rarity, level]
	%InfoName.add_theme_color_override("font_color", RARITY_COLORS[card.rarity])
	%InfoEffect.text = Cards.describe(draw.id, draw.level)


## 初めて見つけたカードの右上に斜めに重ねる、黄色の大きな「NEW」。ゆっくり明滅する。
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
