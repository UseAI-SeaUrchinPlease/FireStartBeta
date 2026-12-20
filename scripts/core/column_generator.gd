class_name ColumnGenerator
extends RefCounted
## 盤面の列を左から順に作る。同じ seed なら同じ盤面になる（列は 0 から順に作ること）。

const ROWS := 6
const OPEN_COLUMNS := 5
const EMPTY_CHANCE := 0.03

var _rng := RandomNumberGenerator.new()
var _diamond_bonus := 0.0
var _gold_chance := 0.0


## diamond_bonus はダイヤ率に足す分（カード「ダイヤの輝き」）。上限 0.26 は足したあとに掛かる。
## gold_chance は木が金になる確率（カード「黄金の木」）。
func _init(seed_value: int, diamond_bonus := 0.0, gold_chance := 0.0) -> void:
	_rng.seed = seed_value
	_diamond_bonus = diamond_bonus
	_gold_chance = gold_chance


## ラン中にカードが変わったとき（#149）。これから作る列から効く。
func set_rates(diamond_bonus: float, gold_chance: float) -> void:
	_diamond_bonus = diamond_bonus
	_gold_chance = gold_chance


func column(index: int) -> Array[Rules.Block]:
	var cells: Array[Rules.Block] = []
	cells.resize(ROWS)
	if index < OPEN_COLUMNS:
		return cells
	var d := index - OPEN_COLUMNS
	var diamond_rate := minf(0.26, 0.015 + 0.0018 * d + _diamond_bonus)
	var wood_rate := maxf(0.12, 0.72 - 0.012 * d)
	# 銅は石の分から取る。乱数は増やさない（0043）。
	var copper_rate := minf(0.18, 0.02 + 0.002 * d)
	for row in ROWS:
		if _rng.randf() < EMPTY_CHANCE:
			continue
		var roll := _rng.randf()
		if roll < diamond_rate:
			cells[row] = Rules.Block.DIAMOND
		elif roll < diamond_rate + wood_rate:
			# 黄金の木がないときは乱数を引かず、同じ seed なら今までと同じ盤面にする。
			cells[row] = Rules.Block.GOLD if _gold_chance > 0.0 and _rng.randf() < _gold_chance else Rules.Block.WOOD
		elif roll < diamond_rate + wood_rate + copper_rate:
			cells[row] = Rules.Block.COPPER
		else:
			cells[row] = Rules.Block.STONE
	return cells
