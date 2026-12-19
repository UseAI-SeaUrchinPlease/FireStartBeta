class_name Player
extends Node2D
## 盤面の上を上下左右に動くキャラ（鉱夫の絵）。空きマスだけを歩ける。位置は Board のローカル座標で体の中心。
## 当たり判定は絵と同じ縦長の箱（0047）。通り道の入口で半マス未満ずれていたら、そろう向きへ滑らせる。
## 画面の左端に追いつかれたら、前が空いている限り押されて進む。押しきれない間（挟まれ）は赤く点滅する（0050）。
## 手につるはしを持ち、掘っている間は振り下ろす（0069）。つるはしは絵だけで、当たり判定は変えない。

## 当たり判定と絵の大きさ。1マスは 32px なので、上下の余裕は 1px ずつ。
const SIZE := Vector2(16, 30)
const TEXTURE := preload("res://images/miner.png")
## 素材の中で鉱夫が描かれている範囲。
const TEXTURE_REGION := Rect2(396, 394, 102, 195)
## 挟まれの点滅の色と、色を切り替える間隔（秒）。
const PINNED_COLOR := Color("ff4040")
const PINNED_BLINK := 0.15
## つるはし（tools/make_pickaxe.gd）。握る所を手に合わせて回す。
const PICKAXE := preload("res://images/pickaxe.png")
const PICKAXE_GRIP := Vector2(1.5, 11.5)
## 手の位置（体の中心から）。
const HAND := Vector2(5, 3)
## 持っているだけのときの角度と、振りかぶり・打ち下ろしの角度（度。時計回りが正）。
const REST_DEGREES := 30.0
const RAISED_DEGREES := -35.0
const STRUCK_DEGREES := 95.0
## 1回振る秒数。補間せず、決まった角度のコマを切り替える（0104）。
const SWING_SECONDS := 0.32
## 振りのコマ [始まる割合, 角度]: 振りかぶって止める → 途中の1コマ → 当たった形で止める → 戻る途中の1コマ。
const SWING_FRAMES: Array[Vector2] = [
	Vector2(0.0, RAISED_DEGREES), Vector2(0.375, REST_DEGREES), Vector2(0.5, STRUCK_DEGREES), Vector2(0.8125, REST_DEGREES)]
## 打ち下ろして当たる瞬間（当たった形のコマが始まる割合）。タイトルの鉱夫はここでヒビを足す。
const STRIKE_SHARE := 0.5
## 押しきったとみなす差（px）。
const PUSH_TOLERANCE := 0.01
## 1刻みで動く最大の距離（px）。半マスより短くして、フレームが跳んでも壁を飛び越えないようにする。
const MAX_STEP := Board.CELL / 4.0

var speed := Rules.player_speed
## 体の左端が画面の左端より左にはみ出している（前がふさがって押しきれないか、左を入れて自分から出た）。
var pinned := false
var _pinned_time := 0.0
## 振りの今の位置（0〜1）。掘っていないときは -1。
var _swing := -1.0


## left_limit と right_limit は画面の左端と右端（Board のローカル座標）。
func move(direction: Vector2, delta: float, board: Board, left_limit: float, right_limit: float) -> void:
	var motion := direction * speed * delta
	var half := SIZE / 2.0
	# 壁は行き先だけで確かめるので、フレームが跳んで大きく動くと途中の壁を飛び越える。短い刻みに分けて確かめる（#46）。
	var steps := maxi(1, ceili(maxf(absf(motion.x), absf(motion.y)) / MAX_STEP))
	for i in steps:
		_step(direction, motion / steps, speed * delta / steps, board, right_limit)
	if direction.x >= 0.0:
		_push(left_limit + half.x, direction == Vector2.ZERO, speed * delta, board)
	# 左を入れて自分から出ていても危ないので点滅させる。
	# 押しきっても float32 の丸めで左端よりわずかに左に残るので、少しの差は点滅させない。
	pinned = position.x - half.x < left_limit - PUSH_TOLERANCE
	_pinned_time = _pinned_time + delta if pinned else 0.0
	modulate = PINNED_COLOR if pinned and int(_pinned_time / PINNED_BLINK) % 2 == 0 else Color.WHITE


