class_name Title
extends Control
## PLAY でランを始め、PRAY でガチャへ、図鑑でカード図鑑へ行く。
## タイトルのロゴを続けて押すと、データ初期化の確認を出す。右上の「設定」で音量の小窓を開く（0073）。

signal play_pressed
signal pray_pressed
signal zukan_pressed

## この回数だけ続けて押すと確認を出す。警告は WARN_FROM 回目から。
const RESET_PRESSES := 5
const WARN_FROM := 3
## 押す間がこれよりあくと数え直す。
const RESET_GAP_MS := 1500
const PRESS_SCALE := Vector2(0.94, 0.94)

var _presses := 0
## 持っている灰（0071）。
var _ash := AshCount.new()
var _last_press_ms := 0
var tuning := TuningPanel.new()
var _band := TuningBand.new()
var settings := SettingsPanel.new()
@onready var _top: Control = $Top
@onready var _top_offsets := Vector2(_top.offset_top, _top.offset_bottom)
@onready var _settings_offsets := Vector2(%SettingsButton.offset_top, %SettingsButton.offset_bottom)


func _ready() -> void:
	# タイトルの曲（0079）。図鑑との行き来では途切れない。
	Audio.play_title_music()
	%Record.add_child(_ash.setup(MetaProgress.ash, true))
	%Record.move_child(_ash, 0)
	_show_record()
	# VBoxContainer は並べ直すときに子の scale を戻すので、枠の Control の中でボタンを凹ませる。
	%NameSlot.custom_minimum_size = %NameButton.get_combined_minimum_size()
	_trap_focus(%CancelButton, %ConfirmButton)
	%Panel.add_child(settings)
	settings.closed.connect(_close_settings)
	_link_buttons()
	_show_reset_body()
	add_child(_band)
	_band.toggled.connect(_on_band_toggled)
	add_child(tuning)
	tuning.closed.connect(_show_reset_body)
	%PlayButton.pressed.connect(_on_play)
	%PrayButton.pressed.connect(_on_pray)
	%ZukanButton.pressed.connect(_on_zukan)
	%SettingsButton.pressed.connect(_open_settings)
	%NameButton.pressed.connect(func() -> void: press_name(Time.get_ticks_msec(), Input.is_key_pressed(KEY_SHIFT)))
	%CancelButton.pressed.connect(_close_reset)
	%ConfirmButton.pressed.connect(_on_confirm_reset)
	%PlayButton.grab_focus()


func _process(_delta: float) -> void:
	if _presses > 0 and Time.get_ticks_msec() - _last_press_ms > RESET_GAP_MS:
		# 警告を出していたときだけ消す（「データを初期化しました。」は残す）。
		if _presses >= WARN_FROM:
			%WarningLabel.text = ""
		_presses = 0


func _unhandled_input(event: InputEvent) -> void:
	if %ResetDialog.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_reset()


## タイトルのロゴを押した。now_ms と shift はテストが渡す。押した回数を返す（確認を出したら 0）。
## Shift を押しながらなら数値設定を開き（0059）、初期化の回数には数えない（それまでの回数も変えない）。
func press_name(now_ms: int, shift := false) -> int:
	Audio.play(&"menu_select")
	var name_button: Button = %NameButton
	name_button.pivot_offset = name_button.size / 2.0
	name_button.scale = PRESS_SCALE
	name_button.create_tween().tween_property(name_button, "scale", Vector2.ONE, 0.12)
	if shift:
		tuning.open()
		return _presses
	if _presses > 0 and now_ms - _last_press_ms > RESET_GAP_MS:
		_presses = 0
	_presses += 1
	_last_press_ms = now_ms
	if _presses >= RESET_PRESSES:
		_presses = 0
		%WarningLabel.text = ""
		%ResetDialog.show()
		%CancelButton.grab_focus()
	elif _presses >= WARN_FROM:
		%WarningLabel.text = "あと%d回押すとデータ初期化の確認が出ます" % (RESET_PRESSES - _presses)
	return _presses


## 焚き火の左の PLAY と右の PRAY・図鑑の間を、キーボードで左右に移れるようにする（PRAY と図鑑は上下）。
## 右上の設定へは PRAY の上から行く。
func _link_buttons() -> void:
	var play: Button = %PlayButton
	var pray: Button = %PrayButton
	var zukan: Button = %ZukanButton
	var gear: Button = %SettingsButton
	pray.focus_neighbor_top = pray.get_path_to(gear)
	gear.focus_neighbor_bottom = gear.get_path_to(pray)
	gear.focus_neighbor_left = gear.get_path_to(play)
	play.focus_neighbor_right = play.get_path_to(pray)
	pray.focus_neighbor_left = pray.get_path_to(play)
	zukan.focus_neighbor_left = zukan.get_path_to(play)
	pray.focus_neighbor_bottom = pray.get_path_to(zukan)
	zukan.focus_neighbor_top = zukan.get_path_to(pray)


## 確認の小窓の2つのボタンの間だけで選択が動くようにする。
func _trap_focus(cancel: Button, confirm: Button) -> void:
	for button: Button in [cancel, confirm]:
		var other := confirm if button == cancel else cancel
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			button.set_focus_neighbor(side, button.get_path_to(button))
		button.set_focus_neighbor(SIDE_RIGHT if button == cancel else SIDE_LEFT, button.get_path_to(other))
		button.focus_next = button.get_path_to(other)
		button.focus_previous = button.get_path_to(other)


func _open_settings() -> void:
	Audio.play(&"menu_select")
	%SettingsDialog.show()
	settings.open()


func _close_settings() -> void:
	%SettingsDialog.hide()
	%SettingsButton.grab_focus()


func _close_reset() -> void:
	Audio.play(&"menu_select")
	%ResetDialog.hide()
	%PlayButton.grab_focus()


func _on_confirm_reset() -> void:
	MetaProgress.reset_progress()
	MetaProgress.save_to_disk()
	_close_reset()
	_show_record()
	%WarningLabel.text = "データを初期化しました。"
	# 数え直しで消えないように、押した回数は 0 のままにする。


## 数値設定の赤い帯が出ている間は、ロゴの上と設定のボタンを帯に隠されないように下げる（0059）。
func _on_band_toggled(shown: bool) -> void:
	var shift := TuningBand.HEIGHT if shown else 0.0
	_top.offset_top = _top_offsets.x + shift
	_top.offset_bottom = _top_offsets.y + shift
	%SettingsButton.offset_top = _settings_offsets.x + shift
	%SettingsButton.offset_bottom = _settings_offsets.y + shift


## 数値設定で新しいセーブの灰を直したときも合うように、閉じたら作り直す。
func _show_reset_body() -> void:
	%ResetBody.text = "所持カード、灰、最高フェーズをすべて消して、初期状態（灰%d）に戻します。\nこの操作は元に戻せません。" % Rules.start_ash


func _show_record() -> void:
	_ash.show_value(MetaProgress.ash)
	%BestLabel.text = "最高フェーズ %d" % MetaProgress.best_phase


func _on_play() -> void:
	Audio.play(&"menu_select")
	play_pressed.emit()


func _on_pray() -> void:
	Audio.play(&"menu_select")
	pray_pressed.emit()


func _on_zukan() -> void:
	Audio.play(&"menu_select")
	zukan_pressed.emit()
