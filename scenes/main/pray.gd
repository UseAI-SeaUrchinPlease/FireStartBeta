class_name Pray
extends Control
## ラン中の PRAY（#149）の結果の窓。盤面の上に画面いっぱいの窓を出す（0061）。OK・Esc・出し終えたあとの Enter で閉じて closed を出す。
## 「もう一度」か、出し終えて 0.3秒たったあとの Space で、閉じずに次の1枚を引く（again_pressed。0112）。
## SSR は一拍止めて前ぶれを光らせてから、フラッシュ・光線・輪・揺れで出す。SR は光線と輪と小さなフラッシュ（0063）。
## 引いた1枚は裏向きで震えてからめくれ（0142）、そのあとに入る枠へ飛ぶ。ぶつかったら枠を更新し、上がった Lv・回数を枠の上に出す（0141）。
## 見せている途中にクリック・Enter・Space でぶつかったところまで飛ばす。
## 重ねたカードの名前・Lv・効果は吹き出しに、枠の説明と知らせは下の帯に出す（0128）。初めて見つけたカード（図鑑にないカード）には NEW の札（0062）。
## 窓の下には残りの灰を、払う前の数から引いたあとの数へ数えて出す。
## ランでは毎回大写しから3つのゾーンへ飛ぶ。初めての大写しは一段ずつ進める（0164）。
## カード全体をつかんだ位置で動かし、元の枠には薄く残す。
## カードの入った枠に落とすと入れ替わり、空いた枠に落とすとそこへ動く。窓は閉じない。動かしてよいかと入れ替えの回数は Mining が決める。

## 結果の窓を閉じた。
signal closing
signal closed
## from の枠のカードを to の枠に落とした（0127）。枠の番号はデッキが 0〜、ホールドが deck.size()、捨てる枠が deck.size() + 1。
signal moved(from: int, to: int)
## 「もう一度」を押した（by_button はボタン、でなければ Space）。引けるかは Mining が決める（0112）。
signal again_pressed(by_button: bool)

const RARITY_COLORS: Dictionary[String, Color] = {
	"N": Color("a7b0bb"), "R": Color("4aa8ff"), "SR": Color("b878ff"), "SSR": Color("ffc53d"),
}
const TILE_DELAY := 0.09
const CHARGE_SECONDS := 0.4
const FOLD_SECONDS := 0.1
const OPEN_SECONDS := 0.15
const POP_SECONDS := 0.25
## 「NEW」と上がった Lvの色（試作の --hot）。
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

## 見せている途中の Tween と光。飛ばすときに止めて消す。
var _opening: Tween
var _closing: Tween
var _presenting: Array[Tween] = []
## 並べている途中（飛ばす前）か。飛ばすと残りのカードはすぐ出し、大写しだけ続ける。
var _sequence := false
var _back: TextureRect
var _charge_player := AudioStreamPlayer.new()
## 窓の下のホールド・デッキ・捨てる枠（show_deck で作る）。
var hold_view: PrayZone
var deck_view: PrayZone
var discard_view: PrayZone
## マウスを重ねている枠の番号（枠の番号は moved と同じ）。なければ -1。
var _hovered := -1
## カードの吹き出し（0128）。テストが見る。
var tip := CardTip.new()
## 枠のカードをドラッグしている間か。この間は吹き出しを出さない。
var _dragging := false
## 枠を押した位置（枠の中の座標）。ドラッグが始まるまでにマウスが動いても、ここでつまむ枠とずれを決める（0129）。
var _press_position := Vector2.ZERO
## つまんだカードの元の枠がある PrayZone。ドラッグが終わったら薄さを戻す。
var _source_view: PrayZone
## ドラッグ中のカード。テストが見る。
var drag_preview: Control
## 入れ替えを断った知らせを帯に残しているか。枠のすき間や背景に出ても消さず、別の枠やカードに重ねるか出し直すまで残す（0128）。
var _warning := false
var _swap_count: Label
var _swap_shake: Tween
## このフェーズで、あと何回ホールドとデッキを入れ替えられるか（#195）。
var _swaps_left := 0
## 重ねている枠について、吹き出しと帯に出した中身（_slot_key）。枠の中身が変わったら吹き出しと帯を出し直す。
var _shown_key := ""
## 次のカードまでの待ち。飛ばすときに終わらせて並べる続きへ進める。
var _wait_tween: Tween
## 窓を開くたびに増やす。閉じたあとに前の並べる続きが動かないように見る。
var _run := 0
## ぶつかるまで引く前の中身を見せ、新しい中身は _apply_deck で出す。
var _destination := -1
var _from_level := 0
var _apply_deck: Callable
var _flying: CardView
var _change: Label
var _changed_slot := -1
var _changed_id := ""
## 出している大写し。テストが見る。
var closeup: CardCloseup
var _effects: Array[Node] = []
## 引き直しもこの窓を開いたときと同じ種類にする（0149）。
var pray_plus := false
## 結果の窓の中の残りの灰（0071）。
var _window_ash := AshCount.new()
## Space の「もう一度」を受けるまでの残り秒数。見せている間は Rules.pray_again_seconds に戻す。
var _again_wait := Rules.pray_again_seconds
var _deny_tween: Tween
## 揺らす前の「もう一度」の位置。揺れの途中でまた断っても、ここへ戻す。
var _again_x := 0.0


