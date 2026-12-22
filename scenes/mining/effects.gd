class_name Effects
extends Node2D
## 壊れたマスの白い光（0161）、広がって消える光の輪（爆裂・フェーズクリアなど）、流星、ドリル中の範囲の枠、カーソルの周りの採掘範囲の線。輪の位置は Mining のローカル座標。
## 流星と枠は盤面のローカル座標で持ち、origin（盤面の位置）を足して描く。

const FLASH_SECONDS := 0.08
const FLASH_COLOR := Color.WHITE
const WIDTH := 3.0
const SEGMENTS := 48
const METEOR_COLOR := Color("ffb347")
const METEOR_FROM := Vector2(160, -220)
## 隕石のドット絵（0106。tools/make_meteor.gd）と、画面で描く倍率。
const METEOR := preload("res://images/meteor.png")
const METEOR_SCALE := 2.0
## 尾: 3px の格子の点を頭の後ろに並べ、白から赤へ色を変えて薄くする。点の間（px）と、頭に近い点を大きく描く数。
const DOT := 3.0
const TRAIL_STEP := 7.0
const TRAIL_BIG := 3
## 尾の1つ目の点の、頭の真ん中からの距離（隕石の絵の半分より外）。
const TRAIL_FROM := 13.0
const TRAIL_COLORS: Array[Color] = [Color("fff4d0"), Color("ffd26a"), Color("ffb347"), Color("ff8a2a"), Color("ff8a2a"), Color("e0502a"), Color("e0502a"), Color("a0302a")]
## 予告: 落ちる 3×3 マスを四隅のかぎで囲み、落ちるにつれて真ん中の1マスへ縮める。かぎの長さ（px）。
const BRACKET := 8.0
## 着弾: 3px の点を周りへ飛ばす。点の数・飛ぶ距離（px）・秒数・色。
const BURST_DOTS := 16
const BURST_REACH := 48.0
const BURST_SECONDS := 0.35
const BURST_COLORS: Array[Color] = [Color("fff4d0"), Color("ffd26a"), Color("ff8a2a")]
const OUTLINE_COLOR := Color("7df9ff")
## 採掘範囲の線（#189）。ドリルの水色と見分けられる半透明の白と、太さ（px）。
const RANGE_COLOR := Color(1, 1, 1, 0.5)
const RANGE_WIDTH := 2.0

var flashes: Array[Dictionary] = []
var _flash_frame := -1
var _first_new_flash := 0
var origin := Vector2.ZERO
## ドリル中に囲むマス（盤面のローカル座標の四角）。
var outline: Array[Rect2] = []
## カーソルの周りの採掘範囲の外周の線（盤面のローカル座標の四角。perimeter で作る）。
var range_outline: Array[Rect2] = []
var _rings: Array[Dictionary] = []
var _meteors: Array[Dictionary] = []
## 着弾の点の飛び散り {center, t}（盤面のローカル座標）。
var bursts: Array[Dictionary] = []


func flash(cell: Vector2i) -> void:
	if _flash_frame != Engine.get_process_frames():
		_flash_frame = Engine.get_process_frames()
		_first_new_flash = flashes.size()
	flashes.append({"cell": cell, "t": 0.0})
	queue_redraw()


func _flash_color(t: float) -> Color:
	return Color(FLASH_COLOR, 1.0 - t / FLASH_SECONDS)


func ring(center: Vector2, radius: float, color: Color, seconds: float) -> void:
	_rings.append({"center": center, "radius": radius, "color": color, "seconds": seconds, "t": 0.0})


## target に落ちる流星。delay 秒待ってから seconds 秒で落ち、着いたら on_hit を呼ぶ。
func meteor(target: Vector2, delay: float, seconds: float, on_hit: Callable) -> void:
	_meteors.append({"target": target, "t": -delay, "seconds": seconds, "on_hit": on_hit})


func _process(delta: float) -> void:
	# このフレームで足した光は、まず不透明度 1 で描く。
	var count := _first_new_flash if _flash_frame == Engine.get_process_frames() else flashes.size()
	for i in count:
		flashes[i].t += delta
	flashes.assign(flashes.filter(func(f: Dictionary) -> bool: return f.t < FLASH_SECONDS))
	for ring_data in _rings:
		ring_data.t += delta
	_rings.assign(_rings.filter(func(ring_data: Dictionary) -> bool: return ring_data.t < ring_data.seconds))
	# 前からある飛び散りを先に進めてから、このフレームで着いた隕石の飛び散りを足す。
	for burst in bursts:
		burst.t += delta
	bursts.assign(bursts.filter(func(burst: Dictionary) -> bool: return burst.t < BURST_SECONDS))
	for meteor_data in _meteors:
		meteor_data.t += delta
		if meteor_data.t >= meteor_data.seconds:
			bursts.append({"center": meteor_data.target, "t": 0.0})
			meteor_data.on_hit.call()
	_meteors.assign(_meteors.filter(func(meteor_data: Dictionary) -> bool: return meteor_data.t < meteor_data.seconds))
	queue_redraw()


