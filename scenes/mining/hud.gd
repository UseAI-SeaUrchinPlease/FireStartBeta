class_name Hud
extends Control
## 上の真ん中の焚き火の下に 温度 / 目標温度とメーター（0166）、右上の一時停止のボタンの下に残り秒数とその下の減っていくゲージ・フェーズ・スクロール倍率。フェーズクリアやカードの発動で大きな文字を流す。
## 大きな文字（0075）は右の外から左の外へ流す。PHASE は真ん中で一瞬止め、いちばん手前に出す。
## カードの発動は止まらず真ん中のあたりで半分の速さになり、流れている途中に次が来たら少し下にずらして重ねる。
## 右上の角に一時停止のボタン「II」（0085、0159）。デッキの枠の下に PRAY のボタン（#149）と、持っているランの灰、キーの札「Space」（0115）。左上にホールドの枠（#195）と、その右にデッキの枠（#150、0102。1段 DECK_COLUMNS 枠で折り返す）。
## 時間切れの警告（0053）: 温度と残り秒数の文字をカチカチのたびに赤くし、温度の表示全体を揺らす。段 2 で画面の縁も脈打つ。警告の間は残り秒数のゲージも赤い（0113）。

## 警告の赤（キャラの挟まれと同じ）。
const WARNING_COLOR := Color("ff4040")
## 残り秒数のゲージ（0113）: 中身の色は残り秒数の文字と同じ数値の色、警告の間は赤。下地の色。
const GAUGE_BACK := Color(0, 0, 0, 0.5)
## 残り秒数の文字の幅を測る秒数（2桁）。
const WIDEST_SECONDS := 99
## カチカチで赤くなってから白へ戻る秒数。
const PULSE_SECONDS := 0.3
## 温度の文字の揺れ幅（px）。
const SHAKE := 1.5
## 画面の縁の不透明度。脈のないとき と 鳴った瞬間。
const EDGE_MIN := 0.15
const EDGE_MAX := 0.45
## 一時停止のボタンの大きさ（px）と、ふだんの不透明度。マウスを重ねると 1 に戻す。
const PAUSE_SIZE := 28.0
const PAUSE_ALPHA := 0.6
## 一時停止のボタンとその下の残り秒数の列とのすき間（px）。
const PAUSE_BELOW_GAP := 4.0
## 大きな文字の上端（px）と、PHASE の入る・止まる・出る秒数、カードの発動の流れる秒数。
const BANNER_Y := 56.0
const PHASE_IN := 0.25
const PHASE_HOLD := 0.8
const PHASE_OUT := 0.25
const CARD_SECONDS := 1.6
## カードの発動が重なったときにずらす高さ（px）と段の数。2段とも流れていたら、いちばん前を行く文字の段に入る。
const STACK_STEP := 28.0
## パーフェクト（0101）: 金の大きな文字の高さ（PHASE と同時に出ても重ならない 1段下）と色、画面を白く光らせる濃さと秒数。
const PERFECT_Y := BANNER_Y + 40.0
const PERFECT_COLOR := Color("ffe27a")
const FLASH_ALPHA := 0.6
const FLASH_SECONDS := 0.25
const STACK_ROWS := 2
## PRAY のボタンの高さと、デッキの枠とのすき間（px）。灰が足りないときの不透明度と、押したときの揺れ幅（px）。
const PRAY_HEIGHT := 44.0
## 2段の中身が高さ 40px（赤い帯のとき）でも枠からはみ出さない灰の絵の大きさ（#276）。
const PRAY_ASH_SIZE := 16
const PRAY_GAP := 4.0
const PRAY_DIM := 0.45
const DENY_SHAKE := 4.0
## PRAY のボタンの中のキーの札「Space」（0115）: 枠の色。
const KEY_BORDER := Color(1, 1, 1, 0.6)
## フェーズクリアでもらった灰の「+N」が浮かぶ高さ（px）と秒数。
const GAIN_RISE := 16.0
const GAIN_SECONDS := 1.0
## デッキの枠の上端（px）。
const DECK_Y := 8.0
## デッキの枠の左端（0102）。焚き火を真ん中に置いたので、左上に寄せる。
const DECK_X := 8.0
## デッキの1段の枠の数。これより多いと下の段へ折り返し、焚き火の炎と「+N℃」にかかりにくくする（0102）。
## 左にホールドの枠を足したので、1段目の右端は虹の炎がいちばん大きいときに少しかかることがある（0126）。
const DECK_COLUMNS := 6
## 温度の数え上げ（0102）: 表示の数が本当の温度との差をこの割合で毎秒詰める。
const HEAT_CATCH_UP := 12.0
class HeatFx extends Control:
	var bar_rect := Rect2(0, 160, 160, 6)
	var ratio := 0.0
	var ghost_start := 0.0
	var ghost := 0.0
	var ghost_a := 0.0
	var tier := 0
	var hue_t := 0.0
	var pulse := 0.0
	var fill := Campfire.FLAME
	var border := Color.WHITE
	var halo_c := Vector2.ZERO
	var halo_r := 0.0
	var halo_a := 0.0
	var halo_col := Campfire.FLAME
	var bounce := Campfire.HeatBounce.new()
	var shake := 0.0
	var shake_left := 0.0
	var sparks: Array[Dictionary] = []

	func gain(k: float, end: float) -> void:
		bounce.start(k, tier)
		if ghost_a <= 0.0:
			ghost_start = ratio
		ghost = end
		ghost_a = 1.0
		if k >= 0.5:
			shake = 2.0 + tier * 0.5
			shake_left = 0.3 if tier == 2 else 0.18
		var count := roundi(roundi(lerpf(6, 28, k)) * (1.0 + tier * 0.5))
		for i in count:
			var angle := randf_range(-PI, 0.2 if i % 3 else PI)
			var velocity := Vector2.from_angle(angle) * randf_range(70, 230 if tier == 2 else 190)
			var color: Color = Color.from_hsv(randf(), 0.6, 1.0) if tier == 2 else [Color.WHITE, Campfire.NEAR, Campfire.FLAME][i % 3]
			sparks.append({"origin": halo_c, "velocity": velocity, "color": color, "age": 0.0, "life": lerpf(0.4, 0.7, k)})
		while sparks.size() > 120:
			sparks.pop_front()

	func advance(delta: float) -> void:
		hue_t = fposmod(hue_t + delta * 1.2, 1.0)
		bounce.advance(delta)
		shake_left = maxf(0, shake_left - delta)
		ghost_a = maxf(0, ghost_a - delta / 0.7)
		for i in range(sparks.size() - 1, -1, -1):
			sparks[i].age += delta
			if sparks[i].age >= sparks[i].life:
				sparks.remove_at(i)

	## 白い区間の左端（割合）。満ちた所より先だけを白くする。
	func ghost_from() -> float:
		return maxf(ghost_start, ratio)

	func stripe_hue(x: int) -> float:
		return fposmod(x / 40.0 - hue_t, 1.0)

	func _draw() -> void:
		if halo_a > 0.0:
			for i in 4:
				draw_circle(halo_c, halo_r * (1.0 - i * 0.2), Color(halo_col, halo_a * 0.25))
		if bar_rect.size.x > 0:
			draw_rect(bar_rect.grow(2), Color(0, 0, 0, 0.85))
			draw_rect(bar_rect.grow(1), border, false, 1.0)
			draw_rect(bar_rect, Color("382e33"))
			var wf := roundf(bar_rect.size.x * ratio)
			if tier == 2:
				for x in int(wf):
					draw_rect(Rect2(bar_rect.position + Vector2(x, 0), Vector2(1, bar_rect.size.y)), Color.from_hsv(stripe_hue(x), 0.65, 1.0).lerp(WARNING_COLOR, pulse).lerp(Color.WHITE, bounce.flash * 0.6))
			else:
				draw_rect(Rect2(bar_rect.position, Vector2(wf, bar_rect.size.y)), fill)
			if ghost > ghost_start and ghost_a > 0.0:
				# 白は満ちた所より先だけ。続けて増えても、満ちた所を白で塗り続けない。
				var x0 := roundf(bar_rect.size.x * ghost_from())
				draw_rect(Rect2(bar_rect.position + Vector2(x0, 0), Vector2(roundf(bar_rect.size.x * ghost) - x0, bar_rect.size.y)), Color(1, 1, 1, ghost_a))
		for s in sparks:
			var t: float = s.age
			var pos: Vector2 = s.origin + s.velocity * t + Vector2(0, 320) * t * t * 0.5
			draw_rect(Rect2(pos - Vector2.ONE, Vector2(2, 2)), Color(s.color, 1.0 - t / s.life))