func _ready() -> void:
	_charge_player.bus = Audio.VOLUME_BUSES["se"]
	add_child(_charge_player)
	add_child(tip)
	%ResultScroll.get_v_scroll_bar().value_changed.connect(tip.hide.unbind(1))
	_chip_button(%OkButton, "OK", "Enter")
	_chip_button(%AgainButton, "もう一度", "Space")
	%OkButton.pressed.connect(_on_ok)
	%AgainButton.pressed.connect(func() -> void:
		if not _opening and not _closing:
			again_pressed.emit(true)
	)
	# 灰が足りないときは断る音だけにするので、引けたときの押した音は Mining が鳴らす（0099 の PRAY と同じ）。
	%AgainButton.set_meta(Audio.OWN_PRESS_SOUND, true)
	%Bottom.add_child(_window_ash.setup(0, true))
	_window_ash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	%Bottom.move_child(_window_ash, %AgainButton.get_index())


func _chip_button(button: Button, title: String, key: String) -> void:
	var row := KeyChip._row(title + "[" + key + "]")
	row.add_theme_constant_override("separation", 4)
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	button.add_child(row)
	KeyChip._sink(button, row)
	var label: Label = row.get_child(0)
	label.add_theme_color_override("font_color", button.get_theme_color("font_color"))
	button.custom_minimum_size = Vector2(maxf(80, row.get_combined_minimum_size().x + 12), 26)


func open() -> void:
	var row: HBoxContainer = %AgainButton.get_child(0)
	row.get_child(0).text = "もう一度+" if pray_plus else "もう一度"
	%AgainButton.custom_minimum_size.x = maxf(80, row.get_combined_minimum_size().x + 12)
	var seconds := Rules.pray_open_seconds
	if seconds <= 0.0:
		return
	var margin: Control = $ResultLayer/Margin
	var dim: ColorRect = $ResultLayer/Dim
	var opacity := dim.color.a
	dim.color.a = 0.0
	margin.modulate.a = 0.0
	margin.scale = Vector2.ONE * 0.95
	margin.pivot_offset = size / 2.0
	margin.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	_opening = create_tween().set_parallel()
	_opening.tween_property(dim, "color:a", opacity, seconds)
	_opening.tween_property(margin, "modulate:a", 1.0, seconds)
	_opening.tween_property(margin, "scale", Vector2.ONE, seconds).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _opening.finished
	_opening = null
	margin.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED


func _process(delta: float) -> void:
	_again_wait = Rules.pray_again_seconds if is_presenting() or closeup else maxf(_again_wait - delta, 0.0)
	# 枠が縮んだり（11 枠以上）ゾーンの高さが変わったりしても、カードの上の端の内側に置き直す。
	_position_change()


