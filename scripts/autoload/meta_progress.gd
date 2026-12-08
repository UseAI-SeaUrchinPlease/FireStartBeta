extends Node

var save_path := "user://beta_meta.json"
var ash: int = Rules.start_ash
var best_phase: int = 0
## 持っているカード {id: レベル}。
var cards: Dictionary = {}
var last_ash_gain: int = 0
## 初めてのランの「遊び方」を見たか（0081）。データ初期化で消える。
var intro_seen := false


func _ready() -> void:
	load_from_disk()


## あきらめたときは earns_ash を false にする。灰は増えないが最高フェーズは記録する。
func record_run(phase: int, total_heat: float, earns_ash := true) -> int:
	last_ash_gain = Rules.ash_for(phase, total_heat, Cards.ash_multiplier(cards)) if earns_ash else 0
	ash += last_ash_gain
	best_phase = maxi(best_phase, phase)
	save_to_disk()
	return last_ash_gain


## 灰を払ってカードを引き、保存する。灰が足りなければ何もせず {} を返す。
func pray(count: int, rng: RandomNumberGenerator) -> Dictionary:
	if ash < Gacha.cost(count):
		return {}
	var result := Gacha.pull(cards, count, rng)
	ash += result.refund - Gacha.cost(count)
	cards = result.cards
	save_to_disk()
	return result


func reset_progress() -> void:
	ash = Rules.start_ash
	best_phase = 0
	cards = {}
	last_ash_gain = 0
	intro_seen = false


func load_from_disk() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var file := FileAccess.open(save_path, FileAccess.READ)
	var data: Variant = JSON.parse_string(file.get_as_text())
	if not (data is Dictionary):
		return
	ash = int(data.get("ash", Rules.start_ash))
	best_phase = int(data.get("best_phase", 0))
	cards = Cards.sanitize(data.get("cards"))
	# 記録がない前のセーブは、もう遊んだ人（最高フェーズ 1 以上）なら見たことにする。
	intro_seen = bool(data.get("intro_seen", best_phase >= 1))


func save_to_disk() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"ash": ash,
		"best_phase": best_phase,
		"cards": cards,
		"intro_seen": intro_seen,
	}))
