class_name CardCloseup
extends Control
## PRAY で初めて見つけたカードを、真ん中に2倍で大きく出す（0084）。
## 説明なしで演出つきで真ん中に出て、演出が終わるとカードが左へ寄り、右に名前・レア度・効果が出る。
## 説明が出たら press() で閉じる。演出の途中の press() は演出を飛ばして説明を出す（#133）。
## from のカードがあればそこから出てそこへ戻り、なければその場で縮んで消える。

signal closed

enum State { INTRO, READY, CLOSING }

const CARD_SCALE := 2.0
const DIM_ALPHA := 0.8
## 真ん中に着くまで・NEW を押すまで・左へ寄り始めるまで（演出の始めからの秒数）と、寄る秒数。
const ARRIVE_SECONDS := 0.2
const STAMP_AT := 0.3
const STAMP_SECONDS := 0.15
const SLIDE_AT := 0.5
const SLIDE_SECONDS := 0.2
const INTRO_SECONDS := SLIDE_AT + SLIDE_SECONDS
const GLOSS_INTERVAL := 2.0
const CLOSE_SECONDS := 0.15
## 着いてから演出の終わりまでに収める（途中で切れないように）。
const BURST_SECONDS := INTRO_SECONDS - ARRIVE_SECONDS
## 右の説明の欄の幅の上限と、カードとのすき間（px）。寄ったカード・すき間・実際の文の幅を合わせたかたまりを、画面の左右の真ん中に置く（0135）。
const TEXT_WIDTH := 320.0
const TEXT_GAP := 32.0
## 後ろの光: 回る光線の数と長さ、丸い光の大きさ。
const RAY_COUNT := 12
const RAY_FROM := 90.0
const RAY_TO := 260.0
const HALO_RADIUS := 150.0

## 大写しにする引いた結果（{id, rarity, level, new, refund}）。
var drawn: Dictionary
var state := State.INTRO
## カードの絵（holder の子）と、斜めの大きな NEW。テストが見る。
var card: CardView
var stamp := Label.new()
var _from: Control
var _holder := Control.new()
var _dim := ColorRect.new()
var _halo := Control.new()
var _text := VBoxContainer.new()
var _hint := Label.new()
var _intro: Tween
var _gloss_repeat: Tween
var _arrived := false
## 説明の欄の幅。名前・レア度と Lv・効果のうち一番長い行の幅で、TEXT_WIDTH を超えない（0135）。テストが見る。
var text_width := TEXT_WIDTH
var _burst: PrayBurst
var _glow := 0.0
var _spin := 0.0


func setup(new_draw: Dictionary, from: Control = null) -> CardCloseup:
	drawn = new_draw
	_from = from
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.color = Color(0, 0, 0, DIM_ALPHA)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.modulate.a = 0.0
	add_child(_dim)
	_halo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_halo.draw.connect(_draw_halo)
	add_child(_halo)
	var info := Cards.find(drawn.id)
	card = CardView.new().setup(info, drawn.level)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.size = CardView.SIZE
	_holder.pivot_offset = CardView.SIZE / 2.0
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.add_child(card)
	add_child(_holder)
	# 拡大した縁取りは崩れるので、NEW は holder の外に原寸で描き、位置だけカードの右上に合わせる（_place_stamp）。
	stamp.text = "NEW"
	stamp.add_theme_font_size_override("font_size", 48)
	stamp.add_theme_color_override("font_color", Pray.TAG_COLOR)
	stamp.add_theme_color_override("font_outline_color", Color.BLACK)
	stamp.add_theme_constant_override("outline_size", 4)
	stamp.rotation_degrees = 18.0
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.modulate.a = 0.0
	add_child(stamp)
	var color: Color = Pray.RARITY_COLORS[info.rarity]
	var name_label := Label.new()
	name_label.text = info.name
	name_label.theme_type_variation = &"Heading"
	name_label.add_theme_color_override("font_color", color)
	var level := Cards.art_level_text(drawn.id, drawn.level)
	var rarity := Label.new()
	rarity.text = "%s　%s" % [info.rarity, level]
	rarity.add_theme_color_override("font_color", color)
	var effect := Label.new()
	effect.text = Cards.describe(drawn.id, drawn.level)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effect.custom_minimum_size = Vector2(TEXT_WIDTH, 0)
	for label in [name_label, rarity, effect]:
		_text.add_child(label)
	_text.add_theme_constant_override("separation", 8)
	_text.alignment = BoxContainer.ALIGNMENT_CENTER
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.modulate.a = 0.0
	add_child(_text)
	_hint.text = "クリックで次へ"
	_hint.theme_type_variation = &"Note"
	_hint.modulate.a = 0.0
	add_child(_hint)
	return self