## 見せている途中のクリック・Enter・Space は、カードのボタンより先に受けて残りを飛ばす。
## 大写しの間は大写しに渡す（演出を飛ばすか閉じる）。
func _input(event: InputEvent) -> void:
	if _closing:
		get_viewport().set_input_as_handled()
		return
	if not %ResultLayer.visible:
		return
	if _destination >= 0 and not _opening and event is InputEventMouseButton:
		if %AgainButton.get_global_rect().has_point(event.position) or %OkButton.get_global_rect().has_point(event.position):
			return
	if closeup:
		if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			get_viewport().set_input_as_handled()
			if _destination >= 0 and not closeup.drawn.new and not _flying:
				# SR の輪が残っていても、着地したらすぐ操作できるようにする。
				skip_presentation()
			closeup.press()
		return
	if is_presenting():
		if event.is_action_pressed("ui_accept") or (event is InputEventMouseButton and event.pressed):
			get_viewport().set_input_as_handled()
			skip_presentation()
		return
	# ドラッグ中はキーで引き直したり閉じたりしない。落とす先の枠の中身が変わってしまうため。
	if not event is InputEventMouse and get_viewport().gui_is_dragging():
		get_viewport().set_input_as_handled()
		return
	# 出し終えたら Space で「もう一度」、Enter で閉じる（0112）。Space を Mining の PRAY に渡さない。
	if event.is_action_pressed("pray") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if _again_wait <= 0.0:
			again_pressed.emit(false)
	elif event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		# ボタンの音は Audio が鳴らす（0099）。キーで閉じたときはここで鳴らす。
		Audio.play(&"menu_select")
		close_results()


func _unhandled_input(event: InputEvent) -> void:
	# 一時停止のキー（Esc）でも閉じる。
	if not _closing and %ResultLayer.visible and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		# 大写しの間は Esc で閉じない（0084）。
		if not closeup:
			# ボタンの音は Audio が鳴らす（0099）。キーで閉じたときはここで鳴らす。
			Audio.play(&"menu_select")
			close_results()


## 引いた結果を出す。窓の灰は払う前の数から、引いたあとの数へ数える。
func show_run_results(result: Dictionary, ash_before: int, ash_after: int, to_slot: int, from_level: int, again := false) -> void:
	_window_ash.show_value(ash_before)
	show_results(result, to_slot, from_level, again)
	if _opening:
		await _opening.finished
	_window_ash.count_to(ash_after)


## 窓の下の帯の上にホールド・デッキ・捨てる枠を出す（出し直す）。levels は枠のカードの Lv（ホールドと捨てる枠も）、
## held・discard はホールドと捨てる枠のカード（空きは ""）、swaps_left は現在の残り、opening_swaps は窓を開いたときの残り（0175）。
## 重ねた枠は白い枠にする。
func show_deck(deck: Array[String], levels: Dictionary, held: String, discard: String, swaps_left: int, opening_swaps: int) -> void:
	if not deck_view:
		_make_deck_row()
	if _destination >= 0:
		_apply_deck = show_deck.bind(deck, levels, held, discard, swaps_left, opening_swaps)
		if _from_level > 0:
			levels = levels.duplicate()
			levels[held if _destination == deck.size() else deck[_destination]] = _from_level
		elif _destination < deck.size():
			deck = deck.duplicate()
			deck[_destination] = ""
		else:
			discard = ""
	_swaps_left = swaps_left
	var one: Array[String] = [held]
	hold_view.show_deck(one, levels)
	deck_view.show_deck(deck, levels)
	one = [discard]
	discard_view.show_deck(one, levels)
	if _change and _id_at(_changed_slot) != _changed_id:
		_clear_change()
	_swap_count.text = "あと %d回" % swaps_left
	if swaps_left <= 0:
		_swap_count.add_theme_color_override("font_color", Hud.WARNING_COLOR)
	else:
		_swap_count.remove_theme_color_override("font_color")
	hold_view.dimmed = opening_swaps <= 0
	hold_view.queue_redraw()
	# 重ねたまま枠の中身や入れ替えの残りが変わったら、吹き出しと帯を出し直す。
	if _hovered >= 0 and _slot_key(_hovered) != _shown_key:
		_show_slot_info(_hovered)


