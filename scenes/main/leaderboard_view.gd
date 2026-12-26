class_name LeaderboardView
extends VBoxContainer
## ゲームオーバーの画面に出すリーダーボード（#154）。上位 10 件の順位・名前・到達フェーズ・集めた温度・時間を表にする。タイムアタックは順位・名前・タイムを出す。
## 読めないときは表の代わりに「読み込めませんでした」と出し、ゲームは止めない。

## 読めて表にした。ゲームオーバーはこれで 10 位以内に入るかを見る。
signal loaded(rows: Array[Dictionary])

## false にすると通信しない（テストが画面を作るたびに通信しないため）。
static var fetch_enabled := true
## 登録した自分の行の色。焚き火の橙。
const MINE_COLOR := Color("ff9a3c")

const LOADING_TEXT := "読み込み中…"
const FAILED_TEXT := "読み込めませんでした"
const EMPTY_TEXT := "まだ記録がありません"
const HEADERS: Array[String] = ["", "名前", "フェーズ", "温度", "時間"]
const TIME_ATTACK_HEADERS: Array[String] = ["", "名前", "タイム"]
## 名前の列の幅。長い名前は切って「…」を付ける。
const NAME_WIDTH := 96.0

## この番号の記録の行を目立たせる（登録した自分の記録）。0 なら目立たせない。
var highlight_id := 0
## id がないタイムアタックの行は、登録した名前とタイムで見分ける。
var highlight_name := ""
var highlight_time_ms := 0
var mode := "endless"
var rows: Array[Dictionary] = []
var _http: HTTPRequest
var _status := Label.new()
var _table := GridContainer.new()
var _note := Label.new()


func _init() -> void:
	add_theme_constant_override("separation", 4)
	var title := Label.new()
	title.text = "ランキング"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	_status.theme_type_variation = &"Note"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_status)
	_table.columns = HEADERS.size()
	_table.add_theme_constant_override("h_separation", 10)
	_table.add_theme_constant_override("v_separation", 0)
	add_child(_table)
	_note.theme_type_variation = &"Note"
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.visible = false
	add_child(_note)


## サーバーから読み直す。読めたら show_runs、読めなければ show_message(FAILED_TEXT)。
func fetch() -> void:
	show_message(LOADING_TEXT)
	if not fetch_enabled:
		return
	if _http == null:
		_http = HTTPRequest.new()
		_http.timeout = Leaderboard.TIMEOUT
		_http.request_completed.connect(_on_completed)
		add_child(_http)
	_http.cancel_request()
	var where := Leaderboard.target(_page_host(), _page_path())
	# Web 版のほかは Origin が付かず、手元のサーバーに弾かれるので、localhost として名乗る。
	var headers := PackedStringArray() if OS.has_feature("web") else PackedStringArray(["Origin: http://localhost"])
	if _http.request(Leaderboard.board_url(where, mode), headers) != OK:
		show_message(FAILED_TEXT)


## 表の下の補足（登録できない理由など）。空なら消す。
func set_note(text: String) -> void:
	_note.text = text
	_note.visible = not text.is_empty()


func show_message(text: String) -> void:
	_status.text = text
	_status.visible = true
	_table.visible = false


## 行を表にする。空なら「まだ記録がありません」。
func show_runs(new_rows: Array[Dictionary]) -> void:
	rows = new_rows
	for child in _table.get_children():
		child.free()
	if rows.is_empty():
		show_message(EMPTY_TEXT)
		loaded.emit(rows)
		return
	var headers := TIME_ATTACK_HEADERS if mode == "time_attack" else HEADERS
	_table.columns = headers.size()
	for header in headers:
		var head := _cell(header, &"Note")
		_table.add_child(head)
	for row in rows:
		_table.add_child(_cell(str(row.rank), &"SmallNumber"))
		var name_cell := _cell(row.name, &"Small")
		name_cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		name_cell.custom_minimum_size.x = NAME_WIDTH
		name_cell.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_cell.clip_text = true
		_table.add_child(name_cell)
		if mode == "time_attack":
			_table.add_child(_cell(Rules.format_time_attack(row.time_ms), &"SmallNumber"))
		else:
			_table.add_child(_cell(str(row.phase), &"SmallNumber"))
			_table.add_child(_cell("%d℃" % row.temperature, &"SmallNumber"))
			_table.add_child(_cell(Leaderboard.format_time(row.seconds), &"SmallNumber"))
		var mine: bool = highlight_id != 0 and row.get("id", 0) == highlight_id
		if mode == "time_attack" and row.get("id", 0) == 0 and not highlight_name.is_empty():
			mine = row.name == highlight_name and row.time_ms == highlight_time_ms
		if mine:
			for cell in _table.get_children().slice(-headers.size()):
				(cell as Label).add_theme_color_override("font_color", MINE_COLOR)
	_status.visible = false
	_table.visible = true
	loaded.emit(rows)


## 表の文字は 12。数値は結果の表と同じ黄色の SmallNumber、名前は本文の色の Small、見出しは補足の Note（0072）。
func _cell(text: String, type: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = type
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return label


func _on_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		show_message(FAILED_TEXT)
		return
	var parsed: Variant = Leaderboard.parse_runs(body.get_string_from_utf8())
	if parsed == null:
		show_message(FAILED_TEXT)
		return
	show_runs(parsed)


static func _page_host() -> String:
	return str(JavaScriptBridge.eval("location.hostname", true)) if OS.has_feature("web") else ""


static func _page_path() -> String:
	return str(JavaScriptBridge.eval("location.pathname", true)) if OS.has_feature("web") else ""