func _ready() -> void:
	var screen := get_viewport_rect().size
	text_width = 0.0
	for label: Label in _text.get_children():
		var line := label.get_theme_font("font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size"))
		text_width = maxf(text_width, ceilf(line.x))
	text_width = minf(text_width, TEXT_WIDTH)
	_text.get_child(-1).custom_minimum_size.x = text_width
	_text.position = Vector2(_text_left(), (screen.y - CardView.SIZE.y * CARD_SCALE) / 2.0)
	_text.size = Vector2(text_width, CardView.SIZE.y * CARD_SCALE)
	stamp.pivot_offset = stamp.get_combined_minimum_size() / 2.0
	# 説明の下（カードの下の端の高さ）に出す。
	_hint.position = Vector2(_text_left(), _text.position.y + _text.size.y - _hint.get_combined_minimum_size().y)
	if is_instance_valid(_from):
		_holder.position = _at(_from.get_global_rect().get_center())
		# 持ち上げている間は、並びの元のカードを隠す。
		_from.modulate.a = 0.0
	else:
		_holder.position = _at(screen / 2.0)
		_holder.scale = Vector2(0.3, 0.3)
		_holder.modulate.a = 0.0
	Audio.play(&"new_card")
	_intro = create_tween().set_parallel()
	_intro.tween_property(_dim, "modulate:a", 1.0, 0.2)
	_intro.tween_property(_holder, "position", _at(screen / 2.0), ARRIVE_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_intro.tween_property(_holder, "scale", Vector2.ONE * CARD_SCALE, ARRIVE_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_intro.tween_property(_holder, "modulate:a", 1.0, 0.15)
	_intro.tween_callback(_start_burst).set_delay(ARRIVE_SECONDS)
	_intro.tween_property(self, "_glow", 1.0, 0.3).set_delay(ARRIVE_SECONDS)
	_intro.tween_property(stamp, "scale", Vector2.ONE, STAMP_SECONDS).from(Vector2.ONE * 2.5).set_delay(STAMP_AT)
	_intro.tween_property(stamp, "modulate:a", 1.0, STAMP_SECONDS * 0.5).set_delay(STAMP_AT)
	_intro.tween_property(_holder, "position", _at(_left_center()), SLIDE_SECONDS).set_delay(SLIDE_AT).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_intro.tween_property(_text, "modulate:a", 1.0, SLIDE_SECONDS).set_delay(SLIDE_AT)
	_intro.chain().tween_callback(_show_text)


func _process(delta: float) -> void:
	_spin += delta * 0.5
	_halo.queue_redraw()
	_place_stamp()


## クリック・Enter・Space。演出の途中なら飛ばし、説明が出ていれば閉じる。
func press() -> void:
	match state:
		State.INTRO:
			_show_text()
		State.READY:
			close()


func close() -> void:
	state = State.CLOSING
	if _gloss_repeat:
		_gloss_repeat.kill()
	var tween := create_tween().set_parallel()
	for node: CanvasItem in [_dim, _text, _hint, stamp]:
		tween.tween_property(node, "modulate:a", 0.0, CLOSE_SECONDS)
	tween.tween_property(self, "_glow", 0.0, CLOSE_SECONDS)
	if is_instance_valid(_from):
		tween.tween_property(_holder, "position", _at(_from.get_global_rect().get_center()), CLOSE_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(_holder, "scale", Vector2.ONE, CLOSE_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	else:
		tween.tween_property(_holder, "scale", Vector2(0.3, 0.3), CLOSE_SECONDS).set_ease(Tween.EASE_IN)
		tween.tween_property(_holder, "modulate:a", 0.0, CLOSE_SECONDS)
	tween.chain().tween_callback(_finish)


## 演出の終わり（飛ばしたときも）: カードを左、説明を右に置き、閉じられるようにする。
func _show_text() -> void:
	if _intro and _intro.is_valid():
		_intro.kill()
	if is_instance_valid(_burst):
		_burst.queue_free()
	_dim.modulate.a = 1.0
	_holder.position = _at(_left_center())
	_holder.scale = Vector2.ONE * CARD_SCALE
	_holder.modulate.a = 1.0
	stamp.scale = Vector2.ONE
	stamp.modulate.a = 1.0
	_text.modulate.a = 1.0
	_glow = 1.0
	_hint.modulate.a = 1.0
	state = State.READY
	if not _arrived:
		card.shine()
	_gloss_repeat = create_tween().set_loops()
	_gloss_repeat.tween_callback(card.shine).set_delay(GLOSS_INTERVAL)


func _finish() -> void:
	if is_instance_valid(_from):
		_from.modulate.a = 1.0
	closed.emit()
	queue_free()


## 着いた瞬間に広がる輪と光線（SSR・SR の光と同じ部品）。
func _start_burst() -> void:
	_arrived = true
	card.shine()
	_burst = PrayBurst.new().setup(PrayBurst.Mode.BURST, Pray.RARITY_COLORS[drawn.rarity], true)
	_burst.position = _holder.position + _holder.pivot_offset
	_burst.scale = Vector2.ONE * CARD_SCALE
	add_child(_burst)
	move_child(_burst, _holder.get_index())
	var tween := _burst.create_tween()
	tween.tween_property(_burst, "progress", 1.0, BURST_SECONDS)
	tween.tween_callback(_burst.queue_free)


## NEW の真ん中を、カードの右上の角の少し内側に置く。
func _place_stamp() -> void:
	var corner := Vector2(CardView.SIZE.x / 2.0 - 12.0, -CardView.SIZE.y / 2.0 + 10.0) * _holder.scale
	stamp.position = _holder.position + _holder.pivot_offset + corner - stamp.pivot_offset


## カードの真ん中を center に置くときの holder の位置（holder は真ん中を軸に拡大する）。
func _at(center: Vector2) -> Vector2:
	return center - _holder.pivot_offset


func _left_center() -> Vector2:
	return Vector2(card_left() + CardView.SIZE.x * CARD_SCALE / 2.0, get_viewport_rect().size.y / 2.0)


## 左へ寄ったカードの左端。カード・すき間・説明の欄の幅のかたまりが真ん中に来る位置（640px の画面で、欄が 320px なら 64）。テストが見る。
func card_left() -> float:
	return (get_viewport_rect().size.x - (CardView.SIZE.x * CARD_SCALE + TEXT_GAP + text_width)) / 2.0


func _text_left() -> float:
	return card_left() + CardView.SIZE.x * CARD_SCALE + TEXT_GAP


## カードの後ろの丸い光と、ゆっくり回る光線（レア度の色）。
func _draw_halo() -> void:
	if _glow <= 0.0:
		return
	var color: Color = Pray.RARITY_COLORS[drawn.rarity]
	var center := _holder.position + _holder.pivot_offset
	for ring: Array in [[HALO_RADIUS, 0.12], [HALO_RADIUS * 0.7, 0.18]]:
		var halo := color
		halo.a = ring[1] * _glow
		_halo.draw_circle(center, ring[0], halo)
	var ray := color
	ray.a = 0.22 * _glow
	for i in RAY_COUNT:
		var direction := Vector2.from_angle(TAU * i / RAY_COUNT + _spin)
		_halo.draw_line(center + direction * RAY_FROM, center + direction * RAY_TO, ray, 8.0)
