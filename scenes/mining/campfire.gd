class_name Campfire
extends Node2D
## 左上の焚き火。炎の色は目標温度に対する割合で 赤 → 橙 → 黄 → 白 と変わる（試作の表の 0〜0.85 に白を足した）。
## 温度の入る勢いが一定のペースの2倍を超えると金に寄り、3倍を超えると虹になる。炎から火花が上がる。
## 手応え（0076）: 勢いで炎が最大 1.5倍まで大きくなる。素材が着くたびに炎がはね、火花がはじけ、
## 入った温度を「+12℃」とまとめて上に出す。金・虹に入った瞬間は焚き火のまわりが光る。
## 金・虹の炎の後ろには段の光を出す（0086）。

const FLAME_STOPS: Array[float] = [0.0, 0.3, 0.6, 0.85, 1.0]
const FLAME_COLORS: Array[Color] = [
	Color("c82d16"), Color("ff6e1c"), Color("ffb032"), Color("ffde5a"), Color("fffaeb"),
]
## 土台（組んだ丸太と熾火）の絵。tools/make_campfire.gd で作る（0049）。
const BASE_TEXTURE := preload("res://images/campfire.png")
## 土台を描く範囲。1点 = 1px、下の端は y = +4。
const BASE_RECT := Rect2(-20, -12, 40, 16)
## 勢いがこの倍率で金になり始め、RAINBOW_MOMENTUM で虹になる。
const GOLD_MOMENTUM := 2.0
const RAINBOW_MOMENTUM := 3.0
const GOLD_COLOR := Color("ffc628")
## 虹の色相が回る速さ（回転/秒。試作の 160°/秒）。
const RAINBOW_SPEED := 160.0 / 360.0
## 段の光（0086）: 中心が明るい楕円を重ね、段の境を見せる。炎がいちばん育ったとき（MAX_GROWTH）の大きさと中心。
## 横は温度の文字にかからない幅にとどめ、上へ伸ばす。炎の育ち方で伸び縮みし、炎に対する大きさをそろえる。
const GLOW_RADII := Vector2(30, 56)
const GLOW_CENTER := Vector2(0, -52)
const GLOW_STEPS := 4
## 1段ごとに小さくする割合と、1段の不透明度（重なって中心ほど濃い）。
const GLOW_STEP_SHRINK := 0.22
const GLOW_STEP_ALPHA := 0.16
## 虹は段ごとに色相をずらし、外から内へ虹の帯にする。
const GLOW_RAINBOW_HUE_STEP := 0.12
## 脈: 金はゆっくり小さく、虹は速く大きく。[速さ（ラジアン/秒）, 振れ幅]
const GLOW_PULSE_GOLD := Vector2(2.0, 0.04)
const GLOW_PULSE_RAINBOW := Vector2(6.0, 0.08)
## 入った瞬間は、下の端をそのままに上へこの割合だけ伸ばす。
const GLOW_BURST_STRETCH := 0.25
const SPARK_SECONDS := 0.8
## 勢い 1 で 1 倍、3 で 1.5 倍の大きさ。毎秒この割合で目標へ寄せる（急に跳ねない）。
const MAX_GROWTH := 1.5
const GROWTH_EASE := 4.0
## 着いたときのはね（炎の高さに足す割合）と、戻る秒数。はじける火花の数。
const BUMP := 0.18
const BUMP_SECONDS := 0.15
const FEED_SPARKS := 3
## 入った温度の数字: 次が着くまでこの秒数待ってから、上へ浮いて消える。
const POP_HOLD := 0.6
const POP_RISE := 12.0
const POP_FADE := 0.4
const POP_COLOR := Color("ffe27a")
## 金・虹に入った瞬間の光の秒数。
const LIGHT_SECONDS := 0.4
## 炎の形（0076）: 色の違う炎を重ね（外から 暗い → 明るい）、縁を揺らし、先を舌のように伸ばす。
## [幅の半分（px）, 高さの割合, 明るさ（負は暗く）]
const LAYERS: Array[Array] = [[17.0, 1.0, -0.25], [13.0, 0.85, 0.0], [9.0, 0.65, 0.3], [4.5, 0.4, 0.75]]
## 縁の点の数。大きくなるほど増やして、拡大しても形が荒く見えないようにする。
const EDGE_POINTS := 10
const EDGE_POINTS_PER_GROWTH := 16
## 勢いで大きくなったら、左右に小さな炎（舌）を足して細かさを保つ。
const SIDE_FLAMES_FROM := 1.15

var ratio := 0.0:
	set(value):
		ratio = clampf(value, 0.0, 1.0)
		queue_redraw()
## 直近の温度の入る勢い。1 が一定のペース（Mining.momentum）。
var momentum := 0.0
## 勢いで炎を大きくするか。タイトルの焚き火（勢い 3・2倍）は大きくしない。
var grows := true
## 今の大きさの倍率（勢いで 1〜1.5）。テストが見る。
var growth := 1.0
## まとめて出している温度。テストが見る。
var pop_total := 0.0
var pop := Label.new()