signal pause_pressed
signal pray_pressed
signal pray_plus_pressed

var pause_button := Button.new()
var pray_button := Button.new()
## PRAY のボタンの中の、持っているランの灰（0071）。
var pray_ash := AshCount.new()
## PRAY のボタンの中のキーの札「Space」（0115）。
var pray_key := PanelContainer.new()
var pray_note := Label.new()
var _deny_tween: Tween
var pray_plus_button := Button.new()
var _plus_price := AshCount.new()
var _pray_price := Label.new()
var deck_view := DeckView.new()
var _band_shift := 0.0

@onready var _heat_label: Label = %HeatLabel
@onready var _time_label: Label = %TimeLabel
@onready var _time_gauge: ProgressBar = %TimeGauge
var _gauge_fill := StyleBoxFlat.new()
@onready var _phase_label: Label = %PhaseLabel
@onready var _scroll_label: Label = %ScrollLabel
@onready var _edge: WarningEdge = %WarningEdge
@onready var _goal_label: Label = %GoalLabel
var _heat_fx := HeatFx.new()
var _hint_time := 0.0
## 表示している温度と、目指す温度。
var shown_heat := 0.0
var _heat := 0.0
var _heat_target := 100.0
@onready var _top_right: Control = $TopRight
@onready var _top_right_offsets := Vector2(_top_right.offset_top, _top_right.offset_bottom)

