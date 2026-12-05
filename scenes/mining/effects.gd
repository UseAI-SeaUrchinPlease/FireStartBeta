class_name Effects
extends Node2D
## 広がって消える光の輪（爆裂・フェーズクリアなど）。位置は Mining のローカル座標。

const WIDTH := 3.0
const SEGMENTS := 48

var _rings: Array[Dictionary] = []


func ring(center: Vector2, radius: float, color: Color, seconds: float) -> void:
	_rings.append({"center": center, "radius": radius, "color": color, "seconds": seconds, "t": 0.0})


func _process(delta: float) -> void:
	for ring_data in _rings:
		ring_data.t += delta
	_rings.assign(_rings.filter(func(ring_data: Dictionary) -> bool: return ring_data.t < ring_data.seconds))
	queue_redraw()


func _draw() -> void:
	for ring_data in _rings:
		var k: float = ring_data.t / ring_data.seconds
		var color: Color = ring_data.color
		color.a = 1.0 - k
		draw_arc(ring_data.center, ring_data.radius * (1.0 - pow(1.0 - k, 3.0)), 0.0, TAU, SEGMENTS, color, WIDTH)
