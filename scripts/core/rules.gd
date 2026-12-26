class_name Rules
extends RefCounted
## 仮決めの数値と式（docs/todo.md）。テストは static var を差し替えて、数値を直しても壊れないようにする。

## GOLD は奥へ行くほど石の分から出る。カード「黄金の木」でも木から変わる。値は 石＜銅＜金＜ダイヤ の順（0043）。
## HARD は手で掘ると10秒かかる硬いブロック（0138）。
enum Block { EMPTY, WOOD, STONE, DIAMOND, GOLD, COPPER, EMBER, HARD }

const GOLD_RATE_STEP := 0.001
const GOLD_RATE_START := 20
const GOLD_RATE_CAP := 0.08

const EMBER_OFFSET := Vector2i(3, 0)
const EMBER_DIG_SECONDS := 2.0
const EMBER_HEAT := 10.0

## タイムアタックの到達目標（#252）。
const TIME_ATTACK_GOAL := 10

static var phase_seconds := 45.0
static var base_scroll_speed := 24.0
## 序盤の緩和（#185）。フェーズ5で元の式に戻る。
static var early_heat_relief := 10.0
static var early_scroll_relief := 0.075
static var player_speed := 100.0
## ランの灰（#149）: 始めの量、フェーズクリアでもらう量の式の係数、PRAY 1回の値段。
static var run_start_ash := 10
static var clear_ash_base := 2.0
static var clear_ash_per_second := 0.5
static var clear_ash_per_phase := 0.5
static var pray_cost := 5
static var pray_plus_cost := 100
## ランの始めのデッキの枠の数（#150）。deck_slot_every フェーズ進むごとに1つ増え、deck_slot_cap で止まる（#152）。
static var deck_slots := 5
static var deck_slot_every := 10
static var deck_slot_cap := 10
## 1フェーズにホールドとデッキを入れ替えられる回数（#195）。フェーズの始め（ランの始めを含む）に戻る。
static var hold_swaps := 1
## 画面に全部見えている列にブロックがない間、スクロールに掛ける倍率と、×1 とのあいだを上げ下げする秒数（急スクロール、0051）。
static var rush_rate := 6.0
static var rush_ramp_seconds := 0.3
## カード「氷結」は、画面のブロックの割合がこれ以上のときだけ止め（保留していたら超えた時点で止める）、
## 止まっている間にこれより下がったらすぐ解く（0052）。起動 ≥ 解く にしておく。
static var freeze_start_ratio := 0.5
static var freeze_thaw_ratio := 0.2
## 時間切れの警告（0053）: 残りがこの秒数以下で文字と音、warning_edge_seconds 以下で画面の縁も出す。
## カチカチの間隔は warning_seconds で slow、0秒で fast まで詰める。
static var warning_seconds := 10.0
static var warning_edge_seconds := 5.0
static var warning_tick_slow := 1.0
static var warning_tick_fast := 0.25
## 掘るのをやめたマスが戻り始めるまでの秒数（0082）。戻る速さは1秒で掘る1秒分。
static var restore_delay := 0.5
## 1フレームで進めるゲームの時間の上限（秒、0057）。重くて長いフレームはこの秒数として進める。
static var max_frame_seconds := 0.1
## BGM（0060）: 曲ごとの大きさをこの LUFS にそろえる。入れ替えと止める秒数、虹が消えてから dopa を続ける秒数、一時停止で絞る量（dB）。
static var music_lufs := -28.0
static var pray_open_seconds := 0.3
static var pray_music_fade_in_seconds := 1.0
static var pray_close_seconds := 0.2
## PRAY の結果の窓で、出し終えてから Space の「もう一度」を受けるまでの秒数（連打で灰を使い切らないように。0112、0147）。
## 押しっぱなし（キーの繰り返し）は、秒数にかかわらず受けない。
static var pray_again_seconds := 0.1
static var music_fade_seconds := 0.5
static var rainbow_music_hold_seconds := 2.0
static var music_pause_db := -10.0
static var dig_seconds: Dictionary[Block, float] = {
	Block.WOOD: 0.3,
	Block.STONE: 0.6,
	Block.COPPER: 0.8,
	Block.GOLD: 1.0,
	Block.DIAMOND: 1.2,
	Block.HARD: 10.0,
}
static var heat: Dictionary[Block, float] = {
	Block.WOOD: 1.0,
	Block.STONE: 5.0,
	Block.COPPER: 7.0,
	Block.GOLD: 8.0,
	Block.DIAMOND: 10.0,
	Block.HARD: 10.0,
}


## そのフェーズのデッキの枠の数。フェーズ 11・21… に入るたびに1つ増える（every 10 のとき）。
## first はランの始めの枠の数（ラン中に数値設定で deck_slots を変えても、次のランから効くように Mining が控えた値。#175）。
static func deck_slots_at(phase: int, first: int) -> int:
	return mini(deck_slot_cap, first + (phase - 1) / deck_slot_every)


static func target_heat(phase: int) -> float:
	var n := phase - 1
	return 100.0 + 25.0 * n + n * (n - 1) - early_heat_relief * maxi(5 - phase, 0)


## 石の分から出る金の率（0140）。黄金の木の効果は別に判定する。
static func gold_rate(d: int, step := GOLD_RATE_STEP) -> float:
	return clampf(step * (d - GOLD_RATE_START), 0.0, GOLD_RATE_CAP)


## 硬いブロックの率（0138）。d は空きの列を除いた通算の列番号。40 までは 0 で、240 で 10% になって止まる。
static func hard_rate(d: int) -> float:
	return clampf(0.0005 * (d - 40), 0.0, 0.10)


## 時間切れの警告のカチカチの間隔（秒）。
static func warning_tick_interval(time_left: float) -> float:
	return lerpf(warning_tick_fast, warning_tick_slow, clampf(time_left / maxf(warning_seconds, 0.001), 0.0, 1.0))


static func scroll_speed(phase: int) -> float:
	return base_scroll_speed * (1.0 + 0.12 * (phase - 1) - early_scroll_relief * maxi(5 - phase, 0))


## フェーズクリアでもらうランの灰（#149、試作の式）。seconds_left はクリアしたときの残り秒数、phase はクリアしたフェーズ。
static func clear_ash(seconds_left: float, phase: int, multiplier := 1.0) -> int:
	return maxi(1, roundi((clear_ash_base + clear_ash_per_second * seconds_left + clear_ash_per_phase * phase) * multiplier))


## タイムアタックの記録はミリ秒で持つ。0 は未記録。
static func format_time_attack(milliseconds: int) -> String:
	if milliseconds <= 0:
		return "未記録"
	return "%d:%02d.%03d" % [milliseconds / 60000, milliseconds / 1000 % 60, milliseconds % 1000]
