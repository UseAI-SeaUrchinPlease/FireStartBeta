class_name Campfire
extends Node2D
## ラン画面の上の真ん中の焚き火（0087、0102）。炎は参考の「ドット炎」の描き方で、シェーダー（campfire.gdshader）が1ドットずつ描く。
## 火の大きさ（0 = ロウソク、1 = 山火事）は目標温度に対する割合と温度の入る勢いで決まり（いちばん上は 0.75）、12fps のコマ送りで動く。
## 勢いが一定のペースの2倍を超えると金の帯、3倍以上で虹の帯を炎と火花に重ねる（0.5秒で切り替える）。
## 手応え（0076）: 素材が着くたびに炎がはね、火花がはじけ、入った温度を「+12℃」とまとめて上に出す。
## 金・虹に入った瞬間は火が一瞬大きくなる。

const SHADER := preload("res://scenes/mining/campfire.gdshader")
## 土台（組んだ丸太と熾火）の絵。tools/make_campfire.gd で作る（0049）。
const BASE_TEXTURE := preload("res://images/campfire.png")
## 土台を描く範囲。1点 = 1px、下の端は y = +12。炎の根元は y = 0。
const BASE_RECT := Rect2(-20, -4, 40, 16)
## 勢いがこの倍率で金になり、RAINBOW_MOMENTUM で虹になる。
const GOLD_MOMENTUM := 2.0
const RAINBOW_MOMENTUM := 3.0
## 火の大きさ = SIZE_FLOOR + SIZE_PER_RATIO × 割合 + SIZE_PER_PACE × 勢いの伸び（勢い 1 で 0、3 で 1）。上限 1。
const SIZE_FLOOR := 0.1
const SIZE_PER_RATIO := 0.35
const SIZE_PER_PACE := 0.3
## 毎秒この割合で目標の大きさへ寄せる（急に跳ねない）。
const GROWTH_EASE := 4.0
## 着いたときのはね（火の大きさに足す量）と戻る秒数。金・虹に入った瞬間に足す量と戻る秒数。
const BUMP := 0.05
const BUMP_SECONDS := 0.25
const BLAZE_BUMP := 0.15
const BLAZE_SECONDS := 0.5
## 金・虹の帯に切り替える秒数。
const TINT_SECONDS := 0.5
## コマ送りの1コマ（12fps）。
const STEP := 1.0 / 12.0
## 炎を描く四角（ドット）: 根元の真ん中から左右 192・上 144・下 96。炎は丸太の中央から横へ垂れる（0158）。シェーダーの DOTS・ROOT と同じ。
const FIRE_DOTS := Vector2(384, 240)
const FIRE_ROOT := Vector2(192, 144)
## 火花: この大きさから出始める。色は 白黄 → 黄 → 橙、この数のコマで消える。はじける火花の数。
const SPARKS_FROM := 0.35
const SPARK_COLORS: Array[Color] = [Color("fff2a8"), Color("ffc531"), Color("f2761f")]
const SPARK_LIFE := 34
const FEED_SPARKS := 3
## 金の帯の3色（シェーダーの shine と同じ）と虹の7色（参考の Rainbow Mode）。火花に同じ掛け方をする。
const SHINE: Array[Color] = [Color("ffc628"), Color("fff6d8"), Color("e0961a")]
const RAIN: Array[Color] = [Color("ff3b5c"), Color("ff9a2e"), Color("ffe93b"), Color("3ee86a"), Color("31d6ff"), Color("4a6bff"), Color("c04bff")]
## 入った温度の数字: 次が着くまでこの秒数待ってから、上へ浮いて消える。画面の上からはみ出すならここで止める。
const POP_HOLD := 0.6
const POP_RISE := 12.0
const POP_FADE := 0.4
const POP_TOP := 8.0

const FLAME := Color("ffb040")
const NEAR := Color("ffe27a")


static func heat_color(ratio: float, tier: int, hue: float) -> Color:
	if tier == 2:
		return Color.from_hsv(fposmod(hue, 1.0), 0.55, 1.0)
	if tier == 1:
		return Color("ffd24a")
	return NEAR if ratio >= 0.8 else FLAME


