class_name DeckView
extends Control
## ランのデッキの枠（#150）。横に並べ（ラン中は左上で 1段 COLUMNS 枠ずつ折り返す。0102）、入っているカードはアイコンと枠の下の LvN、空きの枠は点線で出す。
## カードが入った・Lv が上がった枠は白く光らせて戻す。時間は HUD と同じく、止めている間は進まない。

const SLOT := 34.0
const GAP := 4.0
const LINE := 2.0
const DASH := 4.0
## 枠の下の LvN の行の高さと文字の大きさ。
const LEVEL_HEIGHT := 12.0
const LEVEL_FONT := 10
const EMPTY_COLOR := Color(1, 1, 1, 0.35)
const FILL_COLOR := Color(0, 0, 0, 0.5)
## 光らせる秒数と、光った瞬間の白の濃さ。
const GLOW_SECONDS := 0.6
const GLOW_ALPHA := 0.7

## 枠ごとのカードの id（空きは ""）と、カードの Lv。
var deck: Array[String] = []
## 1段に並べる枠の数。0 なら折り返さず1段に並べる（ゲームオーバーの画面）。
var columns := 0
var levels: Dictionary = {}
var _glow: Array[float] = []
## 枠のアイコン {id: テクスチャ}。描くときだけ読み込むと、ほかに持つノードがないアイコンは描く前に手放されて白くなるので持っておく。
var _icons: Dictionary = {}
## 枠に重ねたときの吹き出し（0103）。ゲームオーバーの画面だけ渡す（ラン中はマウスで掘るので出さない）。
var _tip: CardTip
## マウスを重ねている枠と、押して選んだ枠（PRAY の結果の窓）。白い枠と黄色の枠で描く。なければ -1。
var hovered := -1
var selected := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS if _tip else Control.MOUSE_FILTER_IGNORE


## 枠に重ねたら、入っているカードの吹き出しを出す。
func show_tips(tip: CardTip) -> void:
	_tip = tip
	mouse_filter = Control.MOUSE_FILTER_PASS
	if not gui_input.is_connected(_on_tip_input):
		gui_input.connect(_on_tip_input)
		mouse_exited.connect(tip.hide)


## local の位置にある枠の番号。枠の外なら -1。
func slot_at(local: Vector2) -> int:
	for i in deck.size():
		if slot_rect(i).has_point(local):
			return i
	return -1


func _on_tip_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hover(event.position)


## local の位置に重ねた（テストは直接呼ぶ）。カードの入った枠なら吹き出しを出し、ほかは消す。
func hover(local: Vector2) -> void:
	var slot := slot_at(local)
	if slot < 0 or deck[slot] == "":
		_tip.hide()
		return
	var id := deck[slot]
	_tip.show_card(id, levels.get(id, 1), Rect2(global_position + Vector2(slot * (SLOT + GAP), 0), Vector2(SLOT, SLOT)))


func show_deck(new_deck: Array[String], cards: Dictionary) -> void:
	deck = new_deck.duplicate()
	levels = cards.duplicate()
	_icons.clear()
	for id in deck:
		if id != "":
			_icons[id] = CardView.icon_for(id)
	_glow.resize(deck.size())
	var across := mini(deck.size(), columns) if columns > 0 else deck.size()
	var rows := ceili(float(deck.size()) / maxi(across, 1))
	custom_minimum_size = Vector2(across * SLOT + maxi(across - 1, 0) * GAP, rows * (SLOT + LEVEL_HEIGHT) + maxi(rows - 1, 0) * GAP)
	size = custom_minimum_size
	queue_redraw()


## その枠を白く光らせる。
func glow(slot: int) -> void:
	if slot >= 0 and slot < _glow.size():
		_glow[slot] = 1.0
		queue_redraw()


func _process(delta: float) -> void:
	if _glow.any(func(value: float) -> bool: return value > 0.0):
		for i in _glow.size():
			_glow[i] = move_toward(_glow[i], 0.0, delta / GLOW_SECONDS)
		queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	for i in deck.size():
		var rect := slot_rect(i)
		var id := deck[i]
		if id == "":
			_dashed_rect(rect.grow(-LINE / 2.0))
		else:
			var card := Cards.find(id)
			draw_rect(rect, FILL_COLOR)
			var icon: Texture2D = _icons[id]
			draw_texture(icon, rect.position + (rect.size - icon.get_size()) / 2.0)
			draw_rect(rect.grow(-LINE / 2.0), Pray.RARITY_COLORS[card.rarity], false, LINE)
			# アイコンに重ねず、枠の下の真ん中に LvN。
			var at := Vector2(rect.position.x, rect.position.y + SLOT + LEVEL_HEIGHT - 1)
			var text := Cards.level_text(id, levels.get(id, 1))
			draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, SLOT, LEVEL_FONT, 3, Color.BLACK)
			draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, SLOT, LEVEL_FONT, CardView.ART_TEXT)
		if i == selected or i == hovered:
			draw_rect(rect.grow(-LINE / 2.0), Pray.TAG_COLOR if i == selected else Color.WHITE, false, LINE)
		if _glow.size() > i and _glow[i] > 0.0:
			draw_rect(rect, Color(1, 1, 1, GLOW_ALPHA * _glow[i]))


## i 番目の枠（LvN の行を除く）の、この部品の中の位置。
func slot_rect(i: int) -> Rect2:
	var across := columns if columns > 0 else maxi(deck.size(), 1)
	return Rect2((i % across) * (SLOT + GAP), (i / across) * (SLOT + LEVEL_HEIGHT + GAP), SLOT, SLOT)


func _dashed_rect(rect: Rect2) -> void:
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		draw_dashed_line(corners[i], corners[(i + 1) % 4], EMPTY_COLOR, LINE, DASH)