func _make_deck_row() -> void:
	hold_view = PrayZone.new().setup("ホールド", Color("214974b8"), true)
	for i in 2:
		var line := Label.new()
		line.theme_type_variation = &"Note"
		line.add_theme_font_size_override("font_size", 12)
		line.mouse_filter = MOUSE_FILTER_IGNORE
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.size.x = hold_view.custom_minimum_size.x
		line.position.y = PrayZone.TOP + CardView.SIZE.y + 6 + i * 18
		hold_view.add_child(line)
		if i == 0:
			line.text = "入れ替え"
		else:
			_swap_count = line
	deck_view = PrayZone.new().setup("デッキ", Color("695125b8"), false)
	discard_view = PrayZone.new().setup("捨てる", Color("792d35b8"), true)
	for part: Array in [[hold_view, "Hold"], [deck_view, "Deck"], [discard_view, "Discard"]]:
		var view: PrayZone = part[0]
		view.name = part[1]
		# ボタンではないので、カードの乗った音と落とした音は自分で鳴らす（0099）。
		view.add_to_group(Audio.CARD_GROUP)
		view.gui_input.connect(_on_view_input.bind(view))
		view.mouse_exited.connect(_hover_slot.bind(-1))
		view.set_drag_forwarding(_drag_from.bind(view), _can_drop.bind(view), _drop.bind(view))
		%Slots.add_child(view)
	%Slots.show()


func _set_presenting(active: bool) -> void:
	%Slots.modulate = Color(0.2, 0.2, 0.2) if active else Color.WHITE
	%Slots.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if active else Control.MOUSE_BEHAVIOR_INHERITED
	%ResultScroll.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED if active else Control.MOUSE_BEHAVIOR_INHERITED


func _on_view_input(event: InputEvent, view: PrayZone) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_press_position = event.position
	elif event is InputEventMouseMotion:
		_hover_slot(_slot_in(view, event.position))


## view の中の local の位置にある枠の番号（moved と同じ数え方）。枠の外なら -1。
func _slot_in(view: PrayZone, local: Vector2) -> int:
	if view != deck_view and Rect2(Vector2.ZERO, view.size).has_point(local):
		return _base(view)
	var i := view.slot_at(local)
	return -1 if i < 0 else _base(view) + i


func _base(view: PrayZone) -> int:
	if view == deck_view:
		return 0
	return deck_view.deck.size() + (0 if view == hold_view else 1)


func _view_of(slot: int) -> PrayZone:
	if slot < deck_view.deck.size():
		return deck_view
	return hold_view if slot == deck_view.deck.size() else discard_view


func _id_at(slot: int) -> String:
	if slot < 0:
		return ""
	var view := _view_of(slot)
	return view.id_at(slot - _base(view))


## その枠の真ん中（画面の座標）。テストが本物のマウスを動かす先。
func slot_center(slot: int) -> Vector2:
	var view := _view_of(slot)
	return view.get_global_transform_with_canvas() * view.slot_rect(slot - _base(view)).get_center()


## 重ねた枠を白い枠にし、入っているカードの吹き出しを出す。
func _hover_slot(slot: int) -> void:
	if is_queued_for_deletion() or slot == _hovered:
		return
	_hovered = slot
	for view: PrayZone in [hold_view, deck_view, discard_view]:
		view.hovered = slot - _base(view) if slot >= 0 and _view_of(slot) == view else -1
		view.queue_redraw()
	if _id_at(slot) != "":
		Audio.hover(deck_view)
	_show_slot_info(slot)


## 重ねた枠・吹き出し・帯を消す（開いた・出し直した・閉じた・大写し・引いたカードに重ねた）。
func _reset_hover() -> void:
	_warning = false
	if _hovered >= 0:
		_hover_slot(-1)
	else:
		_show_slot_info(-1)


