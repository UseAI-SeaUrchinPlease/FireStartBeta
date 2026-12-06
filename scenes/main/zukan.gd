class_name Zukan
extends Control
## カード図鑑。カードの絵（CardView）を並べ、押すと小窓でレベルごとの効果を出す（0040・0061）。
## 持っていないカードは影絵と「？？？」、持っているカードも今のレベルより先の効果は「？？？」。

signal back_pressed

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


func _tile(card: Dictionary, lv: int) -> CardView:
	var tile := CardView.new().setup(card, lv)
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