## 温度と「+N℃」の弾みと白い光。続けて増えても強い方を残す。
class HeatBounce:
	var amp := 0.0
	var duration := 1.0
	var elapsed := 0.0
	var flash := 0.0
	var fade := 0.0
	var rainbow_flash := false

	func envelope() -> float:
		return amp * exp(-4.0 * elapsed / duration) if elapsed < duration else 0.0

	func start(k: float, tier: int, pop := false) -> void:
		var strength: float = (0.8 * k if pop else lerpf(0.2, 0.9, k)) * [1.0, 1.25, 1.55][tier]
		if strength > envelope():
			amp = strength
			elapsed = 0.0
			duration = 0.45 if pop else lerpf(0.25, 0.6, k) * (1.15 if tier == 2 else 1.0)
		var light := lerpf(0.5, 1.0, k)
		if light >= flash:
			flash = light
			fade = light / lerpf(0.2, 0.4, k)
			rainbow_flash = tier == 2

	func advance(delta: float) -> void:
		elapsed += delta
		flash = maxf(0.0, flash - delta * fade)

	func wobble() -> float:
		return envelope() * cos(9.0 * elapsed / duration)


var ratio := 0.0:
	set(value):
		ratio = clampf(value, 0.0, 1.0)
## 直近の温度の入る勢い。1 が一定のペース（Mining.momentum）。
var momentum := 0.0
## 火の大きさを固定する（タイトル）。負なら割合と勢いで決める。
var fixed_size := -1.0
## 1ドットの画面の px。タイトルは焚き火ごと2倍にするので 1 にする。
var dot := 2.0
## 寄せたあとの火の大きさ（はねを足す前）。テストが見る。
var fire_size := SIZE_FLOOR
## 金・虹の帯の重み（0〜1）。テストが見る。
var gold := 0.0
var rainbow := 0.0
## 温度表示と同じ炎の段・目標・数え上げ中の割合（0166）。
var tier := 0
var target := 100.0
var pop_ratio := 0.0
var _pop_bounce := HeatBounce.new()
var _pop_y := 0.0
var _hue := 0.0
## まとめて出している温度。テストが見る。
var pop_total := 0.0
var pop := Label.new()

var _fire := ColorRect.new()
var _material := ShaderMaterial.new()
## 丸太と火花。炎より手前に描く（炎の根元は丸太の後ろ。0049）。
var _front := Node2D.new()
var _sparks: Array[Dictionary] = []
var _t := 0.0
var _scroll := 0.0
var _pulse := 0.0
var _wait := 0.0
var _bump := 0.0
var _blaze := 0.0
var _pop_left := 0.0
var _pop_tween: Tween
var lit := true:
	set(value):
		lit = value
		_fire.visible = lit
		_front.queue_redraw()


func _ready() -> void:
	_material.shader = SHADER
	_fire.material = _material
	_fire.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fire)
	_front.draw.connect(_draw_front)
	add_child(_front)
	pop.theme_type_variation = &"Number"
	pop.add_theme_color_override("font_outline_color", Color.BLACK)
	pop.add_theme_constant_override("outline_size", 6)
	pop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pop.hide()
	add_child(pop)
	_step()


## 大きさと帯を、寄せずにすぐ今の目標にそろえる（タイトルが開くたびにロウソクから育たないように）。
func settle() -> void:
	fire_size = _target_size()
	gold = _tint_target(GOLD_MOMENTUM)
	rainbow = _tint_target(RAINBOW_MOMENTUM)
	_step()


## 割合と勢いから決まる火の大きさ（0〜1）。
static func size_for(value: float, pace: float) -> float:
	return minf(1.0, SIZE_FLOOR + SIZE_PER_RATIO * clampf(value, 0.0, 1.0) + SIZE_PER_PACE * clampf((pace - 1.0) / 2.0, 0.0, 1.0))


## 炎に見せている大きさ（はねと入った瞬間を足したもの）。
func shown_size() -> float:
	return minf(1.0, fire_size + BUMP * _bump + BLAZE_BUMP * _blaze)


## 素材が着いた。炎をはねさせ、火花をはじけさせ、入った温度を数字に足す。
func feed(amount: float) -> void:
	bump()
	var height := minf(_height(shown_size()), _top_dots() / 1.2)
	if _pop_tween:
		_pop_tween.kill()
	if _pop_left <= 0.0:
		pop_total = 0.0
	pop_total += amount
	_pop_left = POP_HOLD
	pop.text = "+%d℃" % roundi(pop_total)
	pop.reset_size()
	pop.position = Vector2(-pop.size.x / 2.0, maxf(-height * dot - pop.size.y - 4.0, _local_top()))
	_pop_y = pop.position.y
	pop.modulate.a = 1.0
	pop.scale = Vector2.ONE
	pop.pivot_offset = pop.size / 2.0
	pop.show()
	_pop_bounce.start(clampf(amount / target / 0.3, 0, 1), tier, true)
	_update_pop()


