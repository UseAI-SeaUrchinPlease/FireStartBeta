extends Node
## キーボードで選んでいるボタンの白い枠（テーマの focus）を点滅させる（0058）。
## 共有のテーマは書き換えず、選んでいるボタンにだけ「枠なし」の上書きを付け外しする（テーマを書き換えると全部の画面部品が組み直される）。
## 一時停止の間も回す。選択が移ったら白から始め直す。

## 白と、枠を消す（下のふだんの枠が見える）を切り替える間隔（秒）。
const INTERVAL := 0.5

## 今の点滅の相手。
var target: Control
var _wait := INTERVAL
var _shown := true
var _hidden := StyleBoxEmpty.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


func _process(delta: float) -> void:
	step(delta)


## 時間を進める。テストは _process を止めてこれを直接呼ぶ。
func step(delta: float) -> void:
	if not is_instance_valid(target):
		return
	_wait -= delta
	while _wait <= 0.0:
		_wait += INTERVAL
		_show(not _shown)


func _on_focus_changed(control: Control) -> void:
	if is_instance_valid(target):
		target.remove_theme_stylebox_override("focus")
	target = control if control is Button else null
	_wait = INTERVAL
	_show(true)


func _show(shown: bool) -> void:
	_shown = shown
	if not is_instance_valid(target):
		return
	if shown:
		target.remove_theme_stylebox_override("focus")
	else:
		target.add_theme_stylebox_override("focus", _hidden)