## 重ねた枠の吹き出しと帯。カードの入った枠は吹き出し、ホールドと捨てる枠は帯に説明を出す。断った知らせは背景に出ても残す。
func _show_slot_info(slot: int) -> void:
	tip.hide()
	_shown_key = ""
	if slot < 0 and _warning:
		return
	_warning = false
	var hint := (_destination >= 0 or deck_view != null) and (slot < 0 or slot < deck_view.deck.size())
	%InfoEffect.remove_theme_font_size_override("font_size")
	%InfoEffect.text = "カードはドラッグで動かせる" if hint else ""
	%InfoEffect.modulate.a = 0.6 if hint else 1.0
	if slot < 0 or closeup:
		return
	_shown_key = _slot_key(slot)
	var id := _id_at(slot)
	if id != "" and not _dragging:
		var view := _view_of(slot)
		var rect := view.get_global_transform() * view.slot_rect(slot - _base(view))
		tip.show_card(id, int(deck_view.levels.get(id, 1)), rect)
	if slot == deck_view.deck.size():
		_show_hold_info()
	elif slot > deck_view.deck.size():
		%InfoEffect.text = "捨てる枠：ここに残したカードは、窓を閉じるか「もう一度」で捨てる"


## 吹き出しと帯に出す中身が変わったかを見るための、枠のカード・Lv・入れ替えを使い切ったか。
func _slot_key(slot: int) -> String:
	var id := _id_at(slot)
	return "%s|%d|%s" % [id, int(deck_view.levels.get(id, 0)), _swaps_left <= 0]


## ホールドの枠に重ねたときの帯。効かないことと、入れ替えを使い切ったことを出す（#195）。
func _show_hold_info() -> void:
	%InfoEffect.modulate.a = 1.0
	var effect := "デッキに入れずに1枚取っておける。デッキのカードとの入れ替えは1フェーズに%d回" % Rules.hold_swaps
	# この窓で使って 0 回になったときは暗くしないが、使い切ったことは帯で伝える（0175）。
	if _swaps_left <= 0:
		%InfoEffect.add_theme_font_size_override("font_size", 10)
		effect = "このフェーズはもう入れ替えた。" + effect
	%InfoEffect.text = "ホールド：" + effect


## 入れ替えを使い切ったので、落としたカードを元の枠に戻した（Mining が呼ぶ）。帯で知らせ、低い音で断る。
func refuse_swap() -> void:
	Audio.play(&"menu_select", 0.7)
	_warning = true
	_show_hold_info()
	if _swap_shake and _swap_shake.is_valid():
		_swap_shake.kill()
	_swap_count.position.x = 0.0
	_swap_shake = _swap_count.create_tween()
	for offset: float in [Hud.DENY_SHAKE, -Hud.DENY_SHAKE, Hud.DENY_SHAKE / 2.0, 0.0]:
		_swap_shake.tween_property(_swap_count, "position:x", offset, 0.05)


## ドラッグが終わったら、マウスの下の枠に合わせて吹き出しと帯を出し直す。
func _notification(what: int) -> void:
	if what != NOTIFICATION_DRAG_END or not _dragging:
		return
	_dragging = false
	_source_view.lifted = -1
	_source_view = null
	drag_preview = null
	if not %ResultLayer.visible or closeup:
		return
	# 落とした先の枠に重ね直すと帯を出し直すので、断った知らせはあとで戻す。
	var warned := _warning
	var slot := -1
	for view: PrayZone in [hold_view, deck_view, discard_view]:
		slot = _slot_in(view, view.get_local_mouse_position())
		if slot >= 0:
			break
	if slot == _hovered:
		_show_slot_info(slot)
	else:
		_hover_slot(slot)
	if warned:
		_warning = true
		_show_hold_info()


