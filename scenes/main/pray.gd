class_name Pray
extends Control
## PRAY（カードガチャ）。回数ごとのボタンで灰を払って引き、結果を出す。10枚まではタイル、それより多いとカードごとのまとめ。

signal back_pressed
signal zukan_pressed

const RARITY_COLORS: Dictionary[String, Color] = {
	"N": Color("a7b0bb"), "R": Color("4aa8ff"), "SR": Color("b878ff"), "SSR": Color("ffc53d"),
}
const TILE_LIMIT := 10
const TILE_SIZE := Vector2(108, 52)
const TILE_DELAY := 0.09
const POP_SECONDS := 0.45
const TILE_BACKGROUND := Color("1b1620")
## 「NEW」「UP」「灰+n」の色（試作の --hot）。
const TAG_COLOR := Color("ffe27a")

var _rng := RandomNumberGenerator.new()
var _buttons: Dictionary[int, Button] = {}
## 持っている灰（0071）。引くと前の数から数える。
var _ash := AshCount.new()


func _ready() -> void:
	# 図鑑から戻ったときは、鳴っているガチャの曲を続ける（0060）。
	Audio.play_pray_music()
	_rng.randomize()
	%BackButton.pressed.connect(_on_back)
	%ZukanButton.pressed.connect(_on_zukan)
	%Header.add_child(_ash.setup(MetaProgress.ash, true))
	for count in Gacha.PULL_COUNTS:
		var button := _pull_button("1回" if count == 1 else "%d連" % count, Gacha.cost(count))
		button.pressed.connect(_on_pull.bind(count))
		%Pulls.add_child(button)
		_buttons[count] = button
	%NoteLabel.text = "%s　%d枚ごとに R 以上1枚確定\n同じカードは重ねがけ（上限Lv%d。超えた分は灰に戻る）" % [
		_rates_text(), Gacha.GUARANTEE_EVERY, Cards.MAX_LEVEL,
	]
	_refresh()
	_buttons[Gacha.PULL_COUNTS[0]].grab_focus()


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


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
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
	_ash.count_to(MetaProgress.ash)
	for count in _buttons:
		var button := _buttons[count]
		button.disabled = MetaProgress.ash < Gacha.cost(count)
		# 文字と値段は子に並べているので、押せないときの文字の色が効かない。子ごと薄くする。
		button.get_child(0).modulate.a = 0.4 if button.disabled else 1.0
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
	if draws.size() <= TILE_LIMIT:
		_show_tiles(draws)
	else:
		_show_summary(before, draws, result.refund)
	_refresh()


func _show_tiles(draws: Array[Dictionary]) -> void:
	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	%Results.add_child(grid)
	for i in draws.size():
		var draw := draws[i]
		# GridContainer は子の scale を戻すので、枠だけを置いて中のタイルを弾ませる。
		var slot := Control.new()
		slot.custom_minimum_size = TILE_SIZE
		grid.add_child(slot)
		var tile := _tile(draw)
		slot.add_child(tile)
		tile.size = TILE_SIZE
		tile.pivot_offset = TILE_SIZE / 2.0
		tile.scale = Vector2(0.3, 0.3)
		tile.modulate.a = 0.0
		var tween := tile.create_tween()
		tween.tween_interval(i * TILE_DELAY)
		tween.tween_callback(Audio.play.bind(StringName("rarity_" + draw.rarity)))
		tween.tween_property(tile, "scale", Vector2.ONE, POP_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(tile, "modulate:a", 1.0, POP_SECONDS * 0.5)


func _tile(draw: Dictionary) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.custom_minimum_size = TILE_SIZE
	var style := StyleBoxFlat.new()
	style.bg_color = TILE_BACKGROUND
	style.border_color = RARITY_COLORS[draw.rarity]
	style.set_border_width_all(2)
	style.set_content_margin_all(4)
	tile.add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	tile.add_child(column)
	var top := HBoxContainer.new()
	column.add_child(top)
	var name_label := Label.new()
	name_label.text = Cards.find(draw.id).name
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 長い名前と「灰+20」が並んでもタイルからはみ出さないように詰める。
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.add_theme_font_size_override("font_size", 12)
	top.add_child(name_label)
	var tag_label := Label.new()
	tag_label.text = "灰+%d" % draw.refund if draw.refund > 0 else ("NEW" if draw.new else "UP")
	tag_label.add_theme_font_size_override("font_size", 10)
	tag_label.add_theme_color_override("font_color", TAG_COLOR)
	top.add_child(tag_label)
	var level_label := Label.new()
	var level := "MAX" if draw.level >= Cards.MAX_LEVEL else "Lv.%d" % draw.level
	level_label.text = "%s %s" % [draw.rarity, level]
	level_label.add_theme_font_size_override("font_size", 12)
	level_label.add_theme_color_override("font_color", RARITY_COLORS[draw.rarity])
	column.add_child(level_label)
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
