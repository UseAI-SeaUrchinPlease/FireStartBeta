class_name DeckView
extends Control
## ランのデッキの枠（#150）。横に並べ（ラン中は左上で 1段 COLUMNS 枠ずつ折り返す。0102）、入っているカードはアイコンと枠の下の LvN、空きの枠は点線で出す。
## カードが入った・Lv が上がった枠は白く光らせて戻す。時間は HUD と同じく、止めている間は進まない。
## with_hold なら、左端にホールドの枠を1つ出し、少し間を空けてデッキを並べる（#195）。ホールドの枠の番号は deck.size()。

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
## ホールドの枠とデッキの並びのあいだ（px）。
const HOLD_GAP := 8.0
## 暗く出す枠（入れ替えを使い切った結果の窓のホールド）に重ねる色。
const DIM_COLOR := Color(0, 0, 0, 0.55)
## 空いたホールドの点線の下に出す文字（HUD とゲームオーバー）。
const HOLD_TEXT := "HOLD"

## 枠ごとのカードの id（空きは ""）と、カードの Lv。
var deck: Array[String] = []
## 1段に並べる枠の数。0 なら折り返さず1段に並べる（ゲームオーバーの画面）。
var columns := 0
var levels: Dictionary = {}
## 次の発動までの溜まり具合。ラン中の HUD だけが渡す（0227）。
var _progress: Dictionary = {}:
	set(value):
		if _progress != value:
			_progress = value
			queue_redraw()
var _glow: Array[float] = []
var bouncing := -1
var bounce_scale := 1.0
## 枠のアイコン {id: テクスチャ}。描くときだけ読み込むと、ほかに持つノードがないアイコンは描く前に手放されて白くなるので持っておく。
var _icons: Dictionary = {}
## 枠に重ねたときの吹き出し（0103）。ゲームオーバーの画面だけ渡す（ラン中はマウスで掘るので出さない）。
var _tip: CardTip
## マウスを重ねている枠（PRAY の結果の窓）。白い枠で描く。なければ -1。
var hovered := -1
## PRAY でつまんだ枠はアイコンと LvN を薄く残す。つまんでいなければ -1。
var lifted := -1:
	set(value):
		lifted = value
		queue_redraw()
## ホールドの枠を出すか、ホールドしているカードの id（空きは ""）。
var with_hold := false
var held := ""
## 全部の枠を暗く出す（PRAY の結果の窓で、入れ替えを使い切ったホールドの枠）。
var dimmed := false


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
	for i in slot_count():
		if slot_rect(i).has_point(local):
			return i
	return -1


func _on_tip_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hover(event.position)


## local の位置に重ねた（テストは直接呼ぶ）。カードの入った枠なら吹き出しを出し、ほかは消す。
func hover(local: Vector2) -> void:
	var slot := slot_at(local)
	var id := id_at(slot)
	if id == "":
		_tip.hide()
		return
	var rect := slot_rect(slot)
	_tip.show_card(id, levels.get(id, 1), Rect2(global_position + rect.position, rect.size))


## 枠の数（ホールドの枠を含む）。
func slot_count() -> int:
	return deck.size() + (1 if with_hold else 0)


## その枠のカードの id。ホールドの枠は deck.size()。空き枠と枠の外は ""。
func id_at(slot: int) -> String:
	if slot >= 0 and slot < deck.size():
		return deck[slot]
	return held if with_hold and slot == deck.size() else ""


## levels にはホールドのカードの Lv も入れる。
func show_deck(new_deck: Array[String], cards: Dictionary, hold := "") -> void:
	deck = new_deck.duplicate()
	levels = cards.duplicate()
	held = hold
	_icons.clear()
	for id in deck + [held]:
		if id != "":
			_icons[id] = CardView.icon_for(id)
	_glow.resize(slot_count())
	var across := mini(deck.size(), columns) if columns > 0 else deck.size()
	var rows := ceili(float(deck.size()) / maxi(across, 1))
	custom_minimum_size = Vector2(across * SLOT + maxi(across - 1, 0) * GAP, rows * (SLOT + LEVEL_HEIGHT) + maxi(rows - 1, 0) * GAP)
	custom_minimum_size.x += _deck_left()
	size = custom_minimum_size
	queue_redraw()