func _draw() -> void:
	for f in flashes:
		var at := origin + Vector2(f.cell) * Board.CELL
		draw_rect(Rect2(at, Vector2.ONE * Board.CELL), _flash_color(f.t))
	for ring_data in _rings:
		var k: float = ring_data.t / ring_data.seconds
		var color: Color = ring_data.color
		color.a = 1.0 - k
		draw_arc(ring_data.center, ring_data.radius * (1.0 - pow(1.0 - k, 3.0)), 0.0, TAU, SEGMENTS, color, WIDTH)
	for meteor_data in _meteors:
		var target: Vector2 = origin + meteor_data.target
		var k := clampf(meteor_data.t / meteor_data.seconds, 0.0, 1.0)
		# 着弾予告: 3×3 マスを囲むかぎが、落ちるにつれて真ん中の1マスへ縮む（0106）。
		_brackets(origin + bracket_center(meteor_data.target), roundf(lerpf(Board.CELL * 1.5, Board.CELL * 0.5, k)))
		if meteor_data.t > 0.0:
			var head := (target + METEOR_FROM * (1.0 - k)).round()
			var trail := trail_dots(head)
			for i in trail.size():
				var color := TRAIL_COLORS[i]
				color.a = 1.0 - float(i) / trail.size()
				var side := DOT * (2.0 if i < TRAIL_BIG else 1.0)
				draw_rect(Rect2(trail[i], Vector2(side, side)), color)
			var size := METEOR.get_size() * METEOR_SCALE
			draw_texture_rect(METEOR, Rect2(head - size / 2.0, size), false)
	for burst in bursts:
		var k: float = burst.t / BURST_SECONDS
		var dots := burst_dots(origin + burst.center, k)
		for i in dots.size():
			var color := BURST_COLORS[i % BURST_COLORS.size()]
			color.a = 1.0 - k
			draw_rect(Rect2(dots[i], Vector2(DOT, DOT)), color)
	for rect in outline:
		draw_rect(Rect2(origin + rect.position, rect.size), OUTLINE_COLOR, false, 2.0)
	for rect in range_outline:
		draw_rect(Rect2(origin + rect.position, rect.size), RANGE_COLOR)


## cells の形の外周の辺だけを、形の内側に RANGE_WIDTH の太さの四角で囲む（#189）。
## 半透明でも濃いところが出ないよう、四角どうしは重ねない（縦の辺は横の辺の分だけ縮め、内へ曲がる角は小さな四角で埋める）。
static func perimeter(cells: Array[Vector2i]) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var side := float(Board.CELL)
	var width := RANGE_WIDTH
	for cell in cells:
		var at := Vector2(cell) * side
		var up := not cells.has(cell + Vector2i.UP)
		var down := not cells.has(cell + Vector2i.DOWN)
		if up:
			rects.append(Rect2(at, Vector2(side, width)))
		if down:
			rects.append(Rect2(at + Vector2(0, side - width), Vector2(side, width)))
		var top := width if up else 0.0
		var height := side - top - (width if down else 0.0)
		if not cells.has(cell + Vector2i.LEFT):
			rects.append(Rect2(at + Vector2(0, top), Vector2(width, height)))
		if not cells.has(cell + Vector2i.RIGHT):
			rects.append(Rect2(at + Vector2(side - width, top), Vector2(width, height)))
		for corner: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
			if cells.has(cell + Vector2i(corner.x, 0)) and cells.has(cell + Vector2i(0, corner.y)) and not cells.has(cell + corner):
				rects.append(Rect2(at + Vector2(0.0 if corner.x < 0 else side - width, 0.0 if corner.y < 0 else side - width), Vector2(width, width)))
	return rects


## 頭の後ろ（来た方向）に並ぶ尾の点の左上。3px の格子にそろえる。
static func trail_dots(head: Vector2) -> Array[Vector2]:
	var back := METEOR_FROM.normalized()
	var dots: Array[Vector2] = []
	for i in TRAIL_COLORS.size():
		# 隕石の絵（24px）の後ろから並べ、1つ目が絵に隠れきらないようにする（半分ほど見える）。
		dots.append(((head + back * (TRAIL_FROM + TRAIL_STEP * i)) / DOT).floor() * DOT)
	return dots


## 落ちる点（盤面のローカル座標）が入るマスの真ん中。予告のかぎはここを囲む（壊れる 3×3 の真ん中のマス）。
static func bracket_center(target: Vector2) -> Vector2:
	return ((target / Board.CELL).floor() + Vector2(0.5, 0.5)) * Board.CELL


## 着弾から k（0〜1）進んだときの、飛び散る点の左上。3px の格子にそろえる。
static func burst_dots(center: Vector2, k: float) -> Array[Vector2]:
	var dots: Array[Vector2] = []
	var reach := BURST_REACH * (1.0 - pow(1.0 - k, 2.0))
	for i in BURST_DOTS:
		var angle := TAU * i / BURST_DOTS
		dots.append(((center + Vector2.from_angle(angle) * reach * (1.0 if i % 2 == 0 else 0.7)) / DOT).floor() * DOT)
	return dots


## center を囲む四隅のかぎ。half は中心から四角の辺までの距離。
func _brackets(center: Vector2, half: float) -> void:
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var at: Vector2 = center.round() + corner * half
		draw_line(at, at - Vector2(corner.x * BRACKET, 0), METEOR_COLOR, 2.0)
		draw_line(at, at - Vector2(0, corner.y * BRACKET), METEOR_COLOR, 2.0)
