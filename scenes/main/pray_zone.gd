class_name PrayZone
extends DeckView
## 窓だけカード全体を置く。光と弾みの時間は DeckView と共通。

enum Kind { HOLD, DECK, DISCARD }

const TOP := 22.0
const ROW_GAP := 2.0
const ACROSS := 5
const DROP_COLOR := Color("e8e0d0")
var panel_color: Color
var kind: Kind
var drop_slots: Array[int] = []
var _cards: Dictionary[int, CardView] = {}
var _overlay := Control.new()
var _left := 4.0


func setup(title: String, color: Color, zone: Kind) -> PrayZone:
	panel_color = color
	kind = zone
	var single := kind != Kind.DECK
	custom_minimum_size.x = 96 if single else 424
	if single:
		_left = 8
	else:
		size_flags_horizontal = SIZE_EXPAND_FILL
	var heading := Label.new()
	heading.text = title
	heading.position = Vector2(23, 0)
	heading.add_theme_font_size_override("font_size", 14)
	heading.add_theme_color_override("font_color", DROP_COLOR)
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
	var step := (CardView.SIZE + Vector2(GAP, ROW_GAP)) * factor
	return Rect2(Vector2(_left, TOP) + Vector2(i % ACROSS, i / ACROSS) * step, CardView.SIZE * factor)


func _draw() -> void:
	_draw_panel()
	if kind != Kind.DECK and not drop_slots.is_empty():
		draw_rect(Rect2(Vector2(1, 1), size - Vector2(2, 2)), DROP_COLOR, false, 2.0)
	for i in deck.size():
		var rect := slot_rect(i)
		_draw_socket(rect)
		if not _cards.has(i):
			_draw_symbol(rect.get_center(), minf(2.0, rect.size.x / 32.0), panel_color.lightened(0.18))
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
		if drop_slots.has(i):
			_overlay.draw_rect(rect, DROP_COLOR, false, 2.0)
		if hovered == i and (not get_viewport().gui_is_dragging() or drop_slots.has(i)):
			_overlay.draw_rect(rect.grow(-LINE / 2), Color.WHITE, false, LINE)
		if _glow[i] > 0:
			_overlay.draw_rect(rect, Color(1, 1, 1, GLOW_ALPHA * _glow[i]))


## 板の縁は上を明るく、内側は上に影を落とす。
func _draw_panel() -> void:
	var bounds := Rect2(Vector2.ZERO, size)
	draw_rect(bounds, panel_color.darkened(0.65))
	draw_rect(bounds.grow(-1), panel_color.lightened(0.28))
	draw_rect(bounds.grow(-3), panel_color.darkened(0.42))
	draw_rect(Rect2(3, 3, size.x - 6, TOP - 4), panel_color)
	var floor_rect := Rect2(3, TOP, size.x - 6, size.y - TOP - 3)
	draw_polygon(PackedVector2Array([floor_rect.position, Vector2(floor_rect.end.x, floor_rect.position.y),
		floor_rect.end, Vector2(floor_rect.position.x, floor_rect.end.y)]),
		PackedColorArray([panel_color.darkened(0.32), panel_color.darkened(0.32),
			panel_color.darkened(0.65), panel_color.darkened(0.65)]))
	draw_rect(Rect2(3, TOP - 1, size.x - 6, 2), panel_color.darkened(0.72))
	draw_rect(Rect2(3, size.y - 3, size.x - 6, 2), panel_color.darkened(0.76))
	_draw_symbol(Vector2(13, 11), 1.0, DROP_COLOR)
	# 捨てる枠のすぐ下に熾火と火格子を描き、カードが入っていても炎の置き場だと分かるようにする。
	var hearth := TOP + CardView.SIZE.y + 24
	if kind == Kind.DISCARD and size.y > hearth + 8:
		draw_rect(Rect2(8, hearth - 18, 80, 22), panel_color.darkened(0.72))
		draw_rect(Rect2(9, hearth - 5, 78, 2), Color("a25b3c"))
		for i in 5:
			var at := Vector2(16 + i * 16, hearth - 12 - (i % 2) * 4)
			_draw_symbol(at, 1.0, Color("9d6748"))
			draw_rect(Rect2(at.x - 6, hearth, 12, 2), panel_color.lightened(0.2))


func _draw_socket(rect: Rect2) -> void:
	draw_rect(rect, panel_color.lightened(0.18))
	if rect.size.x < 6 or rect.size.y < 6:
		return
	draw_rect(rect.grow(-1), panel_color.darkened(0.72))
	draw_rect(rect.grow(-3), panel_color.darkened(0.48))
	draw_rect(Rect2(rect.position + Vector2(1, 1), Vector2(rect.size.x - 2, 2)), Color(0, 0, 0, 0.55))


## 見出しと空き枠の印。鍵・重ねたカード・炎を色に頼らず見分けられる形で描く。
func _draw_symbol(at: Vector2, factor: float, tint: Color) -> void:
	draw_set_transform(at, 0.0, Vector2.ONE * factor)
	match kind:
		Kind.HOLD:
			draw_rect(Rect2(-5, -7, 10, 9), tint, false, 2)
			draw_rect(Rect2(-7, -1, 14, 8), tint)
			draw_rect(Rect2(-1, 2, 2, 3), panel_color.darkened(0.75))
		Kind.DECK:
			draw_rect(Rect2(-7, -7, 10, 12), tint, false, 1)
			draw_rect(Rect2(-3, -4, 10, 12), panel_color.darkened(0.65))
			draw_rect(Rect2(-3, -4, 10, 12), tint, false, 2)
			draw_line(Vector2(0, 0), Vector2(4, 0), tint)
		Kind.DISCARD:
			draw_colored_polygon(PackedVector2Array([Vector2(-1, -8), Vector2(5, -2),
				Vector2(4, -5), Vector2(7, 2), Vector2(4, 7), Vector2(-4, 7),
				Vector2(-7, 2), Vector2(-5, -3), Vector2(-3, 1)]), tint)
	draw_set_transform(Vector2.ZERO)


## ドラッグ中の移せる枠だけを光らせる。
func show_drop_slots(slots: Array[int]) -> void:
	drop_slots = slots
	queue_redraw()