var _time := 0.0
var _spark_wait := 0.0
var _sparks: Array[Dictionary] = []
var _bump := 0.0
var _pop_left := 0.0
var _pop_tween: Tween
var _light_color := Color.TRANSPARENT
var _light_left := 0.0
var _noise := FastNoiseLite.new()


func _ready() -> void:
	pop.theme_type_variation = &"Number"
	pop.add_theme_color_override("font_color", POP_COLOR)
	pop.add_theme_color_override("font_outline_color", Color.BLACK)
	pop.add_theme_constant_override("outline_size", 4)
	pop.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pop.hide()
	add_child(pop)


## 素材が着いた。炎をはねさせ、火花をはじけさせ、入った温度を数字に足す。
func feed(amount: float) -> void:
	_bump = 1.0
	for i in FEED_SPARKS:
		_add_spark(Vector2(randf_range(-30.0, 30.0), randf_range(-90.0, -50.0)))
	if _pop_tween:
		_pop_tween.kill()
	if _pop_left <= 0.0:
		pop_total = 0.0
	pop_total += amount
	_pop_left = POP_HOLD
	pop.text = "+%d℃" % roundi(pop_total)
	pop.reset_size()
	pop.position = Vector2(-pop.size.x / 2.0, -_flame_height() - pop.size.y - 4.0)
	pop.modulate.a = 1.0
	pop.scale = Vector2.ONE
	pop.pivot_offset = pop.size / 2.0
	pop.show()
	# 足されたら少し弾む。
	_pop_tween = pop.create_tween()
	pop.scale = Vector2(1.2, 1.2)
	_pop_tween.tween_property(pop, "scale", Vector2.ONE, 0.12)


## 金・虹に入った瞬間の光。段の光を上へ伸ばして明るくする（0086）。strength は明るくする強さ。
func flash(color: Color, strength: float) -> void:
	_light_color = Color(color, strength)
	_light_left = LIGHT_SECONDS


static func flame_color(value: float) -> Color:
	var r := clampf(value, 0.0, 1.0)
	for i in range(1, FLAME_STOPS.size()):
		if r <= FLAME_STOPS[i]:
			return FLAME_COLORS[i - 1].lerp(FLAME_COLORS[i], inverse_lerp(FLAME_STOPS[i - 1], FLAME_STOPS[i], r))
	return FLAME_COLORS[-1]


## 割合の色に勢いの金・虹を重ねた色。time は虹の色相を回すのに使う。
static func blaze_color(value: float, pace: float, time: float) -> Color:
	if pace >= RAINBOW_MOMENTUM:
		return Color.from_hsv(fposmod(time * RAINBOW_SPEED, 1.0), 0.65, 1.0)
	var base := flame_color(value)
	if pace <= GOLD_MOMENTUM:
		return base
	return base.lerp(GOLD_COLOR, inverse_lerp(GOLD_MOMENTUM, RAINBOW_MOMENTUM, pace))


func _process(delta: float) -> void:
	_time += delta
	_spark_wait -= delta
	var target := lerpf(1.0, MAX_GROWTH, clampf((momentum - 1.0) / 2.0, 0.0, 1.0)) if grows else 1.0
	growth = lerpf(growth, target, minf(1.0, GROWTH_EASE * delta))
	_bump = move_toward(_bump, 0.0, delta / BUMP_SECONDS)
	_light_left = maxf(_light_left - delta, 0.0)
	if _pop_left > 0.0:
		_pop_left -= delta
		if _pop_left <= 0.0:
			_float_pop()
	# 端数を持ち越して、1フレームに何個でも出す（60fps でも多いほど増える）。
	while _spark_wait <= 0.0:
		_spark_wait += 1.0 / (4.0 + 16.0 * ratio + 12.0 * maxf(0.0, momentum - 1.0))
		_add_spark(Vector2(randf_range(-12.0, 12.0), randf_range(-70.0, -40.0)))
	for spark in _sparks:
		spark.t += delta
		spark.position += spark.velocity * delta
	_sparks.assign(_sparks.filter(func(spark: Dictionary) -> bool: return spark.t < SPARK_SECONDS))
	queue_redraw()


func _draw() -> void:
	var color := blaze_color(ratio, momentum, _time)
	# 入った瞬間の光は、勢いがすぐ落ちても最後まで見せる。
	if momentum > GOLD_MOMENTUM or _light_left > 0.0:
		_draw_glow(color)
	var height := _flame_height() + sin(_time * 12.0) * 2.0
	var side := clampf((growth - SIDE_FLAMES_FROM) / (MAX_GROWTH - SIDE_FLAMES_FROM), 0.0, 1.0)
	if side > 0.0:
		for x in [-1.0, 1.0]:
			_draw_flame(Vector2(x * 11.0 * growth, 0), 0.4 * growth, height * 0.45 * side, color, x * 5.0, LAYERS.size() - 1)
	_draw_flame(Vector2.ZERO, growth, height, color, 0.0, LAYERS.size())
	# 炎の根元は丸太の後ろに隠す（キービジュアルと同じ重なり）。
	draw_texture_rect(BASE_TEXTURE, BASE_RECT, false)
	for spark in _sparks:
		var spark_color := color.lightened(0.3)
		spark_color.a = 1.0 - spark.t / SPARK_SECONDS
		draw_rect(Rect2(spark.position - Vector2(1, 1), Vector2(2, 2)), spark_color)