func _update_pop() -> void:
	var color := heat_color(pop_ratio, tier, _hue)
	pop.add_theme_color_override("font_color", color.lerp(Color.WHITE, _pop_bounce.flash))
	var width := get_viewport_rect().size.x
	var scale_factor := minf(1.0 + _pop_bounce.wobble(), (width - 8) / pop.size.x)
	pop.scale = Vector2.ONE * scale_factor
	var margin := pop.size.x * scale_factor / 2.0 + 4
	var x := get_global_transform_with_canvas().origin.x
	pop.position.x = clampf(x, margin, width - margin) - x - pop.size.x / 2.0
	# 弾んで大きくなっても、上の端が画面の上の余白より上へ出ないように下げる。
	if _pop_bounce.envelope() > 0.0:
		pop.position.y = maxf(_pop_y, _local_top() + pop.size.y * (scale_factor - 1.0) / 2.0)


## 炎をはねさせ、火花をはじけさせる。タイトルは数字を出さずにこれだけ呼ぶ（0089）。
func bump() -> void:
	_bump = 1.0
	var height := minf(_height(shown_size()), _top_dots() / 1.2)
	for i in FEED_SPARKS:
		_sparks.append({"x": randf_range(-6.0, 6.0), "y": -height * 0.5, "v": randf_range(2.5, 4.0), "dx": randf_range(-1.5, 1.5), "a": 0})


## 金・虹に入った瞬間。火を一瞬大きくする。
func blaze() -> void:
	_blaze = 1.0


func _process(delta: float) -> void:
	_hue = fposmod(_hue + delta * 1.2, 1.0)
	if not lit:
		return
	# 画面の揺れは毎フレーム根元を動かすので、上限はコマ送りを待たずに合わせる。
	_material.set_shader_parameter("top_dots", _top_dots())
	fire_size = lerpf(fire_size, _target_size(), minf(1.0, GROWTH_EASE * delta))
	gold = move_toward(gold, _tint_target(GOLD_MOMENTUM), delta / TINT_SECONDS)
	rainbow = move_toward(rainbow, _tint_target(RAINBOW_MOMENTUM), delta / TINT_SECONDS)
	_bump = move_toward(_bump, 0.0, delta / BUMP_SECONDS)
	_blaze = move_toward(_blaze, 0.0, delta / BLAZE_SECONDS)
	if pop.visible:
		_pop_bounce.advance(delta)
		_update_pop()
	if _pop_left > 0.0:
		_pop_left -= delta
		if _pop_left <= 0.0:
			_float_pop()
	_wait -= delta
	while _wait <= 0.0:
		_wait += STEP
		_step()


func _target_size() -> float:
	return fixed_size if fixed_size >= 0.0 else size_for(ratio, momentum)


## 金は勢いが金から虹の手前まで、虹は虹から上で 1。
func _tint_target(from: float) -> float:
	if from == GOLD_MOMENTUM:
		return 1.0 if momentum > GOLD_MOMENTUM and momentum < RAINBOW_MOMENTUM else 0.0
	return 1.0 if momentum >= RAINBOW_MOMENTUM else 0.0


