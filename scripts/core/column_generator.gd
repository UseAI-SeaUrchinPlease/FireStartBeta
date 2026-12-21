class_name ColumnGenerator
extends RefCounted
## 盤面の列を左から順に作る。同じ seed なら同じ盤面になる（列は 0 から順に作ること）。

const ROWS := 6
const OPEN_COLUMNS := 5
const EMPTY_CHANCE := 0.03
## 1列の硬いブロックの上限（0138）。
const HARD_PER_COLUMN := 2

var _rng := RandomNumberGenerator.new()
var _diamond_bonus := 0.0
var _gold_rate_step := Rules.GOLD_RATE_STEP
var _gold_chance := 0.0
## 前の列の各行の硬いブロックが入る、つながった硬いブロックのかたまり（斜めも隣）の番号。0 は硬いブロックなし。
var _walls: Array[int] = []
## かたまりの番号 → いちばん上と下の行。
var _wall_rows: Dictionary[int, Vector2i] = {}
var _next_wall := 1


## diamond_bonus はダイヤ率に足す分（カード「ダイヤの輝き」）。上限 0.26 は足したあとに掛かる。
## gold_chance は木が金になる確率（カード「黄金の木」）。
func _init(seed_value: int, diamond_bonus := 0.0, gold_chance := 0.0) -> void:
	_rng.seed = seed_value
	_diamond_bonus = diamond_bonus
	_gold_chance = gold_chance
	_walls.resize(ROWS)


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
	# 硬いブロックも石の分から取る（0138）。上限を超えた分と、盤面を上から下までふさぐ分は石のまま。
	var hard_rate := Rules.hard_rate(d)
	# 奥へ行くほど石の分から金が出る（0140）。硬いブロックから石に戻したマスは含めない。
	var gold_rate := Rules.gold_rate(d, _gold_rate_step)
	var hard := 0
	var walls: Array[int] = []
	walls.resize(ROWS)
	for row in ROWS:
		if _rng.randf() < EMPTY_CHANCE:
			continue
		var roll := _rng.randf()
		if roll < diamond_rate:
			cells[row] = Rules.Block.DIAMOND
		elif roll < diamond_rate + wood_rate:
			# 黄金の木があるときだけ、木も金に変わるか乱数を引く。
			cells[row] = Rules.Block.GOLD if _gold_chance > 0.0 and _rng.randf() < _gold_chance else Rules.Block.WOOD
		elif roll < diamond_rate + wood_rate + copper_rate:
			cells[row] = Rules.Block.COPPER
		elif roll < diamond_rate + wood_rate + copper_rate + hard_rate:
			hard += 1
			cells[row] = Rules.Block.HARD if hard <= HARD_PER_COLUMN and _join_wall(walls, row) else Rules.Block.STONE
		elif roll < diamond_rate + wood_rate + copper_rate + hard_rate + gold_rate:
			cells[row] = Rules.Block.GOLD
		else:
			cells[row] = Rules.Block.STONE
	_walls = walls
	return cells


## 作っている列（walls）の row に硬いブロックを置き、隣のかたまりとつなげる。つなげると上の端から下の端までふさぐなら、置かずに false を返す。
func _join_wall(walls: Array[int], row: int) -> bool:
	var joined: Array[int] = []
	if row > 0:
		joined.append(walls[row - 1])
	for near in range(maxi(0, row - 1), mini(ROWS, row + 2)):
		joined.append(_walls[near])
	var rows := Vector2i(row, row)
	for wall in joined:
		if wall > 0:
			rows = Vector2i(mini(rows.x, _wall_rows[wall].x), maxi(rows.y, _wall_rows[wall].y))
	if rows == Vector2i(0, ROWS - 1):
		return false
	for near in ROWS:
		if walls[near] > 0 and walls[near] in joined:
			walls[near] = _next_wall
		if _walls[near] > 0 and _walls[near] in joined:
			_walls[near] = _next_wall
	walls[row] = _next_wall
	_wall_rows[_next_wall] = rows
	_next_wall += 1
	return true
