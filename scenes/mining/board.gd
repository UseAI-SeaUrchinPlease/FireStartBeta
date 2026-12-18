class_name Board
extends Node2D
## 盤面のマスと掘る途中の進み具合。掘るのをやめたマスは少しおいて元に戻る（0082）。座標はこのノードのローカルで、列と行に CELL をかけた位置。

signal block_broken(block: Rules.Block, global_center: Vector2, cell: Vector2i, by: By)

## 何で壊れたか。連鎖と爆裂は「掘る」と「連鎖」から起きるかどうかが違う（Mining）。
enum By { DIG, CHAIN, BLAST, METEOR, MAGNET }

const CELL := 32
const EMPTY_COLOR := Color("1b1620")
## 空きマスに描くマスの区切りの線（0070）。ブロックは上に描くので、空きマスにだけ見える。
const GRID_COLOR := Color(1, 1, 1, 0.06)
## 素材の絵（images/。1000×1000 の真ん中に描かれている）。
## shortcut: 1000×1000 のまま読んで切り出して描く。重ければ 32px に縮めた版を作る。
const TEXTURES: Dictionary[Rules.Block, Texture2D] = {
	Rules.Block.WOOD: preload("res://images/wood_planks.png"),
	Rules.Block.STONE: preload("res://images/stone.png"),
	Rules.Block.COPPER: preload("res://images/copper.png"),
	Rules.Block.GOLD: preload("res://images/gold.png"),
	Rules.Block.DIAMOND: preload("res://images/diamond.png"),
}
## 絵を切り出す範囲（素材の中で描かれている所）。木は 128px 角、ほかは 122×128px なので素材ごとに持つ。
## 範囲いっぱいをマスに描くので、隣り合ってもすき間が出ない（木以外は横が少し伸びる）。
const TEXTURE_REGIONS: Dictionary[Rules.Block, Rect2] = {
	Rules.Block.WOOD: Rect2(436, 436, 128, 128),
	Rules.Block.STONE: Rect2(439, 436, 122, 128),
	Rules.Block.COPPER: Rect2(439, 436, 122, 128),
	Rules.Block.GOLD: Rect2(439, 436, 122, 128),
	Rules.Block.DIAMOND: Rect2(439, 436, 122, 128),
}
## 掘っている途中のブロックに重ねる明るさ。
const DIGGING_TINT := Color(1, 1, 1, 0.25)
const CRACK_COLOR := Color(0.08, 0.05, 0.05, 0.85)
const CRACK_DIRECTIONS: Array[Vector2] = [Vector2(-0.8, -0.6), Vector2(0.7, 0.7), Vector2(0.6, -0.8)]

## 素材ごとの採掘時間に掛ける倍率（砕きのカード）。ない素材は 1。
var dig_time_rates: Dictionary[Rules.Block, float] = {}
## 黄金時代のあいだブロックに重ねる金の色。
var golden := false:
	set(value):
		golden = value
		queue_redraw()

const GOLDEN_TINT := Color(1.0, 0.84, 0.29, 0.35)

var _generator: ColumnGenerator
var _columns: Array[Array] = []
var _progress: Dictionary[Vector2i, float] = {}
## 掘る途中のマスが最後に掘られてからの秒数。
var _idle: Dictionary[Vector2i, float] = {}
## 前の restore のあとに掘ったマス。restore はこれを戻さない（#175）。
var _dug: Dictionary[Vector2i, bool] = {}
var _view_left := 0.0
var _view_width := 640.0


func setup(seed_value: int, diamond_bonus := 0.0, gold_chance := 0.0) -> void:
	_generator = ColumnGenerator.new(seed_value, diamond_bonus, gold_chance)
	_columns.clear()
	_progress.clear()
	_idle.clear()
	_dug.clear()


## カード（ダイヤの輝き・黄金の木）の率を変える。もう作った列は変えない。
func set_card_rates(diamond_bonus: float, gold_chance: float) -> void:
	_generator.set_rates(diamond_bonus, gold_chance)


func block_at(cell: Vector2i) -> Rules.Block:
	if cell.x < 0 or cell.y < 0 or cell.y >= ColumnGenerator.ROWS:
		return Rules.Block.EMPTY
	while _columns.size() <= cell.x:
		_columns.append(_generator.column(_columns.size()))
	return _columns[cell.x][cell.y]


## 盤面の上下と最初の列より左も壁として扱う。
func is_solid(cell: Vector2i) -> bool:
	if cell.x < 0 or cell.y < 0 or cell.y >= ColumnGenerator.ROWS:
		return true
	return block_at(cell) != Rules.Block.EMPTY


## 画面に全部見えている列（端で一部だけ見えている列は入れない）のうち、ブロックのあるマスの割合。
## 全部見えている列がないときは 1（空とはみなさない）。
func visible_block_ratio() -> float:
	var first := ceili(_view_left / CELL)
	var last := floori((_view_left + _view_width) / CELL) - 1
	if last < first:
		return 1.0
	var blocks := 0
	for x in range(first, last + 1):
		for y in ColumnGenerator.ROWS:
			if block_at(Vector2i(x, y)) != Rules.Block.EMPTY:
				blocks += 1
	return float(blocks) / ((last - first + 1) * ColumnGenerator.ROWS)


