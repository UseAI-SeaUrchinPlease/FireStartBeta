class_name Zukan
extends Control
## カード図鑑。カードの絵（CardView）を並べ、押すと小窓でレベルごとの効果を出す（0040・0061）。
## 見つけていないカードは影絵と「？？？」、見つけたカードはランで届いた最高 Lv を出し、それより先の効果は「？？？」（#153）。
## レア度ごとに見出し（レア度の色と「見つけた数/枚数」）を置き、その下にカードを並べる（0064）。
## 見つけたカードに重ねると、届いた最高 Lv の吹き出しを出す（0103）。見つけていないカードは出さない。

signal back_pressed

const COLUMNS := 7

var _detail_open := false
## カードの吹き出し（0103）。テストが見る。
var tip := CardTip.new()


func _ready() -> void:
	%BackButton.pressed.connect(_on_back)
	%CloseButton.pressed.connect(_close_detail)
	%Dim.gui_input.connect(_on_dim_input)
	add_child(tip)
	# スクロールではマウスが出たことにならないので、動いたら吹き出しを消す（重ね直せばまた出る）。
	($Margin/Column/Scroll as ScrollContainer).get_v_scroll_bar().value_changed.connect(func(_value: float) -> void: tip.hide())
	var found := 0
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
		var discovered := 0
		for card in cards:
			var lv := Cards.level(MetaProgress.book, card.id)
			discovered += 1 if lv > 0 else 0
			var tile := _tile(card, lv)
			grid.add_child(tile)
		heading.text = "%s　%d/%d" % [rarity, discovered, cards.size()]
		found += discovered
	%CountLabel.text = "発見 %d/%d" % [found, Cards.ALL.size()]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		# ボタンの音は Audio が鳴らす（0099）。キーと幕のクリックで閉じたときはここで鳴らす。
		Audio.play(&"menu_select")
		if _detail_open:
			_close_detail()
		else:
			_on_back()


func _tile(card: Dictionary, lv: int) -> CardView:
	var tile := CardView.new().setup(card, lv)
	tile.mouse_entered.connect(tile.shine)
	tile.pressed.connect(_open_detail.bind(card, lv))
	if lv > 0:
		tile.mouse_entered.connect(func() -> void: tip.show_card(card.id, lv, tile.get_global_rect()))
		tile.mouse_exited.connect(tip.hide)
	return tile


func _open_detail(card: Dictionary, lv: int) -> void:
	tip.hide()
	%DetailLabel.text = Cards.rich_text("\n".join(Cards.book_lines(card, lv)), CardTip.ICON_SIZE)
	%Detail.show()
	_detail_open = true


func _close_detail() -> void:
	%Detail.hide()
	_detail_open = false


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		Audio.play(&"menu_select")
		_close_detail()


func _on_back() -> void:
	back_pressed.emit()
