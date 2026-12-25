extends Node2D
## 100% 以外のときだけ、ランの中で相対移動を積み上げる（0183）。窓を開くと OS のカーソルに戻す。

var locked := false
var _requested := false
var _forwarding := false
var _hint := Label.new()


func _ready() -> void:
	z_index = 100
	_hint.text = "クリックでマウス感度を有効にする（Esc で一時停止）"
	_hint.add_theme_constant_override("outline_size", 6)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	hide()


## ロックを待っている間はランを進めない。ブラウザが Esc で解除したときは一時停止へ戻す。
func ready_to_move() -> bool:
	if Audio.sensitivity == Audio.DEFAULT_SENSITIVITY:
		return true
	if locked and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return false
	if _requested and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if not locked:
			locked = true
			_hint.hide()
			queue_redraw()
		position = position.clamp(Vector2.ZERO, get_viewport_rect().size - Vector2.ONE)
	else:
		_hint.position = (get_viewport_rect().size - _hint.get_minimum_size()) / 2.0 - position
		_hint.show()
	show()
	return locked


func release() -> void:
	if _requested or locked:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_requested = false
	locked = false
	queue_redraw()
	hide()


func _exit_tree() -> void:
	release()


## 押して離したときにロックを求める。Web ではクリックが要るので、ランの再開時にもこの操作を待つ。
func handle_mouse(event: InputEventMouse) -> void:
	if _forwarding or Audio.sensitivity == Audio.DEFAULT_SENSITIVITY:
		return
	if not locked:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			position = event.position.clamp(Vector2.ZERO, get_viewport_rect().size - Vector2.ONE)
			_requested = true
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		get_viewport().set_input_as_handled()
		return
	# HUD のボタンやカードにも描いたカーソルの位置を渡す。採掘は同じ position を読む。
	forward_mouse(event)


func forward_mouse(event: InputEventMouse) -> void:
	var moved := remap_mouse(event)
	_forwarding = true
	get_viewport().push_input(moved, true)
	_forwarding = false
	get_viewport().set_input_as_handled()


func remap_mouse(event: InputEventMouse) -> InputEventMouse:
	var moved := event.duplicate() as InputEventMouse
	var before := position
	var limit := get_viewport_rect().size - Vector2.ONE
	if moved is InputEventMouseMotion:
		position += moved.relative * Audio.sensitivity / 100.0
	position = position.clamp(Vector2.ZERO, limit)
	if moved is InputEventMouseMotion:
		moved.relative = position - before
	moved.position = position
	moved.global_position = position
	queue_redraw()
	return moved


func _draw() -> void:
	if locked:
		var arrow := PackedVector2Array([Vector2(0, 0), Vector2(0, 12), Vector2(3, 9),
			Vector2(6, 14), Vector2(9, 12), Vector2(6, 7), Vector2(11, 7)])
		draw_colored_polygon(arrow, Color.WHITE)
		arrow.append(arrow[0])
		draw_polyline(arrow, Color.BLACK, 1.0)
