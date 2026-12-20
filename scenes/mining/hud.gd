class_name Hud
extends Control
## 上の真ん中の焚き火の下に 温度 / 目標温度（0102）、右上に 残り秒数とその下の減っていくゲージ・フェーズ・スクロール倍率。フェーズクリアやカードの発動で大きな文字を流す。
## 大きな文字（0075）は右の外から左の外へ流す。PHASE は真ん中で一瞬止め、いちばん手前に出す。
## カードの発動は止まらず真ん中のあたりで半分の速さになり、流れている途中に次が来たら少し下にずらして重ねる。
## 残り秒数の左に一時停止のボタン「II」（0085）。デッキの枠の下に PRAY のボタン（#149）と、持っているランの灰、キーの札「Space」（0115）。左上にホールドの枠（#195）と、その右にデッキの枠（#150、0102。1段 DECK_COLUMNS 枠で折り返す）。
## 時間切れの警告（0053）: 温度と残り秒数の文字をカチカチのたびに赤くし、温度の文字を揺らす。段 2 で画面の縁も脈打つ。警告の間は残り秒数のゲージも赤い（0113）。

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
## ボタンと残り秒数の一番長い文字とのすき間（px）。
const PAUSE_GAP := 6.0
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
const PRAY_HEIGHT := 36.0
const PRAY_GAP := 4.0
const PRAY_DIM := 0.45
const DENY_SHAKE := 4.0
## PRAY のボタンの中のキーの札「Space」（0115）: 値段とのすき間（px）と、枠の色。
const KEY_GAP := 6.0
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
## 温度の数え上げ（0102）: 表示の数が本当の温度との差をこの割合で毎秒詰める。弾む大きさと戻る秒数。
const HEAT_CATCH_UP := 12.0
const HEAT_BOUNCE := 0.15
const HEAT_BOUNCE_SECONDS := 0.15

signal pause_pressed
signal pray_pressed

var pause_button := Button.new()
var pray_button := Button.new()
## PRAY のボタンの中の、持っているランの灰（0071）。
var pray_ash := AshCount.new()
## PRAY のボタンの中のキーの札「Space」（0115）。
var pray_key := PanelContainer.new()
var _deny_tween: Tween
var _pray_width := 0.0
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
@onready var _heat_origin := _heat_label.position
## 表示している温度と、目指す温度。弾みの残り（1 で一番大きい）。
var shown_heat := 0.0
var _heat := 0.0
var _heat_target := 100.0
var _bounce := 0.0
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
	pause_button.text = "II"
	pause_button.focus_mode = Control.FOCUS_NONE
	# Esc と同じ処理（Mining._on_pause_pressed）で鳴らすので、Audio には鳴らさせない（0099）。
	pause_button.set_meta(Audio.OWN_PRESS_SOUND, true)
	pause_button.modulate.a = PAUSE_ALPHA
	pause_button.add_theme_constant_override("h_separation", 0)
	pause_button.pressed.connect(pause_pressed.emit)
	pause_button.mouse_entered.connect(func() -> void: pause_button.modulate.a = 1.0)
	pause_button.mouse_exited.connect(func() -> void: pause_button.modulate.a = PAUSE_ALPHA)
	# 桁で動かないよう、残り秒数の一番長い文字（2桁）の左に置く。
	var font := _time_label.get_theme_font(&"font")
	var widest := font.get_string_size("残り %d秒" % WIDEST_SECONDS, HORIZONTAL_ALIGNMENT_LEFT, -1, _time_label.get_theme_font_size(&"font_size")).x
	pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_button.offset_right = _top_right.offset_right - widest - PAUSE_GAP
	pause_button.offset_left = pause_button.offset_right - PAUSE_SIZE
	add_child(pause_button)
	# ゲージは残り秒数の一番長い文字と同じ幅で、右端をそろえる。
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


## 「PRAY [灰]10 / 5 Space」: 持っている灰と1回の値段と、Space でも引けることを示すキーの札（0115）。値段は灰の部品と同じ数の色で出す。
func _make_pray_button() -> void:
	pray_button.focus_mode = Control.FOCUS_NONE
	# 灰が足りないときは断る音だけにするので、引けたときの音は Mining.pray が鳴らす（0099）。
	pray_button.set_meta(Audio.OWN_PRESS_SOUND, true)
	pray_button.pressed.connect(pray_pressed.emit)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 0)
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	var title := Label.new()
	title.text = "PRAY "
	_pray_price.text = " / %d" % Gacha.cost(1)
	_pray_price.theme_type_variation = &"Number"
	row.add_child(title)
	# 幅は灰が3桁でもはみ出さないように測る。
	row.add_child(pray_ash.setup(999))
	row.add_child(_pray_price)
	var gap := Control.new()
	gap.custom_minimum_size.x = KEY_GAP
	row.add_child(gap)
	row.add_child(pray_key)
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color.TRANSPARENT
	frame.border_color = KEY_BORDER
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(3)
	frame.content_margin_left = 3
	frame.content_margin_right = 3
	pray_key.add_theme_stylebox_override("panel", frame)
	pray_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var key := Label.new()
	key.text = "Space"
	key.theme_type_variation = &"Note"
	pray_key.add_child(key)
	for child: Control in [row, title, _pray_price, gap, pray_key, key]:
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pray_button.add_child(row)
	pray_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_pray_width = row.get_combined_minimum_size().x + 12.0
	pray_ash.show_value(0)
	add_child(pray_button)
	_place_pray_button()


