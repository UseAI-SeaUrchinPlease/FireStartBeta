class_name Title
extends Control
## PLAY でランを始め、図鑑でカード図鑑へ行く。最高フェーズを出す。
## タイトルのロゴを続けて押すと、データ初期化の確認を出す。右上の「設定」で音量の小窓を開く（0073）。
## 左上に、公開した版のコミットの短いハッシュを出す（0097）。

signal play_pressed
signal time_attack_pressed
signal zukan_pressed

## この回数だけ続けて押すと確認を出す。警告は WARN_FROM 回目から。
const RESET_PRESSES := 5
const WARN_FROM := 3
## 押す間がこれよりあくと数え直す。
const RESET_GAP_MS := 1500
const PRESS_SCALE := Vector2(0.94, 0.94)

var _presses := 0
var _last_press_ms := 0
var tuning := TuningPanel.new()
var _band := TuningBand.new()
var settings := SettingsPanel.new()
@onready var _top: Control = $Top
@onready var _top_offsets := Vector2(_top.offset_top, _top.offset_bottom)
@onready var _settings_offsets := Vector2(%SettingsButton.offset_top, %SettingsButton.offset_bottom)
@onready var _version_offsets := Vector2(%VersionLabel.offset_top, %VersionLabel.offset_bottom)


func _ready() -> void:
	# タイトルの曲（0079）。図鑑との行き来では途切れない。
	Audio.play_title_music()
	_show_record()
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	$HowTo.add_child(column)
	for line in ["ブロックにマウスを重ねて掘る　[WASD]・[↑←↓→]で移動　[Esc]で一時停止",
			"時間内に焚き火を目標温度まで上げよう。スクロールとブロックに挟まれたら終わり"]:
		var row := KeyChip._row(line)
		for child in row.get_children():
			if child is Label:
				child.theme_type_variation = &"Note"
				child.add_theme_color_override("font_color", $HowTo.get_theme_color("font_color"))
		column.add_child(row)
	# 公開のワークフローが書き出す前に書き込む（0097）。手元で動かしたときは空なので何も出ない。
	%VersionLabel.text = ProjectSettings.get_setting("application/config/version", "")
	# VBoxContainer は並べ直すときに子の scale を戻すので、枠の Control の中でボタンを凹ませる。
	%NameSlot.custom_minimum_size = %NameButton.get_combined_minimum_size()
	%Panel.add_child(settings)
	settings.closed.connect(_close_settings)
	add_child(_band)
	_band.toggled.connect(_on_band_toggled)
	add_child(tuning)
	%PlayButton.pressed.connect(_on_play)
	%TimeAttackButton.pressed.connect(time_attack_pressed.emit)
	%ZukanButton.pressed.connect(_on_zukan)
	%SettingsButton.pressed.connect(_open_settings)
	%NameButton.pressed.connect(func() -> void: press_name(Time.get_ticks_msec(), Input.is_key_pressed(KEY_SHIFT)))
	%CancelButton.pressed.connect(_close_reset)
	%ConfirmButton.pressed.connect(_on_confirm_reset)


func _process(_delta: float) -> void:
	# 小窓を開いている間は、鉱夫が壊す音を鳴らさない（0089）。
	%Scene.muted = %ResetDialog.visible or %SettingsDialog.visible or tuning.visible
	if _presses > 0 and Time.get_ticks_msec() - _last_press_ms > RESET_GAP_MS:
		# 警告を出していたときだけ消す（「データを初期化しました。」は残す）。
		if _presses >= WARN_FROM:
			%WarningLabel.text = ""
		_presses = 0


func _unhandled_input(event: InputEvent) -> void:
	if %ResetDialog.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		# ボタンの音は Audio が鳴らす（0099）。キーで閉じたときはここで鳴らす。
		Audio.play(&"menu_select")
		_close_reset()


## タイトルのロゴを押した。now_ms と shift はテストが渡す。押した回数を返す（確認を出したら 0）。
## Shift を押しながらなら数値設定を開き（0059）、初期化の回数には数えない（それまでの回数も変えない）。
func press_name(now_ms: int, shift := false) -> int:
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
	elif _presses >= WARN_FROM:
		%WarningLabel.text = "あと%d回押すとデータ初期化の確認が出ます" % (RESET_PRESSES - _presses)
	return _presses


func _open_settings() -> void:
	%SettingsDialog.show()
	settings.open()


func _close_settings() -> void:
	%SettingsDialog.hide()


func _close_reset() -> void:
	%ResetDialog.hide()


func _on_confirm_reset() -> void:
	MetaProgress.reset_progress()
	MetaProgress.save_to_disk()
	_close_reset()
	_show_record()
	%WarningLabel.text = "データを初期化しました。"
	# 数え直しで消えないように、押した回数は 0 のままにする。


## 数値設定の赤い帯が出ている間は、ロゴの上と設定のボタンと版を帯に隠されないように下げる（0059）。
func _on_band_toggled(shown: bool) -> void:
	var shift := TuningBand.HEIGHT if shown else 0.0
	_top.offset_top = _top_offsets.x + shift
	_top.offset_bottom = _top_offsets.y + shift
	%SettingsButton.offset_top = _settings_offsets.x + shift
	%SettingsButton.offset_bottom = _settings_offsets.y + shift
	%VersionLabel.offset_top = _version_offsets.x + shift
	%VersionLabel.offset_bottom = _version_offsets.y + shift


func _show_record() -> void:
	%BestLabel.text = "最高フェーズ %d" % MetaProgress.best_phase
	%BestTimeLabel.text = "自己ベスト %s" % Rules.format_time_attack(MetaProgress.best_time_attack_ms)
	%TimeAttackButton.text = "タイムアタック\nPHASE %d 到達" % Rules.TIME_ATTACK_GOAL


func _on_play() -> void:
	play_pressed.emit()


func _on_zukan() -> void:
	zukan_pressed.emit()
