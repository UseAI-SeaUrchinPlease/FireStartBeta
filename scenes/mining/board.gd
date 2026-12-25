class_name Board
extends Node2D
## 盤面のマスと掘る途中の進み具合。掘るのをやめたマスは少しおいて元に戻る（0082）。座標はこのノードのローカルで、列と行に CELL をかけた位置。

signal block_broken(block: Rules.Block, global_center: Vector2, cell: Vector2i, by: By, green: bool)

## 何で壊れたか。連鎖と爆裂は「掘る」と「連鎖」から起きるかどうかが違う（Mining）。
enum By { DIG, CHAIN, BLAST, METEOR, MAGNET }

const CELL := 32
const EMPTY_COLOR := Color(Color("1b1620"), 0.4)
## 空きマスに描くマスの区切りの線（0070）。ブロックは上に描くので、空きマスにだけ見える。
const GRID_COLOR := Color(1, 1, 1, 0.06)
## 素材の絵（images/。1000×1000 の真ん中に描かれている）。
## shortcut: 1000×1000 のまま読んで切り出して描く。重ければ 32px に縮めた版を作る。
const TEXTURES: Dictionary[Rules.Block, Texture2D] = {
	Rules.Block.WOOD: preload("res://images/wood_planks.png"),
	Rules.Block.EMBER: preload("res://images/ember.png"),
	Rules.Block.STONE: preload("res://images/stone.png"),
	Rules.Block.COPPER: preload("res://images/copper.png"),
	Rules.Block.GOLD: preload("res://images/gold.png"),
	Rules.Block.DIAMOND: preload("res://images/diamond.png"),
	Rules.Block.HARD: preload("res://images/hard.png"),
}
## 絵を切り出す範囲（素材の中で描かれている所）。木は 128px 角、ほかは 122×128px なので素材ごとに持つ。
## 範囲いっぱいをマスに描くので、隣り合ってもすき間が出ない（木以外は横が少し伸びる）。
const TEXTURE_REGIONS: Dictionary[Rules.Block, Rect2] = {
	Rules.Block.WOOD: Rect2(436, 436, 128, 128),
	Rules.Block.EMBER: Rect2(439, 436, 122, 128),
	Rules.Block.STONE: Rect2(439, 436, 122, 128),
	Rules.Block.COPPER: Rect2(439, 436, 122, 128),
	Rules.Block.GOLD: Rect2(439, 436, 122, 128),
	Rules.Block.DIAMOND: Rect2(439, 436, 122, 128),
	Rules.Block.HARD: Rect2(436, 436, 128, 128),
}
## 掘っている途中のブロックに重ねる明るさ。
const DIGGING_TINT := Color(1, 1, 1, 0.25)
## ヒビ。素材の絵と同じ 16×16 のドット（32px のマスで 2px）に描き、掘る進みで4段階に伸びる（0090）。
## ヒビの色は素材の絵の平均の色から作る。明るさに CRACK_VALUE を掛け、鮮やかさに CRACK_SATURATION を掛ける（灰の石は灰のまま暗くなる）。
const CRACK_VALUE := 0.55
const CRACK_SATURATION := 1.4
const CRACK_ALPHA := 0.9
## ヒビの右下のふちに重ねる明るさ。割れ目の厚みに見せる。
const CRACK_EDGE_COLOR := Color(1, 1, 1, 0.22)
const CRACK_GRID := 16
const CRACK_STAGES := 4
## ヒビの形の数。マスごとにどれかを使う。
const CRACK_VARIANTS := 8
## 段階ごとに枝が伸びるドットの数。
const CRACK_STEPS: Array[int] = [3, 3, 3, 4]

## ヒビの形（CRACK_VARIANTS 個）。1つの形は {Vector2i ドット: 出てくる段階 1〜4}。初めて使うときに作る。
static var _crack_patterns: Array[Dictionary] = []
## 素材ごとのヒビの色。初めて使うときに絵から作る。
static var _crack_colors: Dictionary[Rules.Block, Color] = {}

