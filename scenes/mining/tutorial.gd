class_name Tutorial
extends Control
## 毎回のランで操作する場所を照らす（0230）。PRAY の間も窓より先に入力を受ける。

signal finished

const TIME_ATTACK_GOAL_TEXT := "目標温度までメーターを満たすと次のフェーズへ"
const TEXT := [
	"",
	"カーソルを重ねてブロックを掘ろう",
	"掘った素材が焚き火に飛んで、温度が上がる",
	"残り時間内に目標温度までメーターを満たすと次のフェーズへ",
	"WASDで動こう",
	"右のブロックほど硬く、温度が上がりやすい\n黒い岩盤は硬く温度も上がりづらい",
	"灰を使って PRAY（Space）でカードを引こう",
	"デッキに入っているカードの効果がプレイに影響する\nデッキからあふれたカードは捨てられる",
	"さあ、掘り進めよう！",
]
const READ := [2, 3, 5, 7, 8]
const BLOCKS := [Rules.Block.WOOD, Rules.Block.STONE, Rules.Block.COPPER, Rules.Block.GOLD, Rules.Block.DIAMOND, Rules.Block.HARD]
var stage := 1
var _held_moves: Array[StringName] = []
var _free_move_left := 0.0
var _row_start := Vector2i.ZERO
## ⑤で並べる前の6マス。終わったら戻す。
var _row_before: Array[Rules.Block] = []
var skip := Button.new()
var _run: Mining
var _note := Label.new()


func _init(run: Mining) -> void:
	_run = run
	process_mode = PROCESS_MODE_ALWAYS
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 10
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_note.mouse_filter = MOUSE_FILTER_IGNORE
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.add_theme_font_size_override("font_size", 14)
	add_child(_note)
	skip.text = "スキップ"
	skip.focus_mode = FOCUS_NONE
	skip.pressed.connect(finished.emit)
	add_child(skip)
	skip.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT)
	skip.position = Vector2(8, size.y - skip.size.y - 8)


func advance() -> void:
	if stage == 8:
		finished.emit()
		return
	if stage in READ or stage + 1 in READ:
		for action in [&"move_left", &"move_right", &"move_up", &"move_down"]:
			if Input.is_action_pressed(action) and action not in _held_moves:
				_held_moves.append(action)
	stage += 1
	if stage == 5:
		var player := _run._board.cell_of(_run._player.position)
		var left := ceili(-_run._board.position.x / Board.CELL)
		var right := floori((size.x - _run._board.position.x) / Board.CELL)
		var rows := mini(ColumnGenerator.ROWS, floori((size.y - _run._board.position.y) / Board.CELL))
		_row_start.x = clampi(player.x + 2, left, right - BLOCKS.size())
		_row_start.y = clampi(player.y, 0, rows - 1)
		if _row_start.x <= player.x:
			_row_start.x = maxi(left, player.x - BLOCKS.size() - 1)
		for i in BLOCKS.size():
			var cell := _row_start + Vector2i(i, 0)
			_row_before.append(_run._board.block_at(cell))
			# set_block は空きマスを飛ばすので、空きなら先に火種で埋める。
			if _run._board.block_at(cell) == Rules.Block.EMPTY:
				_run._board.place_ember(cell)
			_run._board.set_block(cell, BLOCKS[i])
	if stage == 6 and _run.ash < Gacha.cost(1):
		_run.ash = Gacha.cost(1)
		_run._show_ash()


## ⑤の見本を元のブロックに戻す。見本を掘れるかどうかで、飛ばしたランと差がつかないようにする。
func restore_row() -> void:
	for i in _row_before.size():
		var cell := _row_start + Vector2i(i, 0)
		if _row_before[i] == Rules.Block.EMPTY:
			_run._board.clear_block(cell)
		else:
			_run._board.set_block(cell, _row_before[i])
	_row_before.clear()


func _show_hint() -> bool:
	if _free_move_left > 0.0:
		return false
	var window := _run.pray_window
	if window:
		return stage in [7, 8] and not window.is_presenting() and not window.closeup and window._destination < 0 and not window._closing
	return not get_tree().paused


func _input(event: InputEvent) -> void:
	if is_queued_for_deletion() or (get_tree().paused and not _run.pray_window):
		return
	if event is InputEventKey and not event.pressed:
		for action in _held_moves.duplicate():
			if event.is_action_released(action):
				_held_moves.erase(action)
	var window := _run.pray_window
	if window and (window.closeup or window.is_presenting()) and event.is_action_pressed("ui_accept"):
		return
	var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	# 移動と採掘は Mining.step が毎フレーム読む。下の UI には入力を渡さない。
	get_viewport().set_input_as_handled()
	if click and skip.get_global_rect().has_point(event.position):
		skip.pressed.emit()
	elif stage == 6:
		if event.is_action_pressed("pray"):
			_run.pray()
		elif click and _run._hud.pray_button.get_global_rect().has_point(event.position):
			_run.pray(true)
	elif stage in READ and _show_hint():
		if event is InputEventKey and event.pressed and not event.echo:
			advance()
		elif event is InputEventMouseButton and event.pressed:
			advance()
	elif click and stage in READ and _run.pray_window:
		if _run.pray_window.closeup:
			_run.pray_window.closeup.press()
		elif _run.pray_window.is_presenting():
			_run.pray_window.skip_presentation()


