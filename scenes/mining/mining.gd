class_name Mining
extends Node2D
## ランの状態（フェーズ・温度・残り時間・スクロール）を持ち、ゲームオーバーで finished を出す。

signal finished(result: Dictionary)

enum Cause { COLD, CAUGHT, GAVE_UP }

const BOARD_TOP := 168.0
const FLY_SECONDS := 0.5
const NO_CELL := Vector2i(-1, -1)
## 左の空き列の中段（マス単位）。
const START_CELL := Vector2(2.5, 3.0)

var phase := 1
var heat := 0.0
var total_heat := 0.0
var time_left := Rules.phase_seconds
var elapsed := 0.0
var scroll_x := 0.0
var dig_speed := 1.0
## 1 = カーソルのマスだけ。広げ方はカードの PR で決める。
var dig_range := 1

var _over := false

@onready var _board: Board = %Board
@onready var _player: Player = %Player
@onready var _campfire: Campfire = %Campfire
@onready var _flying: Node2D = %Flying
@onready var _hud: Hud = %Hud
@onready var _pause_menu: PauseMenu = %PauseMenu


func _ready() -> void:
	_board.position.y = BOARD_TOP
	_board.setup(randi())
	_board.block_broken.connect(_on_block_broken)
	_player.position = START_CELL * Board.CELL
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
	scroll_x += Rules.scroll_speed(phase) * delta
	_board.scroll_to(scroll_x, _view_width())
	_player.move(direction, delta, _board, scroll_x + _view_width())
	if hovered != NO_CELL:
		_board.dig(hovered, delta * dig_speed)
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
		time_left = Rules.phase_seconds
		Audio.play(&"phase_clear")
		_hud.show_phase(phase)
	_refresh()


func _hovered_cell() -> Vector2i:
	var mouse := get_viewport().get_mouse_position()
	if mouse.y < BOARD_TOP:
		return NO_CELL
	return _board.cell_of(_board.to_local(mouse))


func _on_block_broken(block: Rules.Block, from: Vector2) -> void:
	Audio.play(&"break")
	var piece := Polygon2D.new()
	piece.polygon = PackedVector2Array([Vector2(-4, -4), Vector2(4, -4), Vector2(4, 4), Vector2(-4, 4)])
	piece.color = Board.COLORS[block]
	piece.position = from
	_flying.add_child(piece)
	var tween := piece.create_tween()
	tween.tween_property(piece, "position", _campfire.position, FLY_SECONDS) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(piece, "scale", Vector2(0.4, 0.4), FLY_SECONDS)
	tween.tween_callback(func() -> void:
		piece.queue_free()
		add_heat(Rules.heat[block]))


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
	_hud.show_state(heat, Rules.target_heat(phase), time_left, phase, Rules.scroll_speed(phase) / Rules.base_scroll_speed)


func _view_width() -> float:
	return get_viewport_rect().size.x
