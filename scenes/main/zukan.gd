class_name Zukan
extends Control
## カード図鑑。カード名だけのタイルを並べ、押すと小窓でレベルごとの効果を出す。
## 持っていないカードは「？？？」、持っているカードも今のレベルより先の効果は「？？？」。

signal back_pressed

const TILE_SIZE := Vector2(108, 40)
const TILE_BACKGROUND := Color("1b1620")

var _detail_open := false
var _opened_from: Button


func _ready() -> void:
	%BackButton.pressed.connect(_on_back)
	%CloseButton.pressed.connect(_close_detail)
	%Dim.gui_input.connect(_on_dim_input)
	# 小窓が開いている間、キーボードの選択が後ろの一覧へ抜けないようにする。
	var close_path := ^"."
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		%CloseButton.set_focus_neighbor(side, close_path)
	%CloseButton.focus_next = close_path
	%CloseButton.focus_previous = close_path
	var owned := 0
	var first: Button = null
	for rarity in Gacha.RARITY_ORDER:
		for card in Cards.ALL:
			if card.rarity != rarity:
				continue
			var lv := Cards.level(MetaProgress.cards, card.id)
			owned += 1 if lv > 0 else 0
			var tile := _tile(card, lv)
			%Grid.add_child(tile)
			if first == null:
				first = tile
	%CountLabel.text = "所持 %d/%d" % [owned, Cards.ALL.size()]
	first.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _detail_open:
			_close_detail()
		else:
			_on_back()


func _tile(card: Dictionary, lv: int) -> Button:
	var tile := Button.new()
	tile.custom_minimum_size = TILE_SIZE
	tile.text = card.name if lv > 0 else Cards.HIDDEN
	tile.clip_text = true
	tile.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tile.add_theme_font_size_override("font_size", 12)
	var color: Color = Pray.RARITY_COLORS[card.rarity]
	if lv <= 0:
		color = color.darkened(0.55)
		tile.add_theme_color_override("font_color", Color(1, 1, 1, 0.45))
	for state in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = TILE_BACKGROUND.lightened(0.12) if state == "hover" or state == "pressed" else TILE_BACKGROUND
		style.border_color = Color.WHITE if state == "focus" else color
		style.set_border_width_all(2)
		style.draw_center = state != "focus"
		tile.add_theme_stylebox_override(state, style)
	tile.pressed.connect(func() -> void:
		_opened_from = tile
		_open_detail(card, lv))
	return tile


func _open_detail(card: Dictionary, lv: int) -> void:
	Audio.play(&"menu_select")
	%DetailLabel.text = "\n".join(Cards.book_lines(card, lv))
	%Detail.show()
	_detail_open = true
	%CloseButton.grab_focus()


func _close_detail() -> void:
	Audio.play(&"menu_select")
	%Detail.hide()
	_detail_open = false
	if _opened_from:
		_opened_from.grab_focus()


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_close_detail()


func _on_back() -> void:
	Audio.play(&"menu_select")
	back_pressed.emit()
