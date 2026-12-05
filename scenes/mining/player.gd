class_name Player
extends Node2D
## 盤面の上を上下左右に動くキャラ。空きマスだけを歩ける。位置は Board のローカル座標で体の中心。

const SIZE := 20.0
const COLOR := Color("f2e6c8")

var speed := Rules.player_speed


func move(direction: Vector2, delta: float, board: Board, right_limit: float) -> void:
	var motion := direction * speed * delta
	var half := SIZE / 2.0
	var x := minf(position.x + motion.x, right_limit - half)
	if _blocked(Vector2(x, position.y), board):
		x = _snap(x, motion.x)
	position.x = x
	var y := position.y + motion.y
	if _blocked(Vector2(position.x, y), board):
		y = _snap(y, motion.y)
	position.y = y


## 体の右端。これが画面の左端より左なら追いつかれ。
func right_edge() -> float:
	return position.x + SIZE / 2.0


func _blocked(center: Vector2, board: Board) -> bool:
	var half := SIZE / 2.0
	var from := board.cell_of(center - Vector2(half, half))
	var to := board.cell_of(center + Vector2(half, half) - Vector2(0.001, 0.001))
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			if board.is_solid(Vector2i(x, y)):
				return true
	return false


## ぶつかったマスの縁に体を寄せる。
func _snap(value: float, motion: float) -> float:
	var half := SIZE / 2.0
	if motion > 0.0:
		return floorf((value + half) / Board.CELL) * Board.CELL - half
	return (floorf((value - half) / Board.CELL) + 1.0) * Board.CELL + half


func _draw() -> void:
	var rect := Rect2(-Vector2(SIZE, SIZE) / 2.0, Vector2(SIZE, SIZE))
	draw_rect(rect, COLOR)
	draw_rect(rect, Color.BLACK, false, 1.0)