## 1刻み分動いて、壁に当たったら寄せ、通り道への補助を step だけ効かせる。
func _step(direction: Vector2, motion: Vector2, step: float, board: Board, right_limit: float) -> void:
	var half := SIZE / 2.0
	var x := minf(position.x + motion.x, right_limit - half.x)
	var blocked_x := _blocked(Vector2(x, position.y), board)
	if blocked_x and motion.x != 0.0:
		x = _snap(x, motion.x, half.x)
	# 補助は壁に寄せたあとの位置で決める（寄せる前だと、前が壁の行でも少し寄ってしまう）。
	position.x = x
	if blocked_x and direction.y == 0.0 and motion.x != 0.0:
		position.y = _slide(position.y, Vector2(signf(motion.x), 0.0), step, board)
	var y := position.y + motion.y
	var blocked_y := _blocked(Vector2(position.x, y), board)
	if blocked_y and motion.y != 0.0:
		y = _snap(y, motion.y, half.y)
	position.y = y
	if blocked_y and direction.x == 0.0 and motion.y != 0.0:
		position.x = _slide(position.x, Vector2(0.0, signf(motion.y)), step, board)


## 左端に押されて、体の中心を target_x まで右へ動かす。半マス以下の刻みで進め、ブロックにかかったら手前で止める。
## 止まったとき、入力がなければ（assist）通り道への補助を効かせる。
func _push(target_x: float, assist: bool, step: float, board: Board) -> void:
	var half := SIZE.x / 2.0
	# position は float32 なので、ループは手元の x で回す（position で比べると丸めで抜けられないことがある）。
	var x := position.x
	while x < target_x:
		var next := minf(x + Board.CELL / 2.0, target_x)
		if _blocked(Vector2(next, position.y), board):
			position.x = maxf(position.x, _snap(next, 1.0, half))
			if assist:
				position.y = _slide(position.y, Vector2.RIGHT, step, board)
			return
		x = next
	position.x = x


## 体の右端。これが画面の左端より左なら追いつかれ。
func right_edge() -> float:
	return position.x + SIZE.x / 2.0


## 進みたい向き forward で壁に当たったとき、横の座標 value を、通り道のマスの真ん中へ step だけ寄せた値を返す。
## 真ん中まで半マス未満で、そこからなら前へ進め、寄せる途中もぶつからないときだけ寄せる。
func _slide(value: float, forward: Vector2, step: float, board: Board) -> float:
	var lane := (floorf(value / Board.CELL) + 0.5) * Board.CELL
	if absf(lane - value) >= Board.CELL / 2.0:
		return value
	var at_lane := Vector2(lane, position.y) if forward.y != 0.0 else Vector2(position.x, lane)
	if _blocked(at_lane + forward, board):
		return value
	var next := move_toward(value, lane, step)
	var at_next := Vector2(next, position.y) if forward.y != 0.0 else Vector2(position.x, next)
	return next if not _blocked(at_next, board) else value


func _blocked(center: Vector2, board: Board) -> bool:
	var half := SIZE / 2.0
	# 遠くまで進むと Vector2（float32）では端から引く 0.001 が消えるので、各軸を float で計算する。
	var left := floori((center.x - half.x) / Board.CELL)
	var right := floori((center.x + half.x - 0.001) / Board.CELL)
	var top := floori((center.y - half.y) / Board.CELL)
	var bottom := floori((center.y + half.y - 0.001) / Board.CELL)
	for x in range(left, right + 1):
		for y in range(top, bottom + 1):
			if board.is_solid(Vector2i(x, y)):
				return true
	return false


## ぶつかったマスの縁に体を寄せる。
func _snap(value: float, motion: float, half: float) -> float:
	if motion > 0.0:
		return floorf((value + half) / Board.CELL) * Board.CELL - half
	return (floorf((value - half) / Board.CELL) + 1.0) * Board.CELL + half


## Mining が毎フレーム、範囲のどれかのマスの採掘が進んだかを渡す。
func swing(digging: bool, delta: float) -> void:
	var was := _swing
	_swing = fposmod(maxf(_swing, 0.0) + delta / SWING_SECONDS, 1.0) if digging else -1.0
	if _swing != was:
		queue_redraw()


## 今のつるはしの角度（度）。テストが見る。
func pickaxe_degrees() -> float:
	return swing_degrees(_swing)


## 振りの進み（0〜1、振っていなければ負）のつるはしの角度（度）。タイトルの鉱夫も使う（0089）。
static func swing_degrees(swing: float) -> float:
	if swing < 0.0:
		return REST_DEGREES
	var degrees := SWING_FRAMES[0].y
	for frame in SWING_FRAMES:
		if swing >= frame.x:
			degrees = frame.y
	return degrees


func _draw() -> void:
	draw_texture_rect_region(TEXTURE, Rect2(-SIZE / 2.0, SIZE), TEXTURE_REGION)
	draw_set_transform(HAND, deg_to_rad(pickaxe_degrees()))
	draw_texture(PICKAXE, -PICKAXE_GRIP)
	draw_set_transform(Vector2.ZERO)
