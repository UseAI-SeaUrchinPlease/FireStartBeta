class_name Effects
extends Node2D
## 広がって消える光の輪（爆裂・フェーズクリアなど）、流星、ドリル中の範囲の枠。輪の位置は Mining のローカル座標。
## 流星と枠は盤面のローカル座標で持ち、origin（盤面の位置）を足して描く。

const WIDTH := 3.0
const SEGMENTS := 48
const METEOR_COLOR := Color("ffb347")
const METEOR_FROM := Vector2(160, -220)
const OUTLINE_COLOR := Color("7df9ff")

var origin := Vector2.ZERO
## ドリル中に囲むマス（盤面のローカル座標の四角）。
var outline: Array[Rect2] = []
var _rings: Array[Dictionary] = []
var _meteors: Array[Dictionary] = []


func ring(center: Vector2, radius: float, color: Color, seconds: float) -> void:
	_rings.append({"center": center, "radius": radius, "color": color, "seconds": seconds, "t": 0.0})


## target に落ちる流星。delay 秒待ってから seconds 秒で落ち、着いたら on_hit を呼ぶ。
func meteor(target: Vector2, delay: float, seconds: float, on_hit: Callable) -> void:
	_meteors.append({"target": target, "t": -delay, "seconds": seconds, "on_hit": on_hit})


func _process(delta: float) -> void:
	for ring_data in _rings:
		ring_data.t += delta
	_rings.assign(_rings.filter(func(ring_data: Dictionary) -> bool: return ring_data.t < ring_data.seconds))
	for meteor_data in _meteors:
		meteor_data.t += delta
		if meteor_data.t >= meteor_data.seconds:
			meteor_data.on_hit.call()
	_meteors.assign(_meteors.filter(func(meteor_data: Dictionary) -> bool: return meteor_data.t < meteor_data.seconds))
	queue_redraw()


func _draw() -> void:
	for ring_data in _rings:
		var k: float = ring_data.t / ring_data.seconds
		var color: Color = ring_data.color
		color.a = 1.0 - k
		draw_arc(ring_data.center, ring_data.radius * (1.0 - pow(1.0 - k, 3.0)), 0.0, TAU, SEGMENTS, color, WIDTH)
	for meteor_data in _meteors:
		var target: Vector2 = origin + meteor_data.target
		var k := clampf(meteor_data.t / meteor_data.seconds, 0.0, 1.0)
		# 着弾予告の輪は落ちるにつれて縮む（試作）。
		draw_arc(target, Board.CELL * 1.5 * (1.0 - k) + 8.0, 0.0, TAU, SEGMENTS, METEOR_COLOR, 2.0)
		if meteor_data.t > 0.0:
			var head := target + METEOR_FROM * (1.0 - k)
			draw_line(head + METEOR_FROM * 0.25, head, METEOR_COLOR, 5.0)
			draw_circle(head, 5.0, Color.WHITE)
	for rect in outline:
		draw_rect(Rect2(origin + rect.position, rect.size), OUTLINE_COLOR, false, 2.0)
