extends Node
## ランをまたいで残すもの（#153）: 図鑑の記録・最高フェーズ・遊び方を見たか。カードと灰はランの中だけ（0090）。

var save_path := "user://beta_meta.json"
var best_phase: int = 0
## 図鑑の記録 {id: ランで届いた最高 Lv}。見つけたカードだけが入る。
var book: Dictionary = {}
## 初めてのランの「遊び方」を見たか（0081）。データ初期化で消える。
var intro_seen := false


func _ready() -> void:
	load_from_disk()


func record_run(phase: int) -> void:
	best_phase = maxi(best_phase, phase)
	save_to_disk()


## ランで引いたカードを図鑑に残す。届いた Lv が前より高ければ上げる。その場で保存する（ランの途中でやめても残る）。
func discover(id: String, level: int) -> void:
	if level <= Cards.level(book, id):
		return
	book[id] = level
	save_to_disk()


func reset_progress() -> void:
	best_phase = 0
	book = {}
	intro_seen = false


## 前のセーブのカードと灰（"cards"・"ash"）は読まずに捨てる。最高フェーズと遊び方を見たかは残す。
func load_from_disk() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var file := FileAccess.open(save_path, FileAccess.READ)
	var data: Variant = JSON.parse_string(file.get_as_text())
	if not (data is Dictionary):
		return
	best_phase = int(data.get("best_phase", 0))
	book = Cards.sanitize(data.get("book"))
	# 記録がない前のセーブは、もう遊んだ人（最高フェーズ 1 以上）なら見たことにする。
	intro_seen = bool(data.get("intro_seen", best_phase >= 1))


func save_to_disk() -> void:
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"best_phase": best_phase,
		"book": book,
		"intro_seen": intro_seen,
	}))
