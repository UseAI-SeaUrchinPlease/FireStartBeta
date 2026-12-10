class_name Hud
extends Control
## 左上に 温度 / 目標温度、右上に 残り秒数・フェーズ・スクロール倍率。フェーズクリアやカードの発動で大きな文字を出す。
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

signal pause_pressed

var pause_button := Button.new()

@onready var _heat_label: Label = %HeatLabel
@onready var _time_label: Label = %TimeLabel
@onready var _phase_label: Label = %PhaseLabel
@onready var _scroll_label: Label = %ScrollLabel
@onready var _banner: Label = %Banner
@onready var _banner_sub: Label = %BannerSub
@onready var _edge: WarningEdge = %WarningEdge
@onready var _heat_origin := _heat_label.position
@onready var _top_right: Control = $TopRight
@onready var _top_right_offsets := Vector2(_top_right.offset_top, _top_right.offset_bottom)

var _banner_tween: Tween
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


func show_phase(phase: int) -> void:
	show_banner("PHASE %d" % phase)


## 後から出たもので上書きする。
func show_banner(title: String, subtitle := "", seconds := 0.8) -> void:
	_banner.text = title
	_banner_sub.text = subtitle
	# 前の文字の消える動きが新しい文字を消さないように止める。
	if _banner_tween:
		_banner_tween.kill()
	_banner.modulate.a = 1.0
	_banner_sub.modulate.a = 1.0
	_banner_tween = create_tween()
	_banner_tween.tween_interval(seconds)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.4)
	_banner_tween.parallel().tween_property(_banner_sub, "modulate:a", 0.0, 0.4)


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