## 流れている大きな文字。テストが見る。
var phase_banner: Control
var card_banners: Array[Control] = []
var perfect_banner: Control
var flash_rect := ColorRect.new()
var _warning := 0
var _pulse := 0.0


func _ready() -> void:
	_heat_fx.name = "HeatFx"
	_heat_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_heat_fx)
	move_child(_heat_fx, _heat_label.get_index())
	resized.connect(_show_heat)
	_show_heat()
	pause_button.text = "II"
	pause_button.focus_mode = Control.FOCUS_NONE
	# Esc と同じ処理（Mining._on_pause_pressed）で鳴らすので、Audio には鳴らさせない（0099）。
	pause_button.set_meta(Audio.OWN_PRESS_SOUND, true)
	pause_button.modulate.a = PAUSE_ALPHA
	pause_button.add_theme_constant_override("h_separation", 0)
	pause_button.pressed.connect(pause_pressed.emit)
	pause_button.mouse_entered.connect(func() -> void: pause_button.modulate.a = 1.0)
	pause_button.mouse_exited.connect(func() -> void: pause_button.modulate.a = PAUSE_ALPHA)
	add_child(pause_button)
	# ゲージは残り秒数の一番長い文字と同じ幅で、右端をそろえる。
	var font := _time_label.get_theme_font(&"font")
	var widest := font.get_string_size("残り %d秒" % WIDEST_SECONDS, HORIZONTAL_ALIGNMENT_LEFT, -1, _time_label.get_theme_font_size(&"font_size")).x
	_time_gauge.custom_minimum_size.x = widest
	var back := StyleBoxFlat.new()
	back.bg_color = GAUGE_BACK
	_time_gauge.add_theme_stylebox_override("background", back)
	_time_gauge.add_theme_stylebox_override("fill", _gauge_fill)
	_place_pause_button()
	_make_pray_button()
	deck_view.columns = DECK_COLUMNS
	deck_view.with_hold = true
	add_child(deck_view)
	resized.connect(_place_deck)
	# パーフェクトで画面を白く光らせる板（0101）。ふだんは透明で、押す邪魔をしない。
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# HUD は盤面より上の帯なので、光る板は上の CanvasLayer に置いて画面全体を覆う。親を組み立て中なので後で足す。
	get_parent().add_child.call_deferred(flash_rect)


