class_name Campfire
extends Node2D
## 左上の焚き火。炎の色は目標温度に対する割合で 赤 → 橙 → 黄 → 白 と変わる（試作の表の 0〜0.85 に白を足した）。
## 温度の入る勢いが一定のペースの2倍を超えると金に寄り、3倍を超えると虹になる。炎から火花が上がる。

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
const RAY_COUNT := 8
const SPARK_SECONDS := 0.8

var ratio := 0.0:
	set(value):
		ratio = clampf(value, 0.0, 1.0)
		queue_redraw()
## 直近の温度の入る勢い。1 が一定のペース（Mining.momentum）。
var momentum := 0.0

var _time := 0.0
var _spark_wait := 0.0
var _sparks: Array[Dictionary] = []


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
	# 端数を持ち越して、1フレームに何個でも出す（60fps でも多いほど増える）。
	while _spark_wait <= 0.0:
		_spark_wait += 1.0 / (4.0 + 16.0 * ratio + 12.0 * maxf(0.0, momentum - 1.0))
		_sparks.append({
			"position": Vector2(randf_range(-10.0, 10.0), -12.0),
			"velocity": Vector2(randf_range(-12.0, 12.0), randf_range(-70.0, -40.0)),
			"t": 0.0,
		})
	for spark in _sparks:
		spark.t += delta
		spark.position += spark.velocity * delta
	_sparks.assign(_sparks.filter(func(spark: Dictionary) -> bool: return spark.t < SPARK_SECONDS))
	queue_redraw()


func _draw() -> void:
	var color := blaze_color(ratio, momentum, _time)
	if momentum > GOLD_MOMENTUM:
		var strength := clampf(inverse_lerp(GOLD_MOMENTUM, RAINBOW_MOMENTUM, momentum), 0.2, 1.0)
		for i in RAY_COUNT:
			var angle := _time * 1.5 + TAU * i / RAY_COUNT
			var ray := color.lightened(0.3)
			ray.a = 0.5 + 0.4 * strength
			draw_line(Vector2(0, -18), Vector2(0, -18) + Vector2.from_angle(angle) * 44.0, ray, 3.0)
	if momentum >= RAINBOW_MOMENTUM:
		draw_arc(Vector2(0, -18), 36.0 + sin(_time * 6.0) * 3.0, 0.0, TAU, 40, color, 2.0)
	var height := 30.0 + 24.0 * ratio + sin(_time * 12.0) * 2.0
	draw_colored_polygon(_flame(16.0, height), color)
	draw_colored_polygon(_flame(8.0, height * 0.55), color.lightened(0.45))
	# 炎の根元は丸太の後ろに隠す（キービジュアルと同じ重なり）。
	draw_texture_rect(BASE_TEXTURE, BASE_RECT, false)
	for spark in _sparks:
		var spark_color := color.lightened(0.3)
		spark_color.a = 1.0 - spark.t / SPARK_SECONDS
		draw_rect(Rect2(spark.position - Vector2(1, 1), Vector2(2, 2)), spark_color)


func _flame(half_width: float, height: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-half_width, -2), Vector2(-half_width * 0.7, -height * 0.5), Vector2(0, -height),
		Vector2(half_width * 0.7, -height * 0.5), Vector2(half_width, -2),
	])
