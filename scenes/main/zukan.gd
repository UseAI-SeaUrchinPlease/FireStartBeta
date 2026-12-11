class_name Zukan
extends Control
## カード図鑑。カードの絵（CardView）を並べ、押すと小窓でレベルごとの効果を出す（0040・0061）。
## 持っていないカードは影絵と「？？？」、持っているカードも今のレベルより先の効果は「？？？」。
## レア度ごとに見出し（レア度の色と「持っている数/枚数」）を置き、その下にカードを並べる（0064）。

signal back_pressed

const COLUMNS := 7

var _detail_open := false


func _ready() -> void:
	%BackButton.pressed.connect(_on_back)
	%CloseButton.pressed.connect(_close_detail)
	%Dim.gui_input.connect(_on_dim_input)
	var owned := 0
	for rarity in Gacha.RARITY_ORDER:
		var cards := Cards.ALL.filter(func(card: Dictionary) -> bool: return card.rarity == rarity)
		if cards.is_empty():
			continue
		var heading := Label.new()
		heading.add_theme_color_override("font_color", Pray.RARITY_COLORS[rarity])
		%Sections.add_child(heading)
		var grid := GridContainer.new()
		grid.columns = COLUMNS
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 6)
		%Sections.add_child(grid)
		var held := 0
		for card in cards:
			var lv := Cards.level(MetaProgress.cards, card.id)
			held += 1 if lv > 0 else 0
			var tile := _tile(card, lv)
			grid.add_child(tile)
		heading.text = "%s　%d/%d" % [rarity, held, cards.size()]
		owned += held
	%CountLabel.text = "所持 %d/%d" % [owned, Cards.ALL.size()]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _detail_open:
			_close_detail()
		else:
			_on_back()


func _tile(card: Dictionary, lv: int) -> CardView:
	var tile := CardView.new().setup(card, lv)
	tile.pressed.connect(_open_detail.bind(card, lv))
	return tile


func _open_detail(card: Dictionary, lv: int) -> void:
	Audio.play(&"menu_select")
	%DetailLabel.text = "\n".join(Cards.book_lines(card, lv))
	%Detail.show()
	_detail_open = true


func _close_detail() -> void:
	Audio.play(&"menu_select")
	%Detail.hide()
	_detail_open = false


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_close_detail()


func _on_back() -> void:
	Audio.play(&"menu_select")
	back_pressed.emit()