## ドラッグで動かす: カードの入った枠から始め、ほかの枠に落とす。
func _drag_from(at: Vector2, view: PrayZone) -> Variant:
	if _destination >= 0 or _opening or _closing:
		return null
	# ドラッグ開始までに隣の枠へ動いても、押した位置を使う。
	if get_viewport().gui_is_dragging():
		at = _press_position
	var slot := _slot_in(view, at)
	if view.slot_at(at) < 0 or _id_at(slot) == "":
		return null
	# テストはドラッグの外から呼ぶ。
	if get_viewport().gui_is_dragging():
		_dragging = true
		tip.hide()
		_source_view = view
		view.lifted = view.slot_at(at)
		var rect := view.slot_rect(view.lifted)
		var id := _id_at(slot)
		var card := CardView.new().setup(Cards.find(id), view.levels.get(id, 1))
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.position = (rect.position - at) * CardView.SIZE / rect.size
		card.modulate.a = 0.8
		drag_preview = Control.new()
		# preview は画面の一番上の層に置かれ、z_index 2 の結果の窓の下に隠れるので、いちばん手前に出す。
		drag_preview.z_index = RenderingServer.CANVAS_ITEM_Z_MAX
		drag_preview.add_child(card)
		view.set_drag_preview(drag_preview)
	return {"slot": slot}


func _can_drop(at: Vector2, data: Variant, view: PrayZone) -> bool:
	var slot := _slot_in(view, at)
	return _destination < 0 and not _opening and not _closing and data is Dictionary and data.has("slot") and slot >= 0 and slot != data.slot


func _drop(at: Vector2, data: Variant, view: PrayZone) -> void:
	if _opening or _closing:
		return
	Audio.play(&"card_select")
	moved.emit(data.slot, _slot_in(view, at))


func _on_ok() -> void:
	close_results()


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


func show_results(result: Dictionary, to_slot := -1, from_level := 0, again := false) -> void:
	# 開く演出の間は出し直すものがないので、開く演出を終わらせないよう番号だけ進める（0144）。
	if _opening:
		_run += 1
	else:
		_cancel_result()
	%ResultScroll.show()
	_set_presenting(to_slot >= 0)
	_destination = to_slot
	_from_level = from_level
	_again_wait = Rules.pray_again_seconds
	for child in %Results.get_children():
		child.hide()
		child.queue_free()
	_reset_hover()
	var draws: Array[Dictionary] = result.draws
	_show_tiles(draws, again)
	%ResultLayer.show()


func close_results() -> void:
	if _closing:
		return
	_cancel_result()
	_reset_hover()
	closing.emit()
	var seconds := Rules.pray_close_seconds
	if seconds > 0.0:
		$ResultLayer/Margin.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
		_closing = create_tween().set_parallel()
		_closing.tween_property($ResultLayer/Dim, "color:a", 0.0, seconds)
		_closing.tween_property($ResultLayer/Margin, "modulate:a", 0.0, seconds)
		await _closing.finished
	%ResultLayer.hide()
	for child in %Results.get_children():
		child.hide()
		child.queue_free()
	closed.emit()


func _show_tiles(draws: Array[Dictionary], again := false) -> void:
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
		if _destination >= 0:
			tile.hide()
		slots.append(slot)
		tiles.append(tile)
	_present_tiles(slots, tiles, draws, again)


func _charge(slot: Control, again: bool) -> void:
	_back = TextureRect.new()
	_back.texture = preload("res://images/cards/back.png")
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.pivot_offset = CardView.SIZE / 2.0
	slot.add_child(_back)
	_charge_player.stream = Audio._streams[&"pray_charge"]
	_charge_player.pitch_scale = 2.0 if again else 1.0
	_charge_player.play()
	var seconds := CHARGE_SECONDS / _charge_player.pitch_scale
	var steps := roundi(seconds * 30)
	_wait_tween = create_tween()
	for i in steps:
		var offset := (3.0 if i % 2 == 0 else -3.0) * (i + 1) / steps
		_wait_tween.tween_property(_back, "position:x", offset, seconds / steps)
	await _wait_tween.finished
	_wait_tween = null
	_charge_player.stop()
	if _back:
		_back.position.x = 0.0