func _process(_delta: float) -> void:
	visible = not get_tree().paused or _run.pray_window != null
	# 結果の窓では、左下の帯の案内に重ならないようホールドの板の中へ上げる。
	skip.position = Vector2(16 if _run.pray_window else 8, size.y - skip.size.y - (66 if _run.pray_window else 8))
	_note.visible = visible and _show_hint()
	queue_redraw()


func _cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(_run._board.position + Vector2(cell) * Board.CELL, Vector2.ONE * Board.CELL)


func _targets() -> Array[Rect2]:
	var hud := _run._hud
	var window := _run.pray_window
	match stage:
		1: return [Rect2(_run._ember.position, Vector2.ONE * Board.CELL)]
		2: return [Rect2(size.x / 2 - 80, 0, 160, 128).merge(hud._heat_label.get_global_rect())]
		3:
			var targets: Array[Rect2] = [hud._heat_label.get_global_rect().merge(hud._goal_label.get_global_rect()), hud._heat_fx.bar_rect]
			if not _run.time_attack:
				targets.append(hud._time_label.get_global_rect().merge(hud._time_gauge.get_global_rect()))
			return targets
		4: return [Rect2(_run._player.global_position - Player.SIZE / 2, Player.SIZE).grow(6)]
		5: return [_cell_rect(_row_start).merge(_cell_rect(_row_start + Vector2i(BLOCKS.size() - 1, 0)))]
		6: return [hud.pray_button.get_global_rect().merge(hud.pray_ash.get_global_rect())]
		7: return [window.deck_view.get_global_rect()]
	return []


## 穴と重なる幕を上下左右に切り分け、重なる穴も一度だけ抜く。
func _cut(pieces: Array[Rect2], hole: Rect2) -> Array[Rect2]:
	var result: Array[Rect2] = []
	for piece in pieces:
		var cut := piece.intersection(hole)
		if not cut.has_area():
			result.append(piece)
			continue
		result.append(Rect2(piece.position, Vector2(piece.size.x, cut.position.y - piece.position.y)))
		result.append(Rect2(piece.position.x, cut.end.y, piece.size.x, piece.end.y - cut.end.y))
		result.append(Rect2(piece.position.x, cut.position.y, cut.position.x - piece.position.x, cut.size.y))
		result.append(Rect2(cut.end.x, cut.position.y, piece.end.x - cut.end.x, cut.size.y))
	return result


func _note_text() -> String:
	var message: String = TIME_ATTACK_GOAL_TEXT if stage == 3 and _run.time_attack else TEXT[stage]
	return message + ("\nクリックまたはキーで次へ" if stage in READ else "")


func _draw() -> void:
	if not _show_hint():
		return
	if stage == 8:
		_note.text = TEXT[stage]
		_note.reset_size()
		_note.position = (size - _note.size) / 2
		return
	var holes := _targets()
	var pieces: Array[Rect2] = [Rect2(Vector2.ZERO, size)]
	for hole in holes:
		pieces = _cut(pieces, hole.grow(2))
	for piece in pieces:
		draw_rect(piece, Color(0, 0, 0, 0.68))
	_note.text = _note_text()
	_note.reset_size()
	var focus := holes[0]
	if stage == 3:
		focus = focus.merge(holes[1])
	var x := focus.get_center().x
	var below := focus.end.y + _note.size.y + 28 < size.y - 40 and stage != 1
	var edge := focus.end.y if below else focus.position.y
	var sign_y := 1 if below else -1
	var tip := Vector2(x, edge + sign_y * 4)
	_note.position.x = clampf(x - _note.size.x / 2, 10, size.x - _note.size.x - 10)
	_note.position.y = edge + 22 if below else edge - 22 - _note.size.y
	if stage == 7:
		_note.position = Vector2((size.x - _note.size.x) / 2, size.y - _note.size.y - 64)
		tip = Vector2(x, minf(focus.end.y + 4, _note.position.y - 18))
		sign_y = 1
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-6, sign_y * 8), tip + Vector2(6, sign_y * 8)]), Color.WHITE)
	draw_rect(_note.get_rect().grow(6), Color("19141afa"))