## 1コマ進める: 炎の時間を進めてシェーダーに渡し、火花を出して動かす（参考のコマ送り）。
func _step() -> void:
	var size := shown_size()
	var height := _height(size)
	var width := 3.0 * pow(40.0, size)
	var r := sqrt(height / 74.0)
	_t += STEP
	_scroll += 46.0 * r * STEP
	_pulse += minf(24.0, 9.0 / r) * STEP
	_fire.position = -FIRE_ROOT * dot
	_fire.size = FIRE_DOTS * dot
	_material.set_shader_parameter("fire_size", size)
	_material.set_shader_parameter("top_dots", _top_dots())
	_material.set_shader_parameter("bottom_dots", BASE_RECT.get_center().y / dot)
	_material.set_shader_parameter("log_half", BASE_RECT.size.x / 2.0 / dot)
	_material.set_shader_parameter("log_bottom", BASE_RECT.end.y / dot)
	_material.set_shader_parameter("t", _t)
	_material.set_shader_parameter("scroll", _scroll)
	_material.set_shader_parameter("pulse", _pulse)
	_material.set_shader_parameter("gold", gold)
	_material.set_shader_parameter("rainbow", rainbow)
	var rate := clampf((size - SPARKS_FROM) / (1.0 - SPARKS_FROM), 0.0, 1.0) * 5.0
	for i in floori(rate + randf()):
		_sparks.append({"x": (randf() - 0.5) * minf(190.0, width * 1.6), "y": -height * (0.3 + randf() * 0.5), "v": 1.0 + randf() * 1.8, "dx": 0.0, "a": 0})
	for spark in _sparks:
		spark.a += 1
		spark.y -= spark.v
		spark.x += sin(spark.a * 0.4 + spark.v * 9.0) * 0.9 + spark.dx
	_sparks.assign(_sparks.filter(func(spark: Dictionary) -> bool: return spark.y > -FIRE_ROOT.y and spark.a < SPARK_LIFE))
	_front.queue_redraw()


## 火の大きさの炎の高さ（ドット）。
static func _height(size: float) -> float:
	return 10.0 * pow(9.5, size)


func _draw_front() -> void:
	_front.draw_texture_rect(BASE_TEXTURE, BASE_RECT, false)
	if not lit:
		return
	for spark in _sparks:
		var color: Color = SPARK_COLORS[0] if spark.a < 10 else SPARK_COLORS[1] if spark.a < 22 else SPARK_COLORS[2]
		var at := Vector2(roundf(spark.x), roundf(spark.y))
		_front.draw_rect(Rect2(at * dot, Vector2(dot, dot)), _tinted(color, at))


## 火花の色に、シェーダーと同じ掛け方で金・虹の帯を重ねる。at は根元から見たドットの位置。
func _tinted(color: Color, at: Vector2) -> Color:
	if gold <= 0.0 and rainbow <= 0.0:
		return color
	# シェーダーは参考の絵の座標（根元が x 96・y 116）で帯を流すので、同じ所にそろえる。
	var q := fposmod(floorf((at.x + 96.0 + (at.y + 116.0) * 0.6 + _t * 60.0) / 126.0 * 128.0), 128.0) / 128.0
	var out := color
	if gold > 0.0:
		out = out.lerp(_overlay(color, _band(SHINE, q)), gold)
	if rainbow > 0.0:
		out = out.lerp(_overlay(color, _band(RAIN, q)), rainbow)
	return out


static func _band(colors: Array[Color], q: float) -> Color:
	var p := q * colors.size()
	var i := floori(p)
	return colors[i].lerp(colors[(i + 1) % colors.size()], p - i)


## 参考の Rainbow Mode の掛け方: 白黒に寄せ（0.75）、b をオーバーレイし（1.0）、彩度を上げ（1.45）、b を少し足す（0.21）。
static func _overlay(c: Color, b: Color) -> Color:
	var gray := 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
	var m: Array[float] = []
	for j in 3:
		var w := lerpf(c[j], gray, 0.75)
		m.append(2.0 * w * b[j] if w < 0.5 else 1.0 - 2.0 * (1.0 - w) * (1.0 - b[j]))
	var l := 0.299 * m[0] + 0.587 * m[1] + 0.114 * m[2]
	return Color(
		minf(1.0, clampf(l + (m[0] - l) * 1.45, 0.0, 1.0) + 0.21 * b.r),
		minf(1.0, clampf(l + (m[1] - l) * 1.45, 0.0, 1.0) + 0.21 * b.g),
		minf(1.0, clampf(l + (m[2] - l) * 1.45, 0.0, 1.0) + 0.21 * b.b))


func _top_dots() -> float:
	return clampf(-_local_top() / dot, 1.0, FIRE_ROOT.y)


## 画面の上の端から POP_TOP 下の高さ（この焚き火から見た y）。
func _local_top() -> float:
	return (get_global_transform_with_canvas().affine_inverse() * Vector2(0, POP_TOP)).y


## 次が来なくなった数字を、上へ浮かせて消す。
func _float_pop() -> void:
	_pop_tween = pop.create_tween()
	_pop_tween.tween_property(pop, "position:y", pop.position.y - POP_RISE, POP_FADE)
	_pop_tween.parallel().tween_property(pop, "modulate:a", 0.0, POP_FADE)
	_pop_tween.tween_callback(pop.hide)