## 素材ごとの採掘時間に掛ける倍率（砕きのカード）。ない素材は 1。
var dig_time_rates: Dictionary[Rules.Block, float] = {}
## 黄金時代のあいだブロックに重ねる金の色。
var golden := false:
	set(value):
		golden = value
		queue_redraw()

const GOLDEN_TINT := Color(1.0, 0.84, 0.29, 0.35)
const GREEN_TINT := Color(0.55, 1.0, 0.55)
const GREEN_MARK := Color("a8ff8a")

var _generator: ColumnGenerator
var _columns: Array[Array] = []
## 素材の抽選に影響しないよう、緑の印は別の乱数で決める。
var _green_rng := RandomNumberGenerator.new()
var _green_cells: Dictionary[Vector2i, bool] = {}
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
	_green_rng.seed = seed_value ^ 0x144
	_green_cells.clear()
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
		var index := _columns.size()
		var column := _generator.column(index)
		_columns.append(column)
		for row in ColumnGenerator.ROWS:
			if column[row] != Rules.Block.EMPTY and _green_rng.randf() < Rules.green_block_chance:
				_green_cells[Vector2i(index, row)] = true
	return _columns[cell.x][cell.y]


## 緑の印があるか。未生成の列も作ってから確かめる。
func is_green(cell: Vector2i) -> bool:
	return block_at(cell) != Rules.Block.EMPTY and _green_cells.has(cell)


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
	var green := _green_cells.erase(cell)
	block_broken.emit(block, to_global((Vector2(cell) + Vector2(0.5, 0.5)) * CELL), cell, by, green)


## 熱を出さずにマスを空ける（カード「不死鳥」で足場を消す）。
func clear_block(cell: Vector2i) -> void:
	if block_at(cell) == Rules.Block.EMPTY:
		return
	_progress.erase(cell)
	_idle.erase(cell)
	_columns[cell.x][cell.y] = Rules.Block.EMPTY
	_green_cells.erase(cell)
	queue_redraw()


## 生成した列を使い、空きマスにも火種を置く（0132）。
func place_ember(cell: Vector2i) -> void:
	block_at(cell)
	_green_cells.erase(cell)
	_columns[cell.x][cell.y] = Rules.Block.EMBER
	queue_redraw()


## ブロックのあるマスを別の素材に変える（カード「ダイヤの雨」）。
func set_block(cell: Vector2i, block: Rules.Block) -> void:
	if block_at(cell) == Rules.Block.EMPTY:
		return
	_progress.erase(cell)
	_idle.erase(cell)
	_columns[cell.x][cell.y] = block
	_green_cells.erase(cell)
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
	if block == Rules.Block.EMBER:
		return Rules.EMBER_DIG_SECONDS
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
			var green := _green_cells.has(cell)
			draw_texture_rect_region(TEXTURES[block], rect, TEXTURE_REGIONS[block], GREEN_TINT if green else Color.WHITE)
			if progress > 0.0:
				draw_rect(rect, DIGGING_TINT)
			if golden:
				draw_rect(rect, GOLDEN_TINT)
			if green:
				# 色に加えて右上に小さな十字の光を描く。
				draw_rect(Rect2(rect.position + Vector2(24, 2), Vector2(2, 6)), GREEN_MARK)
				draw_rect(Rect2(rect.position + Vector2(22, 4), Vector2(6, 2)), GREEN_MARK)
			draw_cracks(self, rect, progress, crack_variant(cell), block)


## マスが使うヒビの形。同じマスはいつも同じ形になる。
static func crack_variant(cell: Vector2i) -> int:
	return posmod(hash(cell), CRACK_VARIANTS)


## 掘る進み（0〜1）で見せるヒビの段階（0 はヒビなし）。
static func crack_stage(progress: float) -> int:
	return clampi(ceili(progress * CRACK_STAGES), 0, CRACK_STAGES)