func _remove_back() -> void:
	if _back:
		_back.hide()
		_back.queue_free()
		_back = null


## ランの1枚はめくり、行き先のないカードは順に弾ませて出す。SSR は前ぶれを光らせてから出し、あとのカードは光が終わるまで待つ（0063）。
## ランは毎回大写しから枠へ飛ばす。行き先がないときは初めてのカードだけ大写しにする。
func _present_tiles(slots: Array[Control], tiles: Array[CardView], draws: Array[Dictionary], again: bool) -> void:
	var run := _run
	_sequence = true
	if _opening:
		await _opening.finished
		if run != _run:
			return
	for i in draws.size():
		var draw := draws[i]
		var ssr: bool = draw.rarity == "SSR"
		var flip := _destination >= 0
		# 開く途中に飛ばしたら溜めない。溜めると裏が枠に残る（PR #247 のレビュー）。
		if flip and _sequence:
			await _charge(slots[i], again)
			if run != _run:
				return
		if _sequence and ssr:
			_glow(slots[i])
			await _wait(SSR_GLOW_SECONDS)
			if run != _run:
				return
		if _sequence and flip:
			_wait_tween = create_tween()
			_wait_tween.tween_property(_back, "scale:x", 0.0, FOLD_SECONDS)
			await _wait_tween.finished
			_wait_tween = null
			if run != _run:
				return
			_remove_back()
		if _sequence:
			_pop(slots[i], tiles[i], draw, flip)
		var delay := OPEN_SECONDS if flip else (POP_SECONDS if _is_new(draw) else TILE_DELAY)
		await _wait(BURST_SECONDS if ssr else delay)
		if run != _run:
			return
		if _is_new(draw) or (flip and _sequence):
			await _show_closeup(draw, tiles[i])
			if run != _run:
				return
	if _destination >= 0:
		tiles[0].hide()
		tiles[0].queue_free()
		_flying = null
		%ResultScroll.hide()
		_set_presenting(false)
		_land(draws[0])
	_sequence = false


func _slot_position(slot: int) -> Vector2:
	return %ResultLayer.get_global_transform_with_canvas().affine_inverse() * slot_center(slot)


func _land(draw: Dictionary) -> void:
	var slot := _destination
	_restore_deck()
	var view := _view_of(slot)
	view.impact(slot - _base(view))
	Audio.play(&"card_select", 1.3)
	_again_wait = Rules.pray_again_seconds
	if _from_level == 0:
		return
	_changed_slot = slot
	_changed_id = draw.id
	_change = Label.new()
	_change.text = Cards.level_text(draw.id, _from_level) + "→" + Cards.level_text(draw.id, draw.level)
	_change.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_change.add_theme_font_size_override("font_size", 12)
	_change.add_theme_color_override("font_color", TAG_COLOR)
	_change.add_theme_color_override("font_outline_color", Color.BLACK)
	_change.add_theme_constant_override("outline_size", 3)
	_change.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	%ResultLayer.add_child(_change)
	_change.reset_size()
	_position_change()
	_position_change.call_deferred()


func _position_change() -> void:
	if _change:
		var center := _slot_position(_changed_slot)
		var rect := _target_rect(_changed_slot)
		var fit := minf(1.0, rect.size.x / CardView.SIZE.x)
		_change.scale = Vector2.ONE * fit
		var width := _change.size.x * fit
		_change.position = Vector2(clampf(center.x - width / 2, 0, %ResultLayer.size.x - width),
			center.y - rect.size.y / 2 + 2 * fit)


func _clear_change() -> void:
	if _change:
		_change.hide()
		_change.queue_free()
		_change = null


func _restore_deck() -> void:
	_destination = -1
	if _apply_deck.is_valid():
		_apply_deck.call()
		_apply_deck = Callable()


func _cancel_result() -> void:
	_run += 1
	skip_presentation()
	if closeup and _destination >= 0:
		closeup.cancel()
		closeup = null
		_flying = null
	_clear_change()
	_restore_deck()
	if deck_view:
		for view: PrayZone in [deck_view, hold_view, discard_view]:
			view.clear_impact()


