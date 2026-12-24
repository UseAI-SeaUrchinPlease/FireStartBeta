class_name PrayZone
extends DeckView
## 窓だけカード全体を置く。光と弾みの時間は DeckView と共通。

const TOP := 20.0
const ACROSS := 5
var panel_color: Color
var _cards: Dictionary[int, CardView] = {}
var _overlay := Control.new()
var _left := 4.0


func setup(title: String, color: Color, single: bool) -> PrayZone:
	panel_color = color
	custom_minimum_size.x = 96 if single else 424
	if single:
		_left = 8
	else:
		size_flags_horizontal = SIZE_EXPAND_FILL
	var heading := Label.new()
	heading.text = title
	heading.theme_type_variation = &"Note"
	heading.position = Vector2(_left, 1)
	heading.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(heading)
	_overlay.mouse_filter = MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	return self


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP


func show_deck(new_deck: Array[String], cards: Dictionary, _hold := "") -> void:
	deck = new_deck.duplicate()
	levels = cards.duplicate()
	_glow.resize(deck.size())
	for card: CardView in _cards.values():
		card.hide()
		card.queue_free()
	_cards.clear()
	for i in deck.size():
		if deck[i] == "":
			continue
		var card := CardView.new().setup(Cards.find(deck[i]), levels.get(deck[i], 1))
		card.mouse_filter = MOUSE_FILTER_IGNORE
		card.pivot_offset = CardView.SIZE / 2
		_cards[i] = card
		add_child(card)
	move_child(_overlay, -1)
	queue_redraw()


func slot_rect(i: int) -> Rect2:
	var rows := ceili(float(deck.size()) / ACROSS)
	# shortcut: 数値設定で11枠以上にしたときだけ、全段を収めるため縮める。
	var factor := 1.0
	if rows > 2 and size.y > TOP:
		factor = clampf((size.y - TOP) / (rows * (CardView.SIZE.y + GAP)), 0.0, 1.0)
	var step := (CardView.SIZE + Vector2.ONE * GAP) * factor
	return Rect2(Vector2(_left, TOP) + Vector2(i % ACROSS, i / ACROSS) * step, CardView.SIZE * factor)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), panel_color)
	for i in deck.size():
		var rect := slot_rect(i)
		if not _cards.has(i):
			_dashed_rect(rect.grow(-LINE / 2))
			continue
		var card := _cards[i]
		card.position = rect.get_center() - card.pivot_offset
		card.scale = rect.size / CardView.SIZE * (bounce_scale if bouncing == i else 1.0)
		card.modulate.a = 0.35 if lifted == i else 1.0
	_overlay.queue_redraw()


func _draw_overlay() -> void:
	for i in deck.size():
		var rect := slot_rect(i)
		if dimmed:
			_overlay.draw_rect(rect, DIM_COLOR)
		if hovered == i:
			_overlay.draw_rect(rect.grow(-LINE / 2), Color.WHITE, false, LINE)
		if _glow[i] > 0:
			_overlay.draw_rect(rect, Color(1, 1, 1, GLOW_ALPHA * _glow[i]))
