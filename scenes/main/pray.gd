class_name Pray
extends Control
## PRAY（カードガチャ）。回数ごとのボタンで灰を払って引き、結果を画面いっぱいの窓に出す（0061）。
## 10枚まではカードの絵、それより多いとカードごとのまとめ。OK か Esc で窓を閉じる。

signal back_pressed
signal zukan_pressed

const RARITY_COLORS: Dictionary[String, Color] = {
	"N": Color("a7b0bb"), "R": Color("4aa8ff"), "SR": Color("b878ff"), "SSR": Color("ffc53d"),
}
const TILE_LIMIT := 10
const TILE_DELAY := 0.09
const POP_SECONDS := 0.45
## 「NEW」「UP」「灰+n」の色（試作の --hot）。
const TAG_COLOR := Color("ffe27a")

var _rng := RandomNumberGenerator.new()
var _buttons: Dictionary[int, Button] = {}
var _pulled_with := 1


func _ready() -> void:
	# 図鑑から戻ったときは、鳴っているガチャの曲を続ける（0060）。
	Audio.play_pray_music()
	_rng.randomize()
	%BackButton.pressed.connect(_on_back)
	%ZukanButton.pressed.connect(_on_zukan)
	%OkButton.pressed.connect(close_results)
	for count in Gacha.PULL_COUNTS:
		var button := Button.new()
		button.text = "%s　灰×%d" % ["1回" if count == 1 else "%d連" % count, Gacha.cost(count)]
		button.custom_minimum_size = Vector2(140, 0)
		button.pressed.connect(_on_pull.bind(count))
		%Pulls.add_child(button)
		_buttons[count] = button
	%NoteLabel.text = "%s　%d枚ごとに R 以上1枚確定\n同じカードは重ねがけ（上限Lv%d。超えた分は灰に戻る）" % [
		_rates_text(), Gacha.GUARANTEE_EVERY, Cards.MAX_LEVEL,
	]
	_refresh()
	_buttons[Gacha.PULL_COUNTS[0]].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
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
	%AshLabel.text = "灰 %d" % MetaProgress.ash
	for count in _buttons:
		_buttons[count].disabled = MetaProgress.ash < Gacha.cost(count)
	var focused := get_viewport().gui_get_focus_owner()
	if focused is Button and focused.disabled:
		%BackButton.grab_focus()


func _on_pull(count: int) -> void:
	var before := MetaProgress.cards.duplicate()
	var result := MetaProgress.pray(count, _rng)
	if result.is_empty():
		return
	for child in %Results.get_children():
		child.queue_free()
	var draws: Array[Dictionary] = result.draws
	var first: Control = %OkButton
	if draws.size() <= TILE_LIMIT:
		first = _show_tiles(draws)
	else:
		_show_summary(before, draws, result.refund)
	_refresh()
	_pulled_with = count
	# 後ろの画面を隠して、キーボードの選択が窓の外へ抜けないようにする。
	$Margin.hide()
	%ResultLayer.show()
	first.grab_focus()


## 結果の窓を閉じて、いつもの PRAY 画面に戻す。
func close_results() -> void:
	Audio.play(&"menu_select")
	%ResultLayer.hide()
	$Margin.show()
	for child in %Results.get_children():
		child.queue_free()
	var button: Button = _buttons.get(_pulled_with)
	(button if button and not button.disabled else %BackButton).grab_focus()


func _show_tiles(draws: Array[Dictionary]) -> CardView:
	var grid := GridContainer.new()
	grid.columns = mini(draws.size(), 5)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	%Results.add_child(grid)
	var first: CardView = null
	for i in draws.size():
		var draw := draws[i]
		# GridContainer は子の scale を戻すので、枠だけを置いて中のタイルを弾ませる。
		var slot := Control.new()
		slot.custom_minimum_size = CardView.SIZE
		grid.add_child(slot)
		var tile := _tile(draw)
		slot.add_child(tile)
		if first == null:
			first = tile
		tile.pivot_offset = CardView.SIZE / 2.0
		tile.scale = Vector2(0.3, 0.3)
		tile.modulate.a = 0.0
		var tween := tile.create_tween()
		tween.tween_interval(i * TILE_DELAY)
		tween.tween_callback(Audio.play.bind(StringName("rarity_" + draw.rarity)))
		tween.tween_property(tile, "scale", Vector2.ONE, POP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(tile, "modulate:a", 1.0, POP_SECONDS * 0.5)
	return first


func _tile(draw: Dictionary) -> CardView:
	var tile := CardView.new().setup(Cards.find(draw.id), draw.level)
	var tag := Label.new()
	tag.text = "灰+%d" % draw.refund if draw.refund > 0 else ("NEW" if draw.new else "UP")
	tag.add_theme_font_size_override("font_size", 10)
	tag.add_theme_color_override("font_color", TAG_COLOR)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.position = Vector2(CardView.TEXT_RECT.position.x, CardView.TEXT_RECT.end.y - 28)
	tag.size = Vector2(CardView.TEXT_RECT.size.x, 0)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(tag)
	return tile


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
		label.add_theme_font_size_override("font_size", 12)
		label.add_theme_color_override("font_color", RARITY_COLORS[row.rarity])
		%Results.add_child(label)
	Audio.play(StringName("rarity_" + rows[0].rarity))


func _on_zukan() -> void:
	Audio.play(&"menu_select")
	zukan_pressed.emit()


func _on_back() -> void:
	Audio.play(&"menu_select")
	back_pressed.emit()
