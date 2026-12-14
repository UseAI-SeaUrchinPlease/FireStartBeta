class_name TitleScene
extends Control
## タイトルの背景の場面（0055）。キービジュアルどおり、虹の焚き火を中央に、下にブロックの地面、左に鉱夫。
## 鉱夫は右へ歩きながら、焚き火の両脇に積んだブロックをつるはしで掘って壊す（0089）。壊れたブロックは 3px の片（0088）になって
## 弧を描いて炎の奥へ流れ込み、上から落ちてきて戻る。鉱夫は右端から出て左端から入り直す。位置は画面の大きさから出す。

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
## 焚き火の両脇に積むブロック（焚き火の中心からのマス、下の段が 0）。同じ列は上から掘る。
const STACKS: Array[Dictionary] = [
	{"cell": Vector2i(-3, 0), "block": Rules.Block.WOOD},
	{"cell": Vector2i(2, 0), "block": Rules.Block.GOLD},
	{"cell": Vector2i(3, 0), "block": Rules.Block.STONE},
	{"cell": Vector2i(3, 1), "block": Rules.Block.DIAMOND},
	{"cell": Vector2i(-5, 0), "block": Rules.Block.COPPER},
	{"cell": Vector2i(5, 0), "block": Rules.Block.WOOD},
]
const CAMPFIRE_SCALE := 2.0
## タイトルの炎の大きさ（0087）。ふつうの色（金・虹の帯なし）。焚き火ごと2倍で置くので、炎は中で 1ドット = 1px にして画面の 2px にそろえる。
const FIRE_SIZE := 0.6
## 鉱夫の大きさ（キャラの 16×30 の2倍）と、開いたときの左端の位置（焚き火の中心から。銅と木の間で、木のすぐ左）。
const MINER_SIZE := Vector2(32, 60)
const MINER_X := -128.0
## 歩く速さ（px/秒）と、弾む一歩の秒数・高さ。
const WALK_SPEED := 100.0
const STEP_SECONDS := 0.25
const BOB := 2.0
## 何回振り下ろしたら壊れるか。
const DIG_STRIKES := 3
## 鉱夫が列を通り過ぎてからブロックが落ち始めるまでの秒数と、上端から落ちる秒数。
const RETURN_WAIT := 0.6
const FALL_SECONDS := 0.5
## 壊れる音・着いた音はラン中より小さく鳴らす（theme の曲を邪魔しない）。
const QUIET_DB := -10.0
## 粒が飛び込む先（焚き火の中心から）。
const FIRE_TARGET := Vector2(0, -40)

## 飛んでいる粒。
var pieces: Array[Shards] = []
## 積んだブロック {cell, block, strikes（振り下ろした回数）, gone（壊れて、まだ着いていない）, wait（通り過ぎてからの秒数）, fall（落ちて何秒。落ちていなければ負）}。
var stacks: Array[Dictionary] = []
## 鉱夫の左端（焚き火の中心から）。
var miner_x := MINER_X
## 振りの進み（0〜1、振っていなければ負。Player と同じ）。
var swing := -1.0
## 掘っているブロック（stacks の1つ。歩いている間は空）。
var digging: Dictionary = {}
## 小窓を開いている間は音を鳴らさない（Title が決める）。
var muted := false
var _walking_for := 0.0
var _grain: Array[Vector2] = []
## 鉱夫は焚き火より先に描くので、炎の奥を通る。
var _miner := Node2D.new()
## 地面と積んだブロックは焚き火より手前に描く（炎の輪や光の筋が地面の奥へ回る）。
var _front := Node2D.new()
## 粒は焚き火より先に描くので、炎の奥へ入って見える。
var _behind := Node2D.new()