## time_full はゲージのいっぱい（フェーズの始めの制限時間）。超えた分はいっぱいで止まる（0113）。
func show_state(heat: float, target: float, time_left: float, time_full: float, phase: int, scroll_rate: float, warning := 0) -> void:
	# 温度が増えたら弾ませて数え上げ、減ったとき（フェーズクリア）はすぐ合わせる（0102）。
	if heat > _heat:
		_bounce = 1.0
	elif heat < _heat:
		shown_heat = heat
	_heat = heat
	_heat_target = target
	_show_heat()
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


## 残り秒数の行と上下の真ん中をそろえる。
func _place_pause_button() -> void:
	pause_button.offset_top = _top_right.offset_top + (_time_label.get_combined_minimum_size().y - PAUSE_SIZE) / 2.0
	pause_button.offset_bottom = pause_button.offset_top + PAUSE_SIZE


## ホールドの左端にそろえ、デッキ2段分の下に固定する。数値設定で3段以上なら最後の段の下に置く（0130）。
func _place_pray_button() -> void:
	var rows := maxi(2, ceili(float(deck_view.deck.size()) / DECK_COLUMNS))
	var height := rows * (DeckView.SLOT + DeckView.LEVEL_HEIGHT + DeckView.GAP) - DeckView.GAP
	pray_button.position = Vector2(DECK_X, DECK_Y + _band_shift + height + PRAY_GAP)
	pray_button.size = Vector2(_pray_width, PRAY_HEIGHT)


## 持っているランの灰を数えて出す。1回引けなければボタンを薄くする（押せはする。押すと揺れて断る）。
func show_ash(ash: int) -> void:
	pray_ash.count_to(ash)
	# 値段は数値設定で変わる。
	_pray_price.text = " / %d" % Gacha.cost(1)
	pray_button.modulate.a = 1.0 if ash >= Gacha.cost(1) else PRAY_DIM


## 灰が足りないのに PRAY を押した。ボタンを左右に揺らす。
func deny_pray() -> void:
	if _deny_tween:
		_deny_tween.kill()
	_place_pray_button()
	var x := pray_button.position.x
	_deny_tween = pray_button.create_tween()
	for offset: float in [DENY_SHAKE, -DENY_SHAKE, DENY_SHAKE / 2.0, 0.0]:
		_deny_tween.tween_property(pray_button, "position:x", x + offset, 0.05)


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
	_pulse = move_toward(_pulse, 0.0, delta / PULSE_SECONDS)
	_count_heat(delta)
	_show_warning()


## 表示の温度を本当の温度へ近づけ、弾みを戻す（0102）。テストは直接呼ぶ。
func _count_heat(delta: float) -> void:
	shown_heat = lerpf(shown_heat, _heat, minf(1.0, HEAT_CATCH_UP * delta))
	# 残りが1度に満たなければ追いつかせる（いつまでも 1 少なく見えないように）。
	if _heat - shown_heat < 1.0:
		shown_heat = _heat
	_bounce = move_toward(_bounce, 0.0, delta / HEAT_BOUNCE_SECONDS)
	_show_heat()


func _show_heat() -> void:
	_heat_label.text = "%d / %d℃" % [floori(shown_heat), floori(_heat_target)]
	_heat_label.pivot_offset = _heat_label.size / 2.0
	_heat_label.scale = Vector2.ONE * (1.0 + HEAT_BOUNCE * _bounce)


func _show_warning() -> void:
	var color := Color.WHITE.lerp(WARNING_COLOR, _pulse)
	_heat_label.modulate = color
	_time_label.modulate = color
	_gauge_fill.bg_color = WARNING_COLOR if _warning > 0 else _time_label.get_theme_color(&"font_color")
	# 温度は焚き火の下で、画面の横の真ん中にそろえる（0102）。ウィンドウが横に広いときも真ん中。
	_heat_label.position = Vector2(roundf((size.x - _heat_label.size.x) / 2.0), _heat_origin.y)
	if _warning > 0:
		_heat_label.position += Vector2(randf_range(-SHAKE, SHAKE), randf_range(-SHAKE, SHAKE))
	_edge.visible = _warning >= 2
	_edge.strength = lerpf(EDGE_MIN, EDGE_MAX, _pulse)