func _pop(slot: Control, tile: CardView, draw: Dictionary, flip: bool) -> void:
	Audio.play(StringName("rarity_" + draw.rarity))
	if draw.rarity == "SR" or draw.rarity == "SSR":
		_burst(slot, draw.rarity)
	var tween := tile.create_tween()
	_presenting.append(tween)
	if flip:
		tile.scale = Vector2(0, 1)
		tile.modulate.a = 1.0
		tile.show()
		tween.tween_property(tile, "scale:x", 1.0, OPEN_SECONDS)
		return
	tween.tween_property(tile, "scale", Vector2.ONE, POP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(tile, "modulate:a", 1.0, POP_SECONDS * 0.5)


func _target_rect(slot: int) -> Rect2:
	var view := _view_of(slot)
	var extent := view.slot_rect(slot - _base(view)).size
	return Rect2(_slot_position(slot) - extent / 2, extent)


func _start_flight() -> void:
	_flying = closeup.card
	# 開く途中で飛ばした場合も、配置が決まった時点の座標を使う。
	closeup._target = _target_rect(_destination)
	closeup._flight.tween_property(%Slots, "modulate", Color.WHITE, CardCloseup.FLIGHT_SECONDS)


func _show_closeup(draw: Dictionary, from: Control) -> void:
	_reset_hover()
	if _destination >= 0:
		closeup = CardCloseup.new().setup(draw, from, _target_rect(_destination), _from_level)
		closeup.flying.connect(_start_flight)
	else:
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
	_wait_tween = null


func _is_new(draw: Dictionary) -> bool:
	return draw.new


func is_presenting() -> bool:
	return _opening != null or _sequence or _presenting.any(func(tween: Tween) -> bool: return tween.is_valid() and tween.is_running())


## 残りの見せ方を飛ばして、全部のカードをすぐ出す。初めてのカードの大写しは、このあと1枚ずつ出す。
func skip_presentation() -> void:
	_sequence = false
	_charge_player.stop()
	_remove_back()
	for tween in _presenting:
		if tween.is_valid():
			tween.kill()
	_presenting.clear()
	for effect in _effects:
		if is_instance_valid(effect):
			effect.hide()
			effect.queue_free()
	_effects.clear()
	$ResultLayer/Margin.position = Vector2.ZERO
	for tile in %Results.find_children("*", "CardView", true, false):
		if not tile.is_queued_for_deletion() and not closeup:
			tile.show()
		tile.scale = Vector2.ONE
		tile.modulate.a = 1.0
	# カードを出し終えてから並べる続きへ進める（大写しが持ち上げるカードを隠したままにするため）。
	if _opening:
		_opening.custom_step(3600.0)
	if _wait_tween and _wait_tween.is_valid():
		_wait_tween.custom_step(3600.0)


## SSR の前ぶれ: めくる前のカードの場所で光が脈打つ。
func _glow(slot: Control) -> void:
	var glow := PrayBurst.new().setup(PrayBurst.Mode.GLOW, RARITY_COLORS["SSR"], "SSR")
	_add_effect(glow, slot, SSR_GLOW_SECONDS)


## 出た瞬間の光。SSR は光線と強いフラッシュと揺れ、SR は光線と輪と小さなフラッシュ。
func _burst(slot: Control, rarity: String) -> void:
	var ssr := rarity == "SSR"
	_add_effect(PrayBurst.new().setup(PrayBurst.Mode.BURST, RARITY_COLORS[rarity], rarity), slot, BURST_SECONDS)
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
	# 静止したマウスの下に来ただけでは出さない。
	tile.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseMotion and tile.modulate.a > 0.0 and not closeup and not _dragging and _destination < 0:
			_reset_hover()
			tip.show_card(draw.id, draw.level, tile.get_global_rect())
	)
	tile.mouse_exited.connect(tip.hide)
	if _is_new(draw):
		tile.add_child(_new_badge())
	return tile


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