@onready var _campfire: Campfire = $Campfire


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	for stack in STACKS:
		stacks.append({"cell": stack.cell, "block": stack.block, "strikes": 0, "gone": false, "wait": 0.0, "fall": -1.0})
	_campfire.scale = Vector2.ONE * CAMPFIRE_SCALE
	_campfire.ratio = 1.0
	_campfire.fixed_size = FIRE_SIZE
	_campfire.dot = 1.0
	_campfire.settle()
	Shards.prepare()
	add_child(_miner)
	move_child(_miner, _campfire.get_index())
	_miner.draw.connect(_draw_miner)
	add_child(_behind)
	move_child(_behind, _campfire.get_index())
	add_child(_front)
	_front.draw.connect(_draw_front)
	resized.connect(_layout)
	_layout()


func _process(delta: float) -> void:
	step(delta)


## 鉱夫・積んだブロック・粒を進める。テストは _process を止めてこれを直接呼ぶ。
func step(delta: float) -> void:
	_move_miner(delta)
	for stack in stacks:
		_restore(stack, delta)
	for piece in pieces:
		piece.advance(delta)
	pieces.assign(pieces.filter(func(piece: Shards) -> bool: return not piece.done()))
	_miner.queue_redraw()
	_front.queue_redraw()


## 前の列にブロックがあれば掘り、なければ右へ歩く。
func _move_miner(delta: float) -> void:
	var right := miner_x + MINER_SIZE.x
	var wall := INF
	for stack in stacks:
		if not stack.gone and _column_left(stack) >= right - 0.01:
			wall = minf(wall, _column_left(stack))
	if wall - right <= 0.01:
		_walking_for = 0.0
		digging = {}
		for stack in stacks:
			if not stack.gone and _column_left(stack) == wall and (digging.is_empty() or stack.cell.y > digging.cell.y):
				digging = stack
		_dig(delta)
		return
	digging = {}
	swing = -1.0
	_walking_for += delta
	miner_x = minf(miner_x + WALK_SPEED * delta, wall - MINER_SIZE.x)
	if miner_x >= size.x / 2.0:
		miner_x = -size.x / 2.0 - MINER_SIZE.x


## つるはしを振り、振り下ろし切るたびにヒビを足して、決めた回数で壊す。
func _dig(delta: float) -> void:
	var before := swing
	swing = fposmod(maxf(swing, 0.0) + delta / Player.SWING_SECONDS, 1.0)
	if before >= Player.STRIKE_SHARE or swing < Player.STRIKE_SHARE:
		return
	digging.strikes += 1
	if digging.strikes < DIG_STRIKES:
		return
	var block: Rules.Block = digging.block
	digging.gone = true
	digging.strikes = 0
	digging.wait = 0.0
	swing = -1.0
	var piece := Shards.of_block(block, _cell_center(digging.cell))
	piece.target = _campfire.position + FIRE_TARGET * CAMPFIRE_SCALE
	piece.landed.connect(_on_fed.bind(block))
	_behind.add_child(piece)
	# step が進める。READY で _process が入り直すので、加えたあとに止める。
	piece.set_process(false)
	pieces.append(piece)
	digging = {}
	if not muted:
		Audio.play(Audio.BREAK_SOUNDS[block], 1.0, QUIET_DB)


## 片が着いた: ラン中と同じく炎をはねさせて着いた音を鳴らす。温度の数字は出さない。
func _on_fed(block: Rules.Block) -> void:
	_campfire.bump()
	if not muted:
		Audio.play(&"feed", Mining.FEED_PITCH[block], QUIET_DB)


## 壊れたブロックを戻す: 鉱夫が列を通り過ぎて少し待ってから、上端から落とす。上の段は下の段が着いてから落ちる。
func _restore(stack: Dictionary, delta: float) -> void:
	if not stack.gone:
		return
	if stack.fall >= 0.0:
		stack.fall += delta
		if stack.fall >= FALL_SECONDS:
			stack.gone = false
			stack.fall = -1.0
		return
	if miner_x < _column_left(stack) + Board.CELL:
		stack.wait = 0.0
		return
	var below := stacks.filter(func(other: Dictionary) -> bool: return other.cell == stack.cell - Vector2i(0, 1))
	if below.is_empty():
		stack.wait += delta
		if stack.wait >= RETURN_WAIT:
			stack.fall = 0.0
	elif not below[0].gone:
		stack.fall = 0.0


