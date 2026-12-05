class_name Mining
extends Node2D
## ランの状態（フェーズ・温度・残り時間・スクロール）を持ち、ゲームオーバーで finished を出す。

signal finished(result: Dictionary)

enum Cause { COLD, CAUGHT, GAVE_UP }

const BOARD_TOP := 168.0
const FLY_SECONDS := 0.5
## 祝福で2個目からずらして飛ばす秒数と、火の粉を遅らせる秒数（試作）。
const PIECE_DELAY := 0.07
const SPARK_DELAY := 0.1
## 連続採掘はこれより長く掘らないと切れる。
const STREAK_RESET_SECONDS := 0.4
## 連鎖が続く深さの上限（試作）。
const CHAIN_DEPTH := 12
const NO_CELL := Vector2i(-1, -1)
## 左の空き列の中段（マス単位）。
const START_CELL := Vector2(2.5, 3.0)

var phase := 1
var heat := 0.0
var total_heat := 0.0
var time_left := Rules.phase_seconds
var elapsed := 0.0
var scroll_x := 0.0
## 持っているカード {id: レベル}。add_child の前に入れる（main.gd・テスト）。
var cards: Dictionary = {}
## 確率の判定。テストは常に当たり・常に外れに差し替える。
var roll: Callable = func(chance: float) -> bool: return randf() < chance

var _over := false
var _dig_shape: Array[Vector2i] = []
var _streak := 0.0
var _idle := 0.0
var _chain_depth := 0

@onready var _board: Board = %Board
@onready var _player: Player = %Player
@onready var _campfire: Campfire = %Campfire
@onready var _flying: Node2D = %Flying
@onready var _hud: Hud = %Hud
@onready var _pause_menu: PauseMenu = %PauseMenu


func _ready() -> void:
	_board.position.y = BOARD_TOP
	_board.setup(randi(), Cards.diamond_bonus(cards))
	_board.stone_dig_rate = Cards.stone_dig_rate(cards)
	_board.block_broken.connect(_on_block_broken)
	_player.position = START_CELL * Board.CELL
	_player.speed = Rules.player_speed * Cards.move_speed(cards)
	_dig_shape = Cards.range_shape(cards)
	time_left = _phase_seconds()
	_pause_menu.show_cards(Cards.lines(cards))
	_pause_menu.gave_up.connect(_end.bind(Cause.GAVE_UP))
	_board.scroll_to(scroll_x, _view_width())
	_refresh()


func _process(delta: float) -> void:
	step(delta, Input.get_vector("move_left", "move_right", "move_up", "move_down"), _hovered_cell())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not _over:
		get_viewport().set_input_as_handled()
		_pause_menu.open()


## 1フレーム分進める。テストは _process を止めてこれを直接呼ぶ。
func step(delta: float, direction: Vector2, hovered: Vector2i) -> void:
	elapsed += delta
	time_left -= delta
	scroll_x += _scroll_speed() * delta
	_board.scroll_to(scroll_x, _view_width())
	_player.move(direction, delta, _board, scroll_x + _view_width())
	var dug := false
	if hovered != NO_CELL:
		var amount := delta * dig_rate()
		# 範囲の各マスがそれぞれ1マス分の速さで進む。カーソルが空きマスでも範囲のブロックは掘る。
		for offset in _dig_shape:
			dug = _board.dig(hovered + offset, amount) or dug
	if dug:
		_streak += delta
		_idle = 0.0
	else:
		_idle += delta
		if _idle > STREAK_RESET_SECONDS:
			_streak = 0.0
	if _player.right_edge() < scroll_x:
		_end(Cause.CAUGHT)
	elif time_left <= 0.0:
		_end(Cause.COLD)
	else:
		_refresh()


func add_heat(amount: float) -> void:
	if _over:
		return
	heat += amount
	total_heat += amount
	if heat >= Rules.target_heat(phase):
		phase += 1
		heat = 0.0
		time_left = _phase_seconds()
		Audio.play(&"phase_clear")
		_hud.show_phase(phase)
	_refresh()


## 採掘速度の倍率（採掘速度と連続採掘のカード）。
func dig_rate() -> float:
	return Cards.dig_speed(cards) * (1.0 + minf(Cards.streak_cap(cards), 0.1 * _streak))


func _hovered_cell() -> Vector2i:
	var mouse := get_viewport().get_mouse_position()
	if mouse.y < BOARD_TOP:
		return NO_CELL
	return _board.cell_of(_board.to_local(mouse))


func _on_block_broken(block: Rules.Block, from: Vector2, cell: Vector2i) -> void:
	Audio.play(&"break")
	var amount: float = Rules.heat[block] + Cards.heat_bonus(cards, block)
	for i in Cards.pieces(cards):
		_fly(Board.COLORS[block], amount, from, i * PIECE_DELAY)
	if _rolls(Cards.spark_chance(cards)):
		_fly(Cards.SPARK_COLOR, Cards.SPARK_HEAT, from, SPARK_DELAY)
	_chain_from(block, cell)


## 上下左右の同じ素材を連鎖で壊す。壊れたブロックからさらに連鎖する。
func _chain_from(block: Rules.Block, cell: Vector2i) -> void:
	var chance := Cards.chain_chance(cards)
	if chance <= 0.0 or _chain_depth >= CHAIN_DEPTH:
		return
	_chain_depth += 1
	for direction: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		var next := cell + direction
		if _board.block_at(next) == block and _rolls(chance):
			_board.break_block(next)
	_chain_depth -= 1


func _fly(color: Color, amount: float, from: Vector2, delay: float) -> void:
	var piece := Polygon2D.new()
	piece.polygon = PackedVector2Array([Vector2(-4, -4), Vector2(4, -4), Vector2(4, 4), Vector2(-4, 4)])
	piece.color = color
	piece.position = from
	_flying.add_child(piece)
	var tween := piece.create_tween()
	tween.tween_interval(delay)
	tween.tween_property(piece, "position", _campfire.position, FLY_SECONDS) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(piece, "scale", Vector2(0.4, 0.4), FLY_SECONDS)
	tween.tween_callback(func() -> void:
		piece.queue_free()
		add_heat(amount))


func _rolls(chance: float) -> bool:
	return chance > 0.0 and roll.call(chance)


func _end(cause: Cause) -> void:
	if _over:
		return
	_over = true
	set_process(false)
	for piece in _flying.get_children():
		piece.queue_free()
	Audio.play(&"game_over")
	finished.emit({
		"cause": cause,
		"phase": phase,
		"total_heat": total_heat,
		"seconds": elapsed,
	})


func _refresh() -> void:
	_campfire.ratio = heat / Rules.target_heat(phase)
	_hud.show_state(heat, Rules.target_heat(phase), time_left, phase, _scroll_speed() / Rules.base_scroll_speed)


func _phase_seconds() -> float:
	return Rules.phase_seconds + Cards.extra_seconds(cards)


func _scroll_speed() -> float:
	return Rules.scroll_speed(phase) * Cards.scroll_rate(cards)


func _view_width() -> float:
	return get_viewport_rect().size.x
