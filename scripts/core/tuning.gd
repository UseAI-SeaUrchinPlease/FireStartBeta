class_name Tuning
extends RefCounted
## 数値設定（0059）: Rules の仮決めの数値を遊びながら直し、初期値と違う値だけを user:// に残す。ノード非依存。
## 初期値は起動時（Main）に控えたコードの値。テストは控え直して、テストの固定値を初期値として扱う。

const DEFAULT_PATH := "user://tuning.json"
## 画面に並べる行。key は Rules の static var の名前（素材ごとの値は「名前.素材」）。
## step と min は SpinBox の刻みと下限（0 で割り算が壊れる値は 0 より大きく）。max がなければ上限なし。note は画面の添え書き。
const ROWS: Array[Dictionary] = [
	{"key": "phase_seconds", "label": "フェーズの長さ（秒）", "step": 1.0, "min": 1.0, "note": "次のフェーズから効く"},
	{"key": "base_scroll_speed", "label": "スクロールの速さ（px/秒）", "step": 1.0, "min": 1.0},
	{"key": "early_heat_relief", "label": "序盤の目標温度の緩和（℃）", "step": 1.0, "min": 0.0, "max": 20.0, "note": "フェーズ1は4倍、5で0になる"},
	{"key": "early_scroll_relief", "label": "序盤のスクロール倍率の緩和", "step": 0.005, "min": 0.0, "max": 0.2, "note": "フェーズ1は4倍、5で0になる"},
	{"key": "player_speed", "label": "移動速度（px/秒）", "step": 5.0, "min": 5.0, "note": "ラン中は閉じたときに効く"},
	{"key": "run_start_ash", "label": "ランの始めの灰", "step": 1.0, "min": 0.0, "note": "次のランから効く"},
	{"key": "clear_ash_base", "label": "クリアの灰・基本", "step": 0.5, "min": 0.0},
	{"key": "clear_ash_per_second", "label": "クリアの灰・残り1秒ごと", "step": 0.1, "min": 0.0},
	{"key": "clear_ash_per_phase", "label": "クリアの灰・フェーズごと", "step": 0.1, "min": 0.0},
	{"key": "pray_cost", "label": "PRAY 1回の灰", "step": 1.0, "min": 1.0, "note": "ラン中は閉じたときに HUD の値段も変わる"},
	{"key": "pray_plus_cost", "label": "PRAY+ の値段", "step": 5.0, "min": 5.0, "note": "ラン中は閉じたときに HUD の値段も変わる"},
	{"key": "deck_slots", "label": "デッキの最初の枠", "step": 1.0, "min": 1.0, "note": "次のランから効く"},
	{"key": "deck_slot_every", "label": "デッキの枠を増やす間（フェーズ）", "step": 1.0, "min": 1.0, "note": "次にフェーズが進んだときから効く"},
	{"key": "deck_slot_cap", "label": "デッキの枠の上限", "step": 1.0, "min": 1.0, "note": "次にフェーズが進んだときから効く"},
	{"key": "hold_swaps", "label": "ホールドとデッキの入れ替え（1フェーズの回数）", "step": 1.0, "min": 0.0, "note": "次のフェーズから効く"},
	{"key": "rush_rate", "label": "急スクロールの倍率", "step": 0.5, "min": 1.0},
	{"key": "rush_ramp_seconds", "label": "急スクロールの上げ下げ（秒）", "step": 0.1, "min": 0.0},
	{"key": "freeze_start_ratio", "label": "氷結が止める割合", "step": 0.05, "min": 0.0, "max": 1.0},
	{"key": "freeze_thaw_ratio", "label": "氷結を解く割合", "step": 0.05, "min": 0.0, "max": 1.0},
	{"key": "warning_seconds", "label": "時間切れの警告（残り秒）", "step": 0.5, "min": 0.0},
	{"key": "warning_edge_seconds", "label": "警告の画面の縁（残り秒）", "step": 0.5, "min": 0.0},
	{"key": "warning_tick_slow", "label": "カチカチの間隔・始め（秒）", "step": 0.05, "min": 0.05},
	{"key": "warning_tick_fast", "label": "カチカチの間隔・終わり（秒）", "step": 0.05, "min": 0.05},
	{"key": "max_frame_seconds", "label": "1フレームの時間の上限（秒）", "step": 0.05, "min": 0.05, "note": "これより長いフレームは上限の時間で進める"},
	{"key": "music_lufs", "label": "BGM の大きさ（LUFS）", "step": 1.0, "min": -60.0, "note": "曲ごとの差はそろえたまま全体を上げ下げする"},
	{"key": "pray_open_seconds", "label": "PRAY の窓が開く（秒）", "step": 0.05, "min": 0.0},
	{"key": "pray_music_fade_in_seconds", "label": "ガチャの曲のフェードイン（秒）", "step": 0.05, "min": 0.0},
	{"key": "pray_close_seconds", "label": "PRAY の窓が閉じる（秒）", "step": 0.05, "min": 0.0},
	{"key": "pray_again_seconds", "label": "PRAY の「もう一度」を Space で受けるまで（秒）", "step": 0.05, "min": 0.0, "note": "押しっぱなしは秒数にかかわらず受けない"},
	{"key": "music_fade_seconds", "label": "BGM の入れ替え（秒）", "step": 0.1, "min": 0.1},
	{"key": "rainbow_music_hold_seconds", "label": "虹のあと盛り上がる曲を続ける（秒）", "step": 0.5, "min": 0.0},
	{"key": "music_pause_db", "label": "一時停止で BGM を絞る（dB）", "step": 1.0, "min": -60.0, "max": 0.0},
	{"key": "restore_delay", "label": "掘るのをやめたマスが戻り始める（秒）", "step": 0.1, "min": 0.0},
	{"key": "dig_seconds.WOOD", "label": "掘る時間・木（秒）", "step": 0.05, "min": 0.05},
	{"key": "dig_seconds.STONE", "label": "掘る時間・石（秒）", "step": 0.05, "min": 0.05},
	{"key": "dig_seconds.COPPER", "label": "掘る時間・銅（秒）", "step": 0.05, "min": 0.05},
	{"key": "dig_seconds.GOLD", "label": "掘る時間・金（秒）", "step": 0.05, "min": 0.05},
	{"key": "dig_seconds.DIAMOND", "label": "掘る時間・ダイヤ（秒）", "step": 0.05, "min": 0.05},
	{"key": "heat.WOOD", "label": "温度・木（℃）", "step": 0.5, "min": 0.0},
	{"key": "heat.STONE", "label": "温度・石（℃）", "step": 0.5, "min": 0.0},
	{"key": "heat.COPPER", "label": "温度・銅（℃）", "step": 0.5, "min": 0.0},
	{"key": "heat.GOLD", "label": "温度・金（℃）", "step": 0.5, "min": 0.0},
	{"key": "heat.DIAMOND", "label": "温度・ダイヤ（℃）", "step": 0.5, "min": 0.0},
]
## 値どうしの決まり。守らせず、破っている行に注意を出す（0059）。
const CHECKS: Array[Dictionary] = [
	{"high": "pray_plus_cost", "low": "pray_cost", "strict": true, "text": "PRAY+ は PRAY より高くする"},
	{"high": "freeze_start_ratio", "low": "freeze_thaw_ratio", "text": "止める割合 ≥ 解く割合 にしないと、止める・解くが毎フレーム入れ替わる"},
	{"high": "warning_seconds", "low": "warning_edge_seconds", "text": "画面の縁は文字より後（残り秒が小さい）にする"},
	{"high": "warning_tick_slow", "low": "warning_tick_fast", "text": "終わりの間隔は始め以下にする"},
	{"high": "deck_slot_cap", "low": "deck_slots", "text": "最初の枠は上限以下にする"},
]

