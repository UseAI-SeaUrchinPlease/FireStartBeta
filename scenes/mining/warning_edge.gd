class_name WarningEdge
extends Control
## 時間切れの警告で画面の縁を赤くする（0053）。外側ほど濃く、内側へ透明になる。濃さは Hud が決める。

const COLOR := Color("ff4040")
## 縁の太さ（px）。
const WIDTH := 48.0

## 外側の不透明度。
var strength := 0.0:
	set(value):
		strength = value
		queue_redraw()


func _draw() -> void:
	var outer := COLOR
	outer.a = strength
	var inner := COLOR
	inner.a = 0.0
	var r := Rect2(Vector2.ZERO, size)
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	var inset := r.grow(-WIDTH)
	var inner_corners := [inset.position, Vector2(inset.end.x, inset.position.y), inset.end, Vector2(inset.position.x, inset.end.y)]
	# 4辺を、外側の2点と内側の2点の台形で描く。
	for i in 4:
		var j := (i + 1) % 4
		draw_polygon(PackedVector2Array([corners[i], corners[j], inner_corners[j], inner_corners[i]]),
			PackedColorArray([outer, outer, inner, inner]))