func cell_of(local_position: Vector2) -> Vector2i:
	return Vector2i((local_position / CELL).floor())


## ブロックがあれば掘り進めて true を返す。
func dig(cell: Vector2i, amount: float) -> bool:
	var block := block_at(cell)
	if block == Rules.Block.EMPTY:
		return false
	_progress[cell] = _progress.get(cell, 0.0) + amount
	_idle[cell] = 0.0
	_dug[cell] = true
	if _progress[cell] >= dig_seconds(block):
		break_block(cell)
	queue_redraw()
	return true


func break_block(cell: Vector2i, by := By.DIG) -> void:
	var block := block_at(cell)
	if block == Rules.Block.EMPTY:
		return
	_progress.erase(cell)
	_idle.erase(cell)
	_columns[cell.x][cell.y] = Rules.Block.EMPTY
	queue_redraw()
	block_broken.emit(block, to_global((Vector2(cell) + Vector2(0.5, 0.5)) * CELL), cell, by)


## 熱を出さずにマスを空ける（カード「不死鳥」で足場を消す）。
func clear_block(cell: Vector2i) -> void:
	if block_at(cell) == Rules.Block.EMPTY:
		return
	_progress.erase(cell)
	_idle.erase(cell)
	_columns[cell.x][cell.y] = Rules.Block.EMPTY
	queue_redraw()


## ブロックのあるマスを別の素材に変える（カード「ダイヤの雨」）。
func set_block(cell: Vector2i, block: Rules.Block) -> void:
	if block_at(cell) == Rules.Block.EMPTY:
		return
	_progress.erase(cell)
	_idle.erase(cell)
	_columns[cell.x][cell.y] = block
	queue_redraw()


## 掘るのをやめて Rules.restore_delay 秒たったマスを、1秒で掘る1秒分ずつ戻す。dig のあとに呼ぶ。
## そのフレームに掘ったマスは戻さないので、restore_delay が 0 でも掘り続ければ壊れる（#175）。
func restore(delta: float) -> void:
	for cell in _progress.keys():
		if _dug.has(cell):
			continue
		_idle[cell] += delta
		if _idle[cell] <= Rules.restore_delay:
			continue
		# 猶予を越えたフレームは、越えた分だけ戻す。
		_progress[cell] -= minf(delta, _idle[cell] - Rules.restore_delay)
		if _progress[cell] <= 0.0:
			_progress.erase(cell)
			_idle.erase(cell)
		queue_redraw()
	_dug.clear()


## 掘る途中の進み具合（秒）。掘っていなければ 0。
func progress_at(cell: Vector2i) -> float:
	return _progress.get(cell, 0.0)


func dig_seconds(block: Rules.Block) -> float:
	return Rules.dig_seconds[block] * dig_time_rates.get(block, 1.0)


func scroll_to(left: float, width: float) -> void:
	_view_left = left
	_view_width = width
	position.x = -left
	queue_redraw()


## 盤面は小数の位置にいるので、1px の線を画面の画素にそろえるために足す量。
static func pixel_snap(board_x: float) -> float:
	return roundf(board_x) - board_x


func _draw() -> void:
	var first := floori(_view_left / CELL)
	var last := floori((_view_left + _view_width) / CELL)
	var snap := pixel_snap(position.x)
	for x in range(first, last + 1):
		for y in ColumnGenerator.ROWS:
			var cell := Vector2i(x, y)
			var rect := Rect2(Vector2(cell) * CELL, Vector2(CELL, CELL))
			draw_rect(rect, EMPTY_COLOR)
			var block := block_at(cell)
			if block == Rules.Block.EMPTY:
				# 左と上の辺だけ描くと、隣の空きマスの線と重ならない。
				var corner := rect.position + Vector2(snap, 0)
				draw_rect(Rect2(corner, Vector2(1, CELL)), GRID_COLOR)
				draw_rect(Rect2(corner, Vector2(CELL, 1)), GRID_COLOR)
				continue
			var progress: float = _progress.get(cell, 0.0) / dig_seconds(block)
			draw_texture_rect_region(TEXTURES[block], rect, TEXTURE_REGIONS[block])
			if progress > 0.0:
				draw_rect(rect, DIGGING_TINT)
			if golden:
				draw_rect(rect, GOLDEN_TINT)
			draw_cracks(self, rect, progress)


## 掘る進み（0〜1）に合わせたヒビ。タイトルの鉱夫が掘るブロックも同じに描く（0089）。
static func draw_cracks(canvas: CanvasItem, rect: Rect2, progress: float) -> void:
	for i in ceili(progress * CRACK_DIRECTIONS.size()):
		canvas.draw_line(rect.get_center(), rect.get_center() + CRACK_DIRECTIONS[i] * CELL * 0.4, CRACK_COLOR, 2.0)
