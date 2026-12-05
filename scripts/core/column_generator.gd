class_name ColumnGenerator
extends RefCounted
## 盤面の列を左から順に作る。同じ seed なら同じ盤面になる（列は 0 から順に作ること）。

const ROWS := 6
const OPEN_COLUMNS := 5
const EMPTY_CHANCE := 0.03

var _rng := RandomNumberGenerator.new()
var _diamond_bonus := 0.0


## diamond_bonus はダイヤ率に足す分（カード「ダイヤの輝き」）。上限 0.26 は足したあとに掛かる。
func _init(seed_value: int, diamond_bonus := 0.0) -> void:
	_rng.seed = seed_value
	_diamond_bonus = diamond_bonus


func column(index: int) -> Array[Rules.Block]:
	var cells: Array[Rules.Block] = []
	cells.resize(ROWS)
	if index < OPEN_COLUMNS:
		return cells
	var d := index - OPEN_COLUMNS
	var diamond_rate := minf(0.26, 0.015 + 0.0018 * d + _diamond_bonus)
	var wood_rate := maxf(0.12, 0.72 - 0.012 * d)
	for row in ROWS:
		if _rng.randf() < EMPTY_CHANCE:
			continue
		var roll := _rng.randf()
		if roll < diamond_rate:
			cells[row] = Rules.Block.DIAMOND
		elif roll < diamond_rate + wood_rate:
			cells[row] = Rules.Block.WOOD
		else:
			cells[row] = Rules.Block.STONE
	return cells
