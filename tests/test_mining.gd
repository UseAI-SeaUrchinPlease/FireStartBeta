extends Node

const MINING := preload("res://scenes/mining/Mining.tscn")
const TEST_SAVE_PATH := "user://beta_meta_test.json"

var _failures := 0
var _result: Dictionary = {}


func _ready() -> void:
	# 仮決めの数値を直してもテストが壊れないように固定値を入れる。
	Rules.phase_seconds = 10.0
	Rules.base_scroll_speed = 0.0
	Rules.dig_seconds = {Rules.Block.WOOD: 0.2, Rules.Block.STONE: 0.2, Rules.Block.DIAMOND: 0.2}
	Rules.heat = {Rules.Block.WOOD: 1.0, Rules.Block.STONE: 1.0, Rules.Block.DIAMOND: 1.0}
	await _run()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH))
	if _failures == 0:
		print("test_mining: OK")
	get_tree().quit(1 if _failures > 0 else 0)


func _run() -> void:
	var mining := _start()
	mining.add_heat(Rules.target_heat(1) - 1.0)
	_check(mining.phase == 1, "just below the target stays in phase 1")
	mining.step(4.0, Vector2.ZERO, Mining.NO_CELL)
	mining.add_heat(1.0)
	_check(mining.phase == 2 and mining.heat == 0.0, "reaching the target moves on at once and resets the heat")
	_check(mining.time_left == 10.0, "the next phase gets the full time")
	_check(mining.total_heat == Rules.target_heat(1), "total heat keeps what was collected")
	mining.step(10.1, Vector2.ZERO, Mining.NO_CELL)
	_check(_result.get("cause") == Mining.Cause.COLD, "running out of time below the target is game over")
	_check(_result.get("phase") == 2, "the result has the phase reached")
	mining.queue_free()

	mining = _start()
	var board: Board = mining.get_node("%Board")
	board.setup(1)
	var cell := Vector2i(5, 0)
	while board.block_at(cell) == Rules.Block.EMPTY:
		cell.y += 1
	mining.step(0.15, Vector2.ZERO, cell)
	mining.step(0.01, Vector2.ZERO, Mining.NO_CELL)
	mining.step(0.1, Vector2.ZERO, cell)
	_check(board.block_at(cell) == Rules.Block.EMPTY, "digging progress stays on the block while the cursor is away")
	_check(mining.get_node("%Flying").get_child_count() == 1, "the broken block flies to the fire")
	_check(mining.heat == 0.0, "heat waits until the piece reaches the fire")
	await get_tree().create_timer(Mining.FLY_SECONDS + 0.2).timeout
	_check(mining.heat == 1.0, "heat rises when the piece arrives")

	var player: Player = mining.get_node("%Player")
	var wall := false
	for row in [2, 3]:
		wall = wall or board.is_solid(Vector2i(5, row))
	for i in 60:
		mining.step(0.05, Vector2.RIGHT, Mining.NO_CELL)
	_check(not wall or player.right_edge() <= 5 * Board.CELL, "the player cannot walk into blocks")
	for i in 60:
		mining.step(0.05, Vector2.UP, Mining.NO_CELL)
	_check(player.position.y >= Player.SIZE / 2.0, "the player stays inside the board")
	mining.queue_free()

	Rules.base_scroll_speed = 1000.0
	mining = _start()
	mining.step(0.2, Vector2.ZERO, Mining.NO_CELL)
	_check(_result.get("cause") == Mining.Cause.CAUGHT, "the scroll catching the player is game over")
	mining.queue_free()
	Rules.base_scroll_speed = 0.0

	MetaProgress.save_path = TEST_SAVE_PATH
	MetaProgress.reset_progress()
	_check(MetaProgress.ash == Rules.start_ash, "a new save starts with the starting ash")
	var gain := MetaProgress.record_run(3, 120.0)
	_check(gain == Rules.ash_for(3, 120.0), "a run gives ash by the formula")
	_check(MetaProgress.ash == Rules.start_ash + gain and MetaProgress.best_phase == 3, "ash and best phase are recorded")
	_check(MetaProgress.record_run(5, 300.0, false) == 0, "giving up gives no ash")
	_check(MetaProgress.best_phase == 5, "giving up still records the best phase")
	MetaProgress.reset_progress()
	MetaProgress.load_from_disk()
	_check(MetaProgress.ash == Rules.start_ash + gain and MetaProgress.best_phase == 5, "ash and best phase survive a reload")


func _start() -> Mining:
	_result = {}
	var mining: Mining = MINING.instantiate()
	add_child(mining)
	mining.set_process(false)
	mining.finished.connect(func(result: Dictionary) -> void: _result = result)
	return mining


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: " + message)
