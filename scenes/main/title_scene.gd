class_name TitleScene
extends Control
## タイトルの背景の場面（0055）。キービジュアルどおり、虹の焚き火を中央に、下にブロックの地面、左に鉱夫。
## 焚き火の両脇に積んだブロックから粒（3px の片。0088）が弧を描いて炎の奥へ流れ込む。位置は画面の大きさから出す。

const BACKGROUND := Color("1b1620")
## 背景のざらつきの点の色と、何 px² に1点打つか。
const GRAIN_COLORS: Array[Color] = [Color("231c29"), Color("15111a")]
const GRAIN_AREA := 40.0
## 地面の段数。ブロックはマスと同じ 32px。
const GROUND_ROWS := 2
## 地面に並べる素材（左から繰り返す）。
const GROUND_PATTERN: Array[Rules.Block] = [
	Rules.Block.STONE, Rules.Block.WOOD, Rules.Block.STONE, Rules.Block.STONE, Rules.Block.GOLD,
	Rules.Block.STONE, Rules.Block.WOOD, Rules.Block.DIAMOND, Rules.Block.STONE, Rules.Block.COPPER,
]
## 焚き火の両脇に積むブロック（焚き火の中心からのマス、下の段が 0）。
const STACKS: Array[Dictionary] = [
	{"cell": Vector2i(-3, 0), "block": Rules.Block.WOOD},
	{"cell": Vector2i(2, 0), "block": Rules.Block.GOLD},
	{"cell": Vector2i(3, 0), "block": Rules.Block.STONE},
	{"cell": Vector2i(3, 1), "block": Rules.Block.DIAMOND},
]
const CAMPFIRE_SCALE := 2.0
## タイトルの炎の大きさ（0087）。ふつうの色（金・虹の帯なし）。焚き火ごと2倍で置くので、炎は中で 1ドット = 1px にして画面の 2px にそろえる。
const FIRE_SIZE := 0.6
## 鉱夫の大きさ（キャラの 16×30 の2倍）と、焚き火の中心からの横の位置。
const MINER_SIZE := Vector2(32, 60)
const MINER_X := -128.0
## 粒を出す間隔（1粒が 24 片）。
const SPAWN_SECONDS := 0.3
## 粒が飛び込む先（焚き火の中心から）。
const FIRE_TARGET := Vector2(0, -40)

## 素材のばらつき。テストは seed を決める。
var rng := RandomNumberGenerator.new()
## 飛んでいる粒。
var pieces: Array[Shards] = []
var _spawned := 0
var _spawn_wait := 0.0
var _grain: Array[Vector2] = []
## 地面と積んだブロックは焚き火より手前に描く（炎の輪や光の筋が地面の奥へ回る）。
var _front := Node2D.new()
## 粒は焚き火より先に描くので、炎の奥へ入って見える。
var _behind := Node2D.new()

@onready var _campfire: Campfire = $Campfire


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	rng.randomize()
	_campfire.scale = Vector2.ONE * CAMPFIRE_SCALE
	_campfire.ratio = 1.0
	_campfire.fixed_size = FIRE_SIZE
	_campfire.dot = 1.0
	_campfire.settle()
	Shards.prepare()
	add_child(_behind)
	move_child(_behind, _campfire.get_index())
	add_child(_front)
	_front.draw.connect(_draw_front)
	resized.connect(_layout)
	_layout()


func _process(delta: float) -> void:
	step(delta)


## 粒を進め、間隔ごとに出す。テストは _process を止めてこれを直接呼ぶ。
func step(delta: float) -> void:
	_spawn_wait -= delta
	while _spawn_wait <= 0.0:
		_spawn_wait += SPAWN_SECONDS
		var stack: Dictionary = STACKS[rng.randi() % STACKS.size()]
		var piece := Shards.of_block(stack.block, _cell_center(stack.cell))
		piece.target = _campfire.position + FIRE_TARGET * CAMPFIRE_SCALE
		_behind.add_child(piece)
		# step が進める。READY で _process が入り直すので、加えたあとに止める。
		piece.set_process(false)
		pieces.append(piece)
		_spawned += 1
	for piece in pieces:
		piece.advance(delta)
	pieces.assign(pieces.filter(func(piece: Shards) -> bool: return not piece.done()))


func _layout() -> void:
	_campfire.position = Vector2(size.x / 2.0, _ground_top() - Campfire.BASE_RECT.end.y * CAMPFIRE_SCALE)
	# seed を固定して、組み直しても同じざらつきにする。
	var grain_rng := RandomNumberGenerator.new()
	grain_rng.seed = 1
	_grain.clear()
	for i in int(size.x * size.y / GRAIN_AREA):
		_grain.append(Vector2(grain_rng.randi_range(0, int(size.x)), grain_rng.randi_range(0, int(size.y))))
	queue_redraw()
	_front.queue_redraw()


func _ground_top() -> float:
	return size.y - GROUND_ROWS * Board.CELL


## 焚き火の両脇に積んだマスの真ん中。横のマスは地面のマスとそろえる。
func _cell_center(cell: Vector2i) -> Vector2:
	return Vector2(size.x / 2.0 + (cell.x + 0.5) * Board.CELL, _ground_top() - (cell.y + 0.5) * Board.CELL)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	for i in _grain.size():
		draw_rect(Rect2(_grain[i], Vector2.ONE), GRAIN_COLORS[i % GRAIN_COLORS.size()])
	draw_texture_rect_region(Player.TEXTURE,
		Rect2(Vector2(size.x / 2.0 + MINER_X, _ground_top() - MINER_SIZE.y), MINER_SIZE), Player.TEXTURE_REGION)


func _draw_front() -> void:
	# 地面は中央の焚き火から左右へ同じ並びにして、画面が広がっても左右がそろうようにする。
	var columns := ceili(size.x / Board.CELL / 2.0) + 1
	for row in GROUND_ROWS:
		for i in range(-columns, columns):
			var block := GROUND_PATTERN[posmod(i + row * 3, GROUND_PATTERN.size())]
			_draw_block(_front, block, Vector2(size.x / 2.0 + i * Board.CELL, _ground_top() + row * Board.CELL), Board.CELL)
	for stack in STACKS:
		_draw_block(_front, stack.block, _cell_center(stack.cell) - Vector2.ONE * Board.CELL / 2.0, Board.CELL)


func _draw_block(canvas: CanvasItem, block: Rules.Block, at: Vector2, side: float) -> void:
	canvas.draw_texture_rect_region(Board.TEXTURES[block], Rect2(at, Vector2.ONE * side), Board.TEXTURE_REGIONS[block])
