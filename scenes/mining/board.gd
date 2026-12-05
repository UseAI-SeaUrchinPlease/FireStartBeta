class_name Board
extends Node2D
## 盤面のマスと掘る途中の進み具合。座標はこのノードのローカルで、列と行に CELL をかけた位置。

signal block_broken(block: Rules.Block, global_center: Vector2, cell: Vector2i, by: By)

## 何で壊れたか。連鎖と爆裂は「掘る」と「連鎖」から起きるかどうかが違う（Mining）。
enum By { DIG, CHAIN, BLAST, METEOR, MAGNET }

const CELL := 32
const EMPTY_COLOR := Color("1b1620")
const COLORS: Dictionary[Rules.Block, Color] = {
	Rules.Block.WOOD: Color("7d4e22"),
	Rules.Block.STONE: Color("737a85"),
	Rules.Block.DIAMOND: Color("27bcd6"),
	Rules.Block.GOLD: Color("c48f18"),
}
const CRACK_COLOR := Color(0.08, 0.05, 0.05, 0.85)
const CRACK_DIRECTIONS: Array[Vector2] = [Vector2(-0.8, -0.6), Vector2(0.7, 0.7), Vector2(0.6, -0.8)]

## 石の採掘時間に掛ける倍率（カード「石砕き」）。
var stone_dig_rate := 1.0
## 黄金時代のあいだブロックに重ねる金の色。
var golden := false:
	set(value):
		golden = value
		queue_redraw()

const GOLDEN_TINT := Color(1.0, 0.84, 0.29, 0.35)

var _generator: ColumnGenerator
var _columns: Array[Array] = []
var _progress: Dictionary[Vector2i, float] = {}
var _view_left := 0.0
var _view_width := 640.0


func setup(seed_value: int, diamond_bonus := 0.0, gold_chance := 0.0) -> void:
	_generator = ColumnGenerator.new(seed_value, diamond_bonus, gold_chance)
	_columns.clear()
	_progress.clear()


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


func cell_of(local_position: Vector2) -> Vector2i:
	return Vector2i((local_position / CELL).floor())


## ブロックがあれば掘り進めて true を返す。
func dig(cell: Vector2i, amount: float) -> bool:
	var block := block_at(cell)
	if block == Rules.Block.EMPTY:
		return false
	_progress[cell] = _progress.get(cell, 0.0) + amount
	if _progress[cell] >= dig_seconds(block):
		break_block(cell)
	queue_redraw()
	return true


func break_block(cell: Vector2i, by := By.DIG) -> void:
	var block := block_at(cell)
	if block == Rules.Block.EMPTY:
		return
	_progress.erase(cell)
	_columns[cell.x][cell.y] = Rules.Block.EMPTY
	queue_redraw()
	block_broken.emit(block, to_global((Vector2(cell) + Vector2(0.5, 0.5)) * CELL), cell, by)


## 熱を出さずにマスを空ける（カード「不死鳥」で足場を消す）。
func clear_block(cell: Vector2i) -> void:
	if block_at(cell) == Rules.Block.EMPTY:
		return
	_progress.erase(cell)
	_columns[cell.x][cell.y] = Rules.Block.EMPTY
	queue_redraw()


## ブロックのあるマスを別の素材に変える（カード「ダイヤの雨」）。
func set_block(cell: Vector2i, block: Rules.Block) -> void:
	if block_at(cell) == Rules.Block.EMPTY:
		return
	_progress.erase(cell)
	_columns[cell.x][cell.y] = block
	queue_redraw()


func dig_seconds(block: Rules.Block) -> float:
	if block == Rules.Block.GOLD:
		return Rules.dig_seconds[Rules.Block.WOOD]
	return Rules.dig_seconds[block] * (stone_dig_rate if block == Rules.Block.STONE else 1.0)


func scroll_to(left: float, width: float) -> void:
	_view_left = left
	_view_width = width
	position.x = -left
	queue_redraw()


func _draw() -> void:
	var first := floori(_view_left / CELL)
	var last := floori((_view_left + _view_width) / CELL)
	for x in range(first, last + 1):
		for y in ColumnGenerator.ROWS:
			var cell := Vector2i(x, y)
			var rect := Rect2(Vector2(cell) * CELL, Vector2(CELL, CELL))
			draw_rect(rect, EMPTY_COLOR)
			var block := block_at(cell)
			if block == Rules.Block.EMPTY:
				continue
			var progress: float = _progress.get(cell, 0.0) / dig_seconds(block)
			draw_rect(rect.grow(-1), COLORS[block].lightened(0.25) if progress > 0.0 else COLORS[block])
			if golden:
				draw_rect(rect.grow(-1), GOLDEN_TINT)
			for i in ceili(progress * CRACK_DIRECTIONS.size()):
				draw_line(rect.get_center(), rect.get_center() + CRACK_DIRECTIONS[i] * CELL * 0.4, CRACK_COLOR, 2.0)
