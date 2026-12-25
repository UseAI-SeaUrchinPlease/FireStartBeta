class_name LeaderboardEntry
extends Control
## ゲームオーバーで 10 位以内に入ったときに出す、名前を入れて登録する窓（#154）。
## タイトルの初期化の確認と同じく、暗幕の上に Dialog の枠を出す。登録できたら registered を出して閉じる。

## 登録できた。id はサーバーが付けた記録の番号（リーダーボードで自分の行を目立たせる）。
signal registered(id: int, rank: int)
## 「登録しない」で閉じた。
signal skipped

## false にすると通信しない（テスト用）。送るはずだった中身は last_payload に残る。
static var send_enabled := true

var payload: Dictionary = {}
var last_payload: Dictionary = {}
var _where: Dictionary = {}
var _http: HTTPRequest
var _heading := Label.new()
var _body := Label.new()
var name_edit := LineEdit.new()
var status := Label.new()
var submit_button := Button.new()
var skip_button := Button.new()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"Dialog"
	panel.custom_minimum_size = Vector2(360, 0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	_heading.theme_type_variation = &"Heading"
	_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_heading)
	_body.theme_type_variation = &"Note"
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.text = "名前を入れて、ランキングに登録しよう（%d 文字まで）" % Leaderboard.NAME_MAX
	column.add_child(_body)
	name_edit.max_length = Leaderboard.NAME_MAX
	name_edit.placeholder_text = "名前"
	name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_edit.text_submitted.connect(func(_text: String) -> void: submit())
	column.add_child(name_edit)
	status.theme_type_variation = &"Note"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(320, 0)
	status.visible = false
	column.add_child(status)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	column.add_child(buttons)
	skip_button.text = "登録しない"
	skip_button.custom_minimum_size = Vector2(120, 0)
	skip_button.pressed.connect(_on_skip)
	buttons.add_child(skip_button)
	submit_button.text = "登録する"
	submit_button.custom_minimum_size = Vector2(120, 0)
	submit_button.pressed.connect(submit)
	buttons.add_child(submit_button)


## rank は見込みの順位。payload は Leaderboard.run_payload の中身から name を除いたもの。
func setup(where: Dictionary, rank: int, run: Dictionary) -> void:
	_where = where
	payload = run
	_heading.text = "%d 位に入りました！" % rank


func _ready() -> void:
	name_edit.grab_focus()


func submit() -> void:
	if submit_button.disabled:
		return
	var problem := Leaderboard.name_problem(name_edit.text)
	if not problem.is_empty():
		_show_status(problem)
		return
	last_payload = payload.duplicate()
	last_payload.name = name_edit.text.strip_edges()
	_set_busy(true)
	_show_status("送信中…")
	if not send_enabled:
		return
	if _http == null:
		_http = HTTPRequest.new()
		_http.timeout = Leaderboard.TIMEOUT
		_http.request_completed.connect(on_completed)
		add_child(_http)
	var headers := PackedStringArray(["Content-Type: application/json"])
	if not OS.has_feature("web"):
		headers.append("Origin: http://localhost")
	if _http.request(Leaderboard.register_url(_where), headers, HTTPClient.METHOD_POST, JSON.stringify(last_payload)) != OK:
		on_completed(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())


func on_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_set_busy(false)
	var text := body.get_string_from_utf8()
	if result == HTTPRequest.RESULT_SUCCESS and code == 201:
		var data: Variant = JSON.parse_string(text)
		var reply: Dictionary = data if data is Dictionary else {}
		registered.emit(int(reply.get("id", 0)), int(reply.get("rank", 0)))
		queue_free()
		return
	_show_status(Leaderboard.register_error_text(result, code, text))
	# 先を越されたら、もう登録できないので「閉じる」だけにする。
	if code == 409 and not text.contains("not_personal_best"):
		submit_button.visible = false
		name_edit.editable = false
		skip_button.text = "閉じる"
	else:
		name_edit.grab_focus()


func _on_skip() -> void:
	if _http:
		_http.cancel_request()
	skipped.emit()
	queue_free()


func _show_status(text: String) -> void:
	status.text = text
	status.visible = true


func _set_busy(busy: bool) -> void:
	submit_button.disabled = busy
	name_edit.editable = not busy