## デッキの枠とホールドの枠を出し直し、左上に置く。levels にはホールドのカードの Lv も入れる。
func show_deck(deck: Array[String], levels: Dictionary, held := "") -> void:
	deck_view.show_deck(deck, levels, held)
	_place_deck()
	_place_pray_button()


func _place_deck() -> void:
	deck_view.position = Vector2(DECK_X, DECK_Y + _band_shift)


func _make_pray_button() -> void:
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color.TRANSPARENT
	frame.border_color = KEY_BORDER
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(3)
	frame.content_margin_left = 2
	frame.content_margin_right = 2
	pray_key.add_theme_stylebox_override("panel", frame)
	pray_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var key := Label.new()
	key.text = "Space"
	key.theme_type_variation = &"Note"
	key.add_theme_font_size_override("font_size", 10)
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pray_key.add_child(key)
	pray_note.text = "カードを引く"
	pray_note.theme_type_variation = &"Note"
	pray_note.add_theme_font_size_override("font_size", 10)
	pray_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var note := Label.new()
	note.text = "SR以上確定"
	note.theme_type_variation = &"Note"
	note.add_theme_font_size_override("font_size", 10)
	_pray_price.theme_type_variation = &"Number"
	_pray_price.text = "/ %d" % Gacha.cost(1)
	_pray_price.add_theme_font_size_override("font_size", 12)
	_fill_pray(pray_button, "PRAY", pray_note, pray_ash.setup(0, false, "", 12, PRAY_ASH_SIZE))
	_fill_pray(pray_plus_button, "PRAY+", note, _plus_price.setup(Rules.pray_plus_cost, false, "", 14, PRAY_ASH_SIZE))
	pray_button.pressed.connect(pray_pressed.emit)
	pray_plus_button.pressed.connect(pray_plus_pressed.emit)
	pray_plus_button.hide()
	_place_pray_button()


func _fill_pray(button: Button, title: String, badge: Control, count: AshCount) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.set_meta(Audio.OWN_PRESS_SOUND, true)
	add_child(button)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0 if button == pray_button else -5)
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(column)
	var label := Label.new()
	label.text = title
	if button == pray_button:
		label.add_theme_font_size_override("font_size", 12)
	var top := HBoxContainer.new()
	var bottom := HBoxContainer.new()
	for row in [top, bottom]:
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 2)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(row)
	top.add_child(label)
	top.add_child(badge)
	bottom.add_child(count)
	if button == pray_button:
		bottom.add_child(_pray_price)
		bottom.add_child(pray_key)
	for child in [label, badge, _pray_price, pray_key]:
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE


func reveal_pray_plus() -> void:
	pray_plus_button.show()
	pray_plus_button.scale = Vector2.ONE * 0.3
	var glow := Panel.new()
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color.TRANSPARENT
	frame.border_color = Color.WHITE
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(4)
	glow.add_theme_stylebox_override("panel", frame)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	pray_plus_button.add_child(glow)
	var tween := pray_plus_button.create_tween()
	tween.tween_property(pray_plus_button, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(glow, "modulate:a", 0.0, 0.6)
	tween.tween_callback(glow.queue_free)
	Audio.play(&"rarity_SR")


## time_full はゲージのいっぱい（フェーズの始めの制限時間）。超えた分はいっぱいで止まる（0113）。
func show_state(heat: float, target: float, time_left: float, time_full: float, phase: int, scroll_rate: float, warning := 0, tier := 0) -> void:
	_heat_fx.tier = tier
	# 温度が増えたら弾ませて数え上げ、減ったとき（フェーズクリア）はすぐ合わせる（0102）。
	if heat > _heat:
		_heat_fx.gain(clampf((heat - _heat) / target / 0.3, 0, 1), clampf(heat / target, 0, 1))
	elif heat < _heat:
		shown_heat = heat
		_heat_fx.ghost_a = 0.0
	_heat = heat
	_heat_target = target
	_time_label.text = "残り %d秒" % ceili(maxf(time_left, 0.0))
	_time_gauge.max_value = time_full
	_time_gauge.value = time_left
	_phase_label.text = "PHASE %d" % phase
	_scroll_label.text = "×%.2f" % scroll_rate
	_warning = warning
	if _warning == 0:
		_pulse = 0.0
	_show_warning()


## カチカチが鳴った。文字と縁をふっと赤くする。
func tick() -> void:
	_pulse = 1.0
	_show_warning()


## 数値設定の赤い帯（0059）が出ている間、デッキ・PRAY のボタン・右上の文字を帯の下へずらす。
func shift_for_band(shown: bool) -> void:
	var shift := TuningBand.HEIGHT if shown else 0.0
	_band_shift = shift
	_place_deck()
	_top_right.offset_top = _top_right_offsets.x + shift
	_top_right.offset_bottom = _top_right_offsets.y + shift
	_place_pause_button()
	_place_pray_button()


## 右上の角に置き、下の残り秒数の列と右端をそろえる（0159）。
func _place_pause_button() -> void:
	pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_button.offset_right = _top_right.offset_right
	pause_button.offset_left = pause_button.offset_right - PAUSE_SIZE
	pause_button.offset_top = 8.0 + _band_shift
	pause_button.offset_bottom = pause_button.offset_top + PAUSE_SIZE


## ホールドの左端にそろえ、デッキ2段分の下に固定する。数値設定で3段以上なら最後の段の下に置く（0130）。
func _place_pray_button() -> void:
	var rows := maxi(2, ceili(float(deck_view.deck.size()) / DECK_COLUMNS))
	var height := rows * (DeckView.SLOT + DeckView.LEVEL_HEIGHT + DeckView.GAP) - DeckView.GAP
	pray_button.position = Vector2(DECK_X, DECK_Y + _band_shift + height + PRAY_GAP)
	pray_button.size = Vector2(100, 40 if _band_shift > 0 else PRAY_HEIGHT)
	pray_plus_button.position = pray_button.position + Vector2(104, 0)
	pray_plus_button.size = pray_button.size
	pray_plus_button.pivot_offset = pray_plus_button.size / 2.0


## 持っているランの灰を数えて出す。1回引けなければボタンを薄くする（押せはする。押すと揺れて断る）。
func show_ash(ash: int) -> void:
	pray_ash.count_to(ash)
	_plus_price.show_value(Rules.pray_plus_cost)
	pray_plus_button.modulate.a = 1.0 if ash >= Rules.pray_plus_cost else PRAY_DIM
	# 値段は数値設定で変わる。
	_pray_price.text = "/ %d" % Gacha.cost(1)
	pray_button.modulate.a = 1.0 if ash >= Gacha.cost(1) else PRAY_DIM


func set_pray_hint(active: bool) -> void:
	var brightness := 1.25 + 0.25 * sin(TAU * _hint_time) if active else 1.0
	pray_button.modulate = Color(brightness, brightness, brightness, pray_button.modulate.a)


## 灰が足りないのに PRAY を押した。ボタンを左右に揺らす。
func deny_pray(plus := false) -> void:
	var button := pray_plus_button if plus else pray_button
	if _deny_tween:
		_deny_tween.kill()
	_place_pray_button()
	var x := button.position.x
	_deny_tween = button.create_tween()
	for offset: float in [DENY_SHAKE, -DENY_SHAKE, DENY_SHAKE / 2.0, 0.0]:
		_deny_tween.tween_property(button, "position:x", x + offset, 0.05)


## フェーズクリアでもらった灰を、PRAY のボタンの灰の数の真上に「+[灰]N」と浮かべて消す（0071）。
func float_ash(gain: int) -> void:
	var label := AshCount.new().setup(gain, false, "+")
	add_child(label)
	label.size = label.get_combined_minimum_size()
	label.position = Vector2(pray_ash.get_global_rect().get_center().x - global_position.x - label.size.x / 2.0, pray_button.position.y - PRAY_GAP - label.size.y)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - GAIN_RISE, GAIN_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 0.0, GAIN_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(label.queue_free)


## PHASE は前の PHASE を消して出し直し、いちばん手前に置く。
func show_phase(phase: int) -> void:
	if is_instance_valid(phase_banner):
		phase_banner.queue_free()
	phase_banner = _stop_in_middle("PHASE %d" % phase, BANNER_Y)


## 画面に見えているブロックを全部掘りきった（0101）。PHASE と同じ流れ方で、金の文字を1段下に出す。
func show_perfect() -> void:
	if is_instance_valid(perfect_banner):
		perfect_banner.queue_free()
	perfect_banner = _stop_in_middle("PERFECT!", PERFECT_Y)
	perfect_banner.get_child(0).add_theme_color_override("font_color", PERFECT_COLOR)


## 画面を一瞬白く光らせる（0101）。
func flash() -> void:
	flash_rect.color.a = FLASH_ALPHA
	flash_rect.create_tween().tween_property(flash_rect, "color:a", 0.0, FLASH_SECONDS)


## 一番大きい文字を右の外から入れ、真ん中で止め、左の外へ流す（0075）。
func _stop_in_middle(title: String, y: float) -> Control:
	var banner := _make_banner(title, "", &"BigHeading")
	banner.z_index = 1
	banner.position.y = y
	var width := size.x
	var tween := banner.create_tween()
	tween.tween_property(banner, "position:x", (width - banner.size.x) / 2.0, PHASE_IN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_interval(PHASE_HOLD)
	tween.tween_property(banner, "position:x", -banner.size.x, PHASE_OUT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(banner.queue_free)
	banner.set_meta("tween", tween)
	return banner


## カードの発動。前を消さず、空いている段に入れる（1つ目は元の高さ、2つ目は1段下、3つ目は元の高さ）。
## 通る道を3つに分け、真ん中の 1/3 を半分の速さにする（端 0.4秒・真ん中 0.8秒・端 0.4秒）。
func show_banner(title: String, subtitle := "") -> void:
	# 解放済みの文字は Control の引数に渡せないので、型を付けずに受ける（#126）。
	card_banners.assign(card_banners.filter(func(banner: Variant) -> bool: return is_instance_valid(banner) and not banner.is_queued_for_deletion()))
	var banner := _make_banner(title, subtitle, &"Heading")
	var used := card_banners.map(func(other: Control) -> int: return other.get_meta("row"))
	var row := range(STACK_ROWS).filter(func(free: int) -> bool: return free not in used)
	# 空いた段がなければ、いちばん先に出た（もう抜けかけている）文字の段に入る。
	banner.set_meta("row", row[0] if not row.is_empty() else used[0])
	banner.position.y = BANNER_Y + STACK_STEP * banner.get_meta("row")
	card_banners.append(banner)
	var width := size.x
	var length := width + banner.size.x
	var tween := banner.create_tween()
	tween.tween_property(banner, "position:x", width - length / 3.0, CARD_SECONDS / 4.0)
	tween.tween_property(banner, "position:x", width - length * 2.0 / 3.0, CARD_SECONDS / 2.0)
	tween.tween_property(banner, "position:x", -banner.size.x, CARD_SECONDS / 4.0)
	tween.tween_callback(banner.queue_free)
	banner.set_meta("tween", tween)


## 大きな文字と下の小さい文字を1つにまとめ、右の外に置く（一緒に流す）。
func _make_banner(title: String, subtitle: String, variation: StringName) -> Control:
	var banner := VBoxContainer.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_constant_override("separation", 0)
	for line: Array in [[title, variation, 6], [subtitle, &"", 4]]:
		if line[0] == "":
			continue
		var label := Label.new()
		label.text = line[0]
		label.theme_type_variation = line[1]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", line[2])
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		banner.add_child(label)
	add_child(banner)
	banner.size = banner.get_combined_minimum_size()
	banner.position.x = size.x
	return banner


func _process(delta: float) -> void:
	_hint_time += delta
	_pulse = move_toward(_pulse, 0.0, delta / PULSE_SECONDS)
	_count_heat(delta)
	_show_warning(false)


## 表示の温度を本当の温度へ近づけ、弾みを戻す（0102）。テストは直接呼ぶ。
func _count_heat(delta: float) -> void:
	shown_heat = lerpf(shown_heat, _heat, minf(1.0, HEAT_CATCH_UP * delta))
	# 残りが1度に満たなければ追いつかせる（いつまでも 1 少なく見えないように）。
	if _heat - shown_heat < 1.0:
		shown_heat = _heat
	_heat_fx.advance(delta)
	_show_heat()


func _show_heat() -> void:
	var fx := _heat_fx
	_heat_label.text = str(floori(shown_heat))
	_goal_label.text = "/ %d℃" % floori(_heat_target)
	_heat_label.size = Vector2(0, 38)
	_goal_label.reset_size()
	var width := _heat_label.size.x + 4 + _goal_label.size.x
	var origin := Vector2(roundf((size.x - width) / 2.0), 120)
	var offset := Vector2.ZERO
	if _warning > 0:
		offset = Vector2(randf_range(-SHAKE, SHAKE), randf_range(-SHAKE, SHAKE))
	if fx.shake_left > 0:
		offset += Vector2(randf_range(-fx.shake, fx.shake), randf_range(-fx.shake, fx.shake))
	_heat_label.position = origin + offset
	_goal_label.position = origin + Vector2(_heat_label.size.x + 4, 33 - _goal_label.size.y) + offset
	_heat_label.pivot_offset = _heat_label.size / 2.0
	_heat_label.scale = Vector2.ONE * (1.0 + fx.bounce.wobble())
	# 大きさ 0 のまま小数の位置へずらすと描かれなくなるので、画面と同じ大きさにしておく。
	fx.size = size
	fx.position = offset
	fx.bar_rect.position.x = size.x / 2.0 - 80
	fx.ratio = clampf(shown_heat / _heat_target, 0, 1)
	fx.pulse = _pulse
	fx.halo_c = origin + _heat_label.pivot_offset
	fx.halo_col = Campfire.heat_color(fx.ratio, fx.tier, fx.hue_t)
	fx.halo_a = fx.bounce.flash
	fx.halo_r = (26.0 + 14.0 * (1.0 - fx.halo_a)) * (1.5 if fx.bounce.rainbow_flash else 1.0)
	var base := fx.halo_col.lerp(WARNING_COLOR, _pulse)
	_heat_label.add_theme_color_override("font_color", base.lerp(Color.WHITE, fx.halo_a))
	_goal_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.75).lerp(WARNING_COLOR, _pulse))
	fx.border = Color(1, 1, 1, 0.7).lerp(WARNING_COLOR, _pulse)
	fx.fill = base.lerp(Color.WHITE, fx.halo_a * 0.6)
	fx.queue_redraw()


func _show_warning(update_heat := true) -> void:
	var color := Color.WHITE.lerp(WARNING_COLOR, _pulse)
	if update_heat:
		_show_heat()
	_time_label.modulate = color
	_gauge_fill.bg_color = WARNING_COLOR if _warning > 0 else _time_label.get_theme_color(&"font_color")
	_edge.visible = _warning >= 2
	_edge.strength = lerpf(EDGE_MIN, EDGE_MAX, _pulse)