## 段階 stage までに出ているヒビのドット。
static func crack_dots(variant: int, stage: int) -> Array[Vector2i]:
	var dots: Array[Vector2i] = []
	var pattern := _crack_pattern(variant)
	for dot: Vector2i in pattern:
		if pattern[dot] <= stage:
			dots.append(dot)
	return dots


## 掘る進み（0〜1）に合わせたヒビ。タイトルの鉱夫が掘るブロックも同じに描く（0089）。
static func draw_cracks(canvas: CanvasItem, rect: Rect2, progress: float, variant: int, block: Rules.Block) -> void:
	var dots := crack_dots(variant, crack_stage(progress))
	if dots.is_empty():
		return
	var size := rect.size / CRACK_GRID
	var on: Dictionary[Vector2i, bool] = {}
	for dot in dots:
		on[dot] = true
	for dot in dots:
		var edge := dot + Vector2i(1, 1)
		if not on.has(edge) and edge.x < CRACK_GRID and edge.y < CRACK_GRID:
			canvas.draw_rect(Rect2(rect.position + Vector2(edge) * size, size), CRACK_EDGE_COLOR)
	var color := crack_color(block)
	for dot in dots:
		canvas.draw_rect(Rect2(rect.position + Vector2(dot) * size, size), color)


## 素材のヒビの色: 絵の平均の色を暗く、鮮やかにしたもの。
static func crack_color(block: Rules.Block) -> Color:
	if not _crack_colors.has(block):
		var image := TEXTURES[block].get_image().get_region(Rect2i(TEXTURE_REGIONS[block]))
		image.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
		var average := image.get_pixel(0, 0)
		_crack_colors[block] = Color.from_hsv(average.h, minf(average.s * CRACK_SATURATION, 1.0), average.v * CRACK_VALUE, CRACK_ALPHA)
	return _crack_colors[block]


static func _crack_pattern(variant: int) -> Dictionary:
	if _crack_patterns.is_empty():
		for i in CRACK_VARIANTS:
			_crack_patterns.append(_make_crack_pattern(i))
	return _crack_patterns[posmod(variant, CRACK_VARIANTS)]


## 真ん中近くから3本の枝が外へ曲がりながら伸び、3段階目と4段階目で枝分かれする。seed は形の番号で決まる。
static func _make_crack_pattern(variant: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = variant + 1
	var center := CRACK_GRID * 0.5 - 1.0
	var origin := Vector2(center + rng.randi_range(-1, 1), center + rng.randi_range(-1, 1))
	var pattern: Dictionary = {Vector2i(origin): 1}
	# 枝は {pos: 今の位置, angle: 進む向き}。
	var branches: Array[Dictionary] = []
	var start := rng.randf() * TAU
	for i in 3:
		branches.append({"pos": origin, "angle": start + i * TAU / 3.0 + rng.randf_range(-0.4, 0.4)})
	for stage in range(1, CRACK_STAGES + 1):
		if stage >= 3:
			var parent: Dictionary = branches[rng.randi() % branches.size()]
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			branches.append({"pos": parent.pos, "angle": parent.angle + side * rng.randf_range(0.7, 1.1)})
		for branch in branches:
			for step in CRACK_STEPS[stage - 1]:
				branch.angle += rng.randf_range(-0.45, 0.45)
				var next: Vector2 = branch.pos + Vector2.from_angle(branch.angle)
				var dot := Vector2i(next.round())
				if dot.x < 0 or dot.y < 0 or dot.x >= CRACK_GRID or dot.y >= CRACK_GRID:
					break
				branch.pos = next
				if not pattern.has(dot) and not _fills_square(pattern, dot):
					pattern[dot] = stage
	return pattern


## dot を足すと 2×2 のかたまりができるか。かたまりは割れ目でなく穴に見える。
static func _fills_square(pattern: Dictionary, dot: Vector2i) -> bool:
	for corner: Vector2i in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0)]:
		var filled := 0
		for offset: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var other: Vector2i = dot + corner + offset
			if other != dot and pattern.has(other):
				filled += 1
		if filled == 3:
			return true
	return false
