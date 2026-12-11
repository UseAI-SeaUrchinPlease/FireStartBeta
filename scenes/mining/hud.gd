class_name Hud
extends Control
## 左上に 温度 / 目標温度、右上に 残り秒数・フェーズ・スクロール倍率。フェーズクリアやカードの発動で大きな文字を流す。
## 大きな文字（0075）は右の外から左の外へ流す。PHASE は真ん中で一瞬止め、いちばん手前に出す。
## カードの発動は止まらず真ん中のあたりで半分の速さになり、流れている途中に次が来たら少し下にずらして重ねる。
## 残り秒数の左に一時停止のボタン「II」（0085）。
## 時間切れの警告（0053）: 温度と残り秒数の文字をカチカチのたびに赤くし、温度の文字を揺らす。段 2 で画面の縁も脈打つ。

## 警告の赤（キャラの挟まれと同じ）。
const WARNING_COLOR := Color("ff4040")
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
const STACK_ROWS := 2

signal pause_pressed

var pause_button := Button.new()

@onready var _heat_label: Label = %HeatLabel
@onready var _time_label: Label = %TimeLabel
@onready var _phase_label: Label = %PhaseLabel
@onready var _scroll_label: Label = %ScrollLabel
@onready var _edge: WarningEdge = %WarningEdge
@onready var _heat_origin := _heat_label.position
@onready var _top_right: Control = $TopRight
@onready var _top_right_offsets := Vector2(_top_right.offset_top, _top_right.offset_bottom)

## 流れている大きな文字。テストが見る。
var phase_banner: Control
var card_banners: Array[Control] = []
var _warning := 0
var _pulse := 0.0


func _ready() -> void:
	pause_button.text = "II"
	pause_button.focus_mode = Control.FOCUS_NONE
	pause_button.modulate.a = PAUSE_ALPHA
	pause_button.add_theme_constant_override("h_separation", 0)
	pause_button.pressed.connect(pause_pressed.emit)
	pause_button.mouse_entered.connect(func() -> void: pause_button.modulate.a = 1.0)
	pause_button.mouse_exited.connect(func() -> void: pause_button.modulate.a = PAUSE_ALPHA)
	# 桁で動かないよう、残り秒数の一番長い文字（砂時計の上限）の左に置く。
	var font := _time_label.get_theme_font(&"font")
	var widest := font.get_string_size("残り %d秒" % ceili(Mining.SAND_LIMIT), HORIZONTAL_ALIGNMENT_LEFT, -1, _time_label.get_theme_font_size(&"font_size")).x
	pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_button.offset_right = _top_right.offset_right - widest - PAUSE_GAP
	pause_button.offset_left = pause_button.offset_right - PAUSE_SIZE
	add_child(pause_button)
	_place_pause_button()


func show_state(heat: float, target: float, time_left: float, phase: int, scroll_rate: float, warning := 0) -> void:
	_heat_label.text = "%d / %d℃" % [floori(heat), floori(target)]
	_time_label.text = "残り %d秒" % ceili(maxf(time_left, 0.0))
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


## 数値設定の赤い帯（0059）が出ている間、帯と重なる右上の文字を帯の下へずらす。
func shift_for_band(shown: bool) -> void:
	var shift := TuningBand.HEIGHT if shown else 0.0
	_top_right.offset_top = _top_right_offsets.x + shift
	_top_right.offset_bottom = _top_right_offsets.y + shift
	_place_pause_button()


## 残り秒数の行と上下の真ん中をそろえる。
func _place_pause_button() -> void:
	pause_button.offset_top = _top_right.offset_top + (_time_label.get_combined_minimum_size().y - PAUSE_SIZE) / 2.0
	pause_button.offset_bottom = pause_button.offset_top + PAUSE_SIZE


## PHASE は前の PHASE を消して出し直し、いちばん手前に置く。
func show_phase(phase: int) -> void:
	if is_instance_valid(phase_banner):
		phase_banner.queue_free()
	phase_banner = _make_banner("PHASE %d" % phase, "", &"BigHeading")
	phase_banner.z_index = 1
	phase_banner.position.y = BANNER_Y
	var width := size.x
	var tween := phase_banner.create_tween()
	tween.tween_property(phase_banner, "position:x", (width - phase_banner.size.x) / 2.0, PHASE_IN).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_interval(PHASE_HOLD)
	tween.tween_property(phase_banner, "position:x", -phase_banner.size.x, PHASE_OUT).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(phase_banner.queue_free)
	phase_banner.set_meta("tween", tween)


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
	_show_warning()


func _show_warning() -> void:
	var color := Color.WHITE.lerp(WARNING_COLOR, _pulse)
	_heat_label.modulate = color
	_time_label.modulate = color
	_heat_label.position = _heat_origin
	if _warning > 0:
		_heat_label.position += Vector2(randf_range(-SHAKE, SHAKE), randf_range(-SHAKE, SHAKE))
	_edge.visible = _warning >= 2
	_edge.strength = lerpf(EDGE_MIN, EDGE_MAX, _pulse)