## 金・虹の炎の後ろの段の光（0086）。金は勢い 2→3 で濃くなり、虹は段ごとに色相をずらす。
## 入った瞬間（flash）は上へ伸びて明るくなり、LIGHT_SECONDS で戻る。
func _draw_glow(color: Color) -> void:
	var rainbow := momentum >= RAINBOW_MOMENTUM
	var strength := 1.0 if rainbow else clampf(inverse_lerp(GOLD_MOMENTUM, RAINBOW_MOMENTUM, momentum), 0.2, 1.0)
	var pulse := GLOW_PULSE_RAINBOW if rainbow else GLOW_PULSE_GOLD
	var fit := growth / MAX_GROWTH
	var size := GLOW_RADII * fit * (1.0 + pulse.y * sin(_time * pulse.x))
	var burst := _light_left / LIGHT_SECONDS
	for step in GLOW_STEPS:
		var radii := size * (1.0 - step * GLOW_STEP_SHRINK)
		var stretched := Vector2(radii.x, radii.y * (1.0 + GLOW_BURST_STRETCH * burst))
		# 下の端をそろえたまま上へ伸ばす。
		var center := GLOW_CENTER * fit + Vector2(0, radii.y - stretched.y)
		var light := color.lightened(0.2)
		if rainbow:
			light = Color.from_hsv(fposmod(_time * RAINBOW_SPEED + step * GLOW_RAINBOW_HUE_STEP, 1.0), 0.65, 1.0)
		light = light.lerp(_light_color, burst * 0.5)
		light.a = GLOW_STEP_ALPHA * strength + _light_color.a * 0.5 * burst
		draw_colored_polygon(_ellipse(center, stretched), light)


static func _ellipse(center: Vector2, radii: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 32:
		points.append(center + Vector2.from_angle(TAU * i / 32) * radii)
	return points


## 割合の高さに、勢いの大きさとはねを掛けたもの。
func _flame_height() -> float:
	return (30.0 + 24.0 * ratio) * growth * (1.0 + BUMP * _bump)


func _add_spark(velocity: Vector2) -> void:
	_sparks.append({"position": Vector2(randf_range(-10.0, 10.0), -12.0), "velocity": velocity, "t": 0.0})


## 次が来なくなった数字を、上へ浮かせて消す。
func _float_pop() -> void:
	_pop_tween = pop.create_tween()
	_pop_tween.tween_property(pop, "position:y", pop.position.y - POP_RISE, POP_FADE)
	_pop_tween.parallel().tween_property(pop, "modulate:a", 0.0, POP_FADE)
	_pop_tween.tween_callback(pop.hide)


## 炎を重ねて描く。width は層の幅に掛ける倍率（左右の小さな炎は小さな値）。seed で揺れをずらす。
func _draw_flame(origin: Vector2, width: float, height: float, color: Color, seed: float, layers: int) -> void:
	for i in layers:
		var layer: Array = LAYERS[i]
		var shade: Color = color.lightened(layer[2]) if layer[2] >= 0.0 else color.darkened(-layer[2])
		draw_colored_polygon(_flame(origin, layer[0] * width, height * layer[1], seed + i * 7.0), shade)


## 炎の1枚: 根元は太く上へ細くなり、縁は上ほど大きく揺れ、先が舌のように伸びる。
func _flame(origin: Vector2, half_width: float, height: float, seed: float) -> PackedVector2Array:
	var points := maxi(EDGE_POINTS, EDGE_POINTS + roundi(EDGE_POINTS_PER_GROWTH * (growth - 1.0)))
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	# 左右の縁は同じだけ揺らす（縁どうしが交わると描けない）。いちばん上は先の点に任せ、縁は1つ手前まで。
	for i in points:
		var t := float(i) / points
		var width := half_width * sqrt(1.0 - t) * (1.0 - 0.3 * t)
		var sway := _noise.get_noise_2d(_time * 60.0 + seed, t * 80.0) * 6.0 * t
		var y := -2.0 - height * t
		left.append(origin + Vector2(-width + sway, y))
		right.append(origin + Vector2(width + sway, y))
	var tip := origin + Vector2(_noise.get_noise_2d(_time * 90.0 + seed, 9.0) * 5.0, -2.0 - height * (1.06 + 0.06 * sin(_time * 9.0 + seed)))
	right.reverse()
	left.append(tip)
	left.append_array(right)
	return left