## その枠を白く光らせる。
func glow(slot: int) -> void:
	if slot >= 0 and slot < _glow.size():
		_glow[slot] = 1.0
		queue_redraw()


func impact(slot: int) -> void:
	glow(slot)
	bouncing = slot
	bounce_scale = 1.25


func clear_impact() -> void:
	_glow.fill(0.0)
	bouncing = -1
	bounce_scale = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	if bouncing >= 0:
		bounce_scale = move_toward(bounce_scale, 1.0, delta * 0.25 / 0.15)
		if bounce_scale == 1.0:
			bouncing = -1
		queue_redraw()
	if _glow.any(func(value: float) -> bool: return value > 0.0):
		for i in _glow.size():
			_glow[i] = move_toward(_glow[i], 0.0, delta / GLOW_SECONDS)
		queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	for i in slot_count():
		var rect := slot_rect(i)
		if i == bouncing:
			draw_set_transform(rect.get_center() * (1.0 - bounce_scale), 0, Vector2.ONE * bounce_scale)
		var id := id_at(i)
		if id == "":
			_dashed_rect(rect.grow(-LINE / 2.0))
			# 空いたホールドの点線の下に「HOLD」（LvN と同じ位置。#204 のレビュー）。
			if with_hold and i == deck.size():
				_draw_under(font, rect, HOLD_TEXT)
		else:
			var card := Cards.find(id)
			draw_rect(rect, FILL_COLOR)
			var icon: Texture2D = _icons[id]
			var tint := Color(1, 1, 1, 0.35) if i == lifted else Color.WHITE
			var at := rect.position + (rect.size - icon.get_size()) / 2.0
			var p: float = _progress.get(id, 1.0) if i < deck.size() else 1.0
			if p >= 1.0:
				draw_texture(icon, at, tint)
			else:
				draw_texture(icon, at, tint * Color(0.4, 0.4, 0.4))
				if p > 0.0:
					var bright := icon.get_size() * Vector2(p, 1.0)
					draw_texture_rect_region(icon, Rect2(at, bright), Rect2(Vector2.ZERO, bright), tint)
			draw_rect(rect.grow(-LINE / 2.0), Pray.RARITY_COLORS[card.rarity], false, LINE)
			# アイコンに重ねず、枠の下の真ん中に LvN。
			_draw_under(font, rect, Cards.level_text(id, levels.get(id, 1)), tint)
		# 入れ替えを使い切ったホールドは、押せないボタンのように暗くする。
		if dimmed:
			draw_rect(Rect2(rect.position, Vector2(SLOT, SLOT + LEVEL_HEIGHT)), DIM_COLOR)
		if i == hovered:
			draw_rect(rect.grow(-LINE / 2.0), Color.WHITE, false, LINE)
		if _glow.size() > i and _glow[i] > 0.0:
			draw_rect(rect, Color(1, 1, 1, GLOW_ALPHA * _glow[i]))
		if i == bouncing:
			draw_set_transform(Vector2.ZERO)


## 枠の下の真ん中に小さい文字（LvN・HOLD）。
func _draw_under(font: Font, rect: Rect2, text: String, tint := Color.WHITE) -> void:
	var at := Vector2(rect.position.x, rect.position.y + SLOT + LEVEL_HEIGHT - 1)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, SLOT, LEVEL_FONT, 3, Color.BLACK * tint)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, SLOT, LEVEL_FONT, CardView.ART_TEXT * tint)


## i 番目の枠（LvN の行を除く）の、この部品の中の位置。
func slot_rect(i: int) -> Rect2:
	if with_hold and i == deck.size():
		return Rect2(0, 0, SLOT, SLOT)
	var across := columns if columns > 0 else maxi(deck.size(), 1)
	return Rect2(_deck_left() + (i % across) * (SLOT + GAP), (i / across) * (SLOT + LEVEL_HEIGHT + GAP), SLOT, SLOT)


## デッキの1枠目の左端。ホールドの枠があればその右。
func _deck_left() -> float:
	return SLOT + HOLD_GAP if with_hold else 0.0


func _dashed_rect(rect: Rect2) -> void:
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		draw_dashed_line(corners[i], corners[(i + 1) % 4], EMPTY_COLOR, LINE, DASH)