func _column_left(stack: Dictionary) -> float:
	return stack.cell.x * Board.CELL


## 積んだブロックの左上。落ちている間は、画面の上端のすぐ外からだんだん速く落ちる。
func _stack_corner(stack: Dictionary) -> Vector2:
	var corner := _cell_center(stack.cell) - Vector2.ONE * Board.CELL / 2.0
	if stack.fall >= 0.0:
		corner.y = lerpf(-Board.CELL, corner.y, pow(stack.fall / FALL_SECONDS, 2.0))
	return corner


## 鉱夫の絵の左上。歩いている間は一歩ごとに弾む。
func miner_corner() -> Vector2:
	var bob := roundf(BOB * absf(sin(PI * _walking_for / STEP_SECONDS)))
	return Vector2(roundf(size.x / 2.0 + miner_x), _ground_top() - MINER_SIZE.y - bob)


func _layout() -> void:
	_campfire.position = Vector2(size.x / 2.0, _ground_top() - Campfire.BASE_RECT.end.y * CAMPFIRE_SCALE)
	# seed を固定して、組み直しても同じざらつきにする。
	var grain_rng := RandomNumberGenerator.new()
	grain_rng.seed = 1
	_grain.clear()
	for i in int(size.x * size.y / GRAIN_AREA):
		_grain.append(Vector2(grain_rng.randi_range(0, int(size.x)), grain_rng.randi_range(0, int(size.y))))
	queue_redraw()
	_miner.queue_redraw()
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


func _draw_miner() -> void:
	_miner.draw_texture_rect_region(Player.TEXTURE, Rect2(miner_corner(), MINER_SIZE), Player.TEXTURE_REGION)
	if digging.is_empty():
		_draw_pickaxe(_miner)


## つるはしをキャラの2倍で手に持たせる（ラン中と同じ振り方。0069）。
func _draw_pickaxe(canvas: CanvasItem) -> void:
	var zoom := MINER_SIZE / Player.SIZE
	canvas.draw_set_transform(miner_corner() + MINER_SIZE / 2.0 + Player.HAND * zoom, deg_to_rad(Player.swing_degrees(swing)), zoom)
	canvas.draw_texture(Player.PICKAXE, -Player.PICKAXE_GRIP)
	canvas.draw_set_transform(Vector2.ZERO)


func _draw_front() -> void:
	# 地面は中央の焚き火から左右へ同じ並びにして、画面が広がっても左右がそろうようにする。
	var columns := ceili(size.x / Board.CELL / 2.0) + 1
	for row in GROUND_ROWS:
		for i in range(-columns, columns):
			var block := GROUND_PATTERN[posmod(i + row * 3, GROUND_PATTERN.size())]
			_draw_block(_front, block, Vector2(size.x / 2.0 + i * Board.CELL, _ground_top() + row * Board.CELL), Board.CELL)
	for stack in stacks:
		if stack.gone and stack.fall < 0.0:
			continue
		var corner := _stack_corner(stack)
		_draw_block(_front, stack.block, corner, Board.CELL)
		if stack.strikes > 0:
			var rect := Rect2(corner, Vector2.ONE * Board.CELL)
			_front.draw_rect(rect, Board.DIGGING_TINT)
			Board.draw_cracks(_front, rect, float(stack.strikes) / DIG_STRIKES, Board.crack_variant(stack.cell), stack.block)
	# 掘っている間のつるはしは、当たるブロックより手前に描く。
	if not digging.is_empty():
		_draw_pickaxe(_front)


func _draw_block(canvas: CanvasItem, block: Rules.Block, at: Vector2, side: float) -> void:
	canvas.draw_texture_rect_region(Board.TEXTURES[block], Rect2(at, Vector2.ONE * side), Board.TEXTURE_REGIONS[block])
