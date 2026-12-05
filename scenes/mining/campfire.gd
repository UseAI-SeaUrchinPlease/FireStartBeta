class_name Campfire
extends Node2D
## 左上の焚き火。炎の色は目標温度に対する割合で 赤 → 橙 → 黄 → 白 と変わる（試作の表の 0〜0.85 に白を足した）。

const FLAME_STOPS: Array[float] = [0.0, 0.3, 0.6, 0.85, 1.0]
const FLAME_COLORS: Array[Color] = [
	Color("c82d16"), Color("ff6e1c"), Color("ffb032"), Color("ffde5a"), Color("fffaeb"),
]
const LOG_COLOR := Color("5a3a1c")

var ratio := 0.0:
	set(value):
		ratio = clampf(value, 0.0, 1.0)
		queue_redraw()

var _time := 0.0


static func flame_color(value: float) -> Color:
	var r := clampf(value, 0.0, 1.0)
	for i in range(1, FLAME_STOPS.size()):
		if r <= FLAME_STOPS[i]:
			return FLAME_COLORS[i - 1].lerp(FLAME_COLORS[i], inverse_lerp(FLAME_STOPS[i - 1], FLAME_STOPS[i], r))
	return FLAME_COLORS[-1]


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-20, -4, 40, 8), LOG_COLOR)
	var height := 30.0 + 24.0 * ratio + sin(_time * 12.0) * 2.0
	var color := flame_color(ratio)
	draw_colored_polygon(_flame(16.0, height), color)
	draw_colored_polygon(_flame(8.0, height * 0.55), color.lightened(0.45))


func _flame(half_width: float, height: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-half_width, -2), Vector2(-half_width * 0.7, -height * 0.5), Vector2(0, -height),
		Vector2(half_width * 0.7, -height * 0.5), Vector2(half_width, -2),
	])