## Rules の static var を名前で読み書きするため、クラスではなくスクリプトとして持つ。
const RULES_SCRIPT: Script = preload("res://scripts/core/rules.gd")

static var save_path := DEFAULT_PATH
## 初期値 {key: 値}。
static var defaults: Dictionary = {}


## 今の Rules の値を初期値として控える。
static func capture_defaults() -> void:
	defaults.clear()
	for row in ROWS:
		defaults[row.key] = get_value(row.key)


static func get_value(key: String) -> float:
	var parts := key.split(".")
	var value: Variant = RULES_SCRIPT.get(parts[0])
	if parts.size() > 1:
		value = value[Rules.Block[parts[1]]]
	return float(value)


static func set_value(key: String, value: float) -> void:
	var parts := key.split(".")
	if parts.size() > 1:
		RULES_SCRIPT.get(parts[0])[Rules.Block[parts[1]]] = value
	elif typeof(RULES_SCRIPT.get(key)) == TYPE_INT:
		RULES_SCRIPT.set(key, roundi(value))
	else:
		RULES_SCRIPT.set(key, value)


static func is_changed(key: String) -> bool:
	return not is_equal_approx(get_value(key), defaults[key])


static func changed_keys() -> Array[String]:
	var keys: Array[String] = []
	for row in ROWS:
		if is_changed(row.key):
			keys.append(row.key)
	return keys


static func reset(key: String) -> void:
	set_value(key, defaults[key])


static func reset_all() -> void:
	for row in ROWS:
		reset(row.key)


## 破っている決まりの注意（なければ空）。
static func check_note(key: String) -> String:
	for check in CHECKS:
		if key != check.high and key != check.low:
			continue
		var difference := get_value(check.high) - get_value(check.low)
		if difference < -0.0001 or (check.get("strict", false) and difference <= 0.0):
			return check.text
	return ""


## 初期値と違う値だけを、そのときの初期値と一緒に書く。書けなかったら false。
static func save() -> bool:
	var data := {}
	for key in changed_keys():
		data[key] = {"value": get_value(key), "default": defaults[key]}
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	return true


## 残した値を Rules に入れる。初期値が今のコードと違う行（あとで初期値を変えた）、知らない名前、下限・上限の外の値は捨てる。
static func load_saved() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not data is Dictionary:
		return
	for row in ROWS:
		var entry: Variant = data.get(row.key)
		if not entry is Dictionary or not entry.get("value") is float or not entry.get("default") is float:
			continue
		var value: float = entry.value
		if not is_equal_approx(entry.default, defaults[row.key]) or value < row.min or (row.has("max") and value > row.max):
			continue
		set_value(row.key, value)


## 初期値と違う値を、issue や todo.md に貼れる行にする。なければ空。
static func export_text() -> String:
	var lines: PackedStringArray = []
	for row in ROWS:
		if is_changed(row.key):
			lines.append("%s（%s）: %s（初期値 %s）" % [row.label, row.key, format(get_value(row.key)), format(defaults[row.key])])
	return "\n".join(lines)


static func format(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else String.num(value, 4)
