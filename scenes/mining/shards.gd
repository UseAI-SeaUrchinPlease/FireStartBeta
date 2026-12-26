class_name Shards
extends Node2D
## 焚き火へ飛ぶ粒（0088）: 壊したブロックを 3px の片に砕き、片が順に弧を描いて焚き火へ流れ込む。
## 最初の片が着いたら landed を出し、最後の片が着いたら消える。座標は親のもの（ノードは原点に置く）。

signal landed

## 1ブロックの片の数・片の大きさ（炎の 1ドット 2px より少し大きく、盤面の上でも見える）・1片の飛ぶ秒数・片ごとの出発の遅れ・弧の持ち上げ（px）。
## shortcut: 飛んでいる片の数に上限はない。Web 版で隕石や連鎖のときに重ければ上限を設ける。
const COUNT := 24
const DOT := 3.0
const FLY_SECONDS := 0.5
const STAGGER := 0.018
const LIFT_MIN := 40.0
const LIFT_MAX := 80.0
const LAST_SECONDS := FLY_SECONDS + (COUNT - 1) * STAGGER
## 片の濃さ（#140）: 出たときの不透明度、飛ぶ時間のこの割合から薄くし始め、着くときの不透明度。
## 不透明な片が格子で重なるとモザイクに見えるので、薄くして流れが見えるようにする。
const START_ALPHA := 0.7
const FADE_FROM := 0.5
const END_ALPHA := 0.2
## 素材の絵を縮めた格子（32px のマスに 3px の片が並ぶ数。割り切れない分は四方の端の 1px で、片を出さない）。
const GRID := int(Board.CELL / DOT)

## 素材ごとの片の色（GRID × GRID）。prepare で先に作る。
static var _grids: Dictionary[Rules.Block, Image] = {}

## 片が流れ込む先。
var target := Vector2.ZERO
var _flight_seconds := FLY_SECONDS
## 経った秒数。負なら出発を待つ（Mining の粒ごとの遅れ）。
var elapsed := 0.0
## 片 {from, color, wait, lift}。from は片の左上。
var _dots: Array[Dictionary] = []


## 素材の色の格子を作っておく（初めて壊したときに 1000×1000 の絵を読んで引っかからないように）。
static func prepare() -> void:
	for block: Rules.Block in Board.TEXTURES:
		if _grids.has(block):
			continue
		var image := Board.TEXTURES[block].get_image().get_region(Rect2i(Board.TEXTURE_REGIONS[block]))
		image.resize(GRID, GRID, Image.INTERPOLATE_BILINEAR)
		_grids[block] = image


## 壊したブロック（マスの真ん中が center）を、重ならない 24 か所の片に砕く。
static func of_block(block: Rules.Block, center: Vector2) -> Shards:
	prepare()
	var cells: Array[Vector2i] = []
	for y in GRID:
		for x in GRID:
			cells.append(Vector2i(x, y))
	cells.shuffle()
	var grid := _grids[block]
	var colors: Array[Color] = []
	cells.resize(COUNT)
	for cell in cells:
		colors.append(grid.get_pixelv(cell))
	return _made(cells, colors, center - Vector2.ONE * GRID * DOT / 2.0)


## 一色の四角（一辺 side px）を、全部の場所の片に砕く。カード「火の粉」の粒。
static func of_square(color: Color, center: Vector2, side: float) -> Shards:
	var count := int(side / DOT)
	var cells: Array[Vector2i] = []
	var colors: Array[Color] = []
	for y in count:
		for x in count:
			cells.append(Vector2i(x, y))
			colors.append(color)
	cells.shuffle()
	return _made(cells, colors, center - Vector2.ONE * side / 2.0)


static func _made(cells: Array[Vector2i], colors: Array[Color], corner: Vector2) -> Shards:
	var shards := Shards.new()
	for i in cells.size():
		shards._dots.append({"from": corner + Vector2(cells[i]) * DOT, "color": colors[i], "wait": i * STAGGER, "lift": randf_range(LIFT_MIN, LIFT_MAX)})
	return shards


func _process(delta: float) -> void:
	advance(delta)


## 進める。タイトルは _process を止めてこれを呼ぶ。
func advance(delta: float) -> void:
	var before := elapsed
	elapsed += delta
	if before < _flight_seconds and elapsed >= _flight_seconds:
		landed.emit()
	if done():
		queue_free()
	queue_redraw()


func done() -> bool:
	return elapsed >= _dots.back().wait + _flight_seconds


## まだ着いていない片の位置（3px の格子にそろえた左上）。
func positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for dot in _dots:
		var u: float = (elapsed - dot.wait) / _flight_seconds
		if u >= 1.0:
			continue
		u = clampf(u, 0.0, 1.0)
		u *= u
		var from: Vector2 = dot.from
		var top := (from + target) / 2.0 - Vector2(0, dot.lift)
		out.append((from.lerp(top, u).lerp(top.lerp(target, u), u) / DOT).floor() * DOT)
	return out


## 飛ぶ道のり u（0〜1、時間の割合）での片の不透明度。
static func alpha_at(u: float) -> float:
	return lerpf(START_ALPHA, END_ALPHA, clampf((u - FADE_FROM) / (1.0 - FADE_FROM), 0.0, 1.0))


func _draw() -> void:
	var at := positions()
	var i := 0
	for dot in _dots:
		var u := (elapsed - float(dot.wait)) / _flight_seconds
		if u < 1.0:
			var color: Color = dot.color
			color.a *= alpha_at(u)
			draw_rect(Rect2(at[i], Vector2(DOT, DOT)), color)
			i += 1
