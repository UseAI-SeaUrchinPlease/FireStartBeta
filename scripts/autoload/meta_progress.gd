extends Node
## ランをまたいで残すもの（#153）: 図鑑の記録・最高フェーズ・遊び方を見たか。カードと灰はランの中だけ（0090）。

var save_path := "user://beta_meta.json"
var best_phase: int = 0
var best_time_attack_ms: int = 0
## 図鑑の記録 {id: ランで届いた最高 Lv}。見つけたカードだけが入る。
var book: Dictionary = {}
## チュートリアルを終えたか飛ばしたことがあるか（0081、0230）。データ初期化で消える。
var intro_seen := false
## 壊れたセーブを別名に移せなかった（#173）。この起動の間は保存しない。
var _save_blocked := false


func _ready() -> void:
	load_from_disk()


func record_run(phase: int) -> void:
	best_phase = maxi(best_phase, phase)
	save_to_disk()


## ゴールしたタイムのうち、いちばん短い記録を残す。更新したかを返す。
func record_time_attack(milliseconds: int) -> bool:
	if milliseconds <= 0 or (best_time_attack_ms > 0 and milliseconds >= best_time_attack_ms):
		return false
	best_time_attack_ms = milliseconds
	save_to_disk()
	return true


## ランで引いたカードを図鑑に残す。届いた Lv が前より高ければ上げる。その場で保存する（ランの途中でやめても残る）。
func discover(id: String, level: int) -> void:
	if level <= Cards.level(book, id):
		return
	book[id] = level
	save_to_disk()


func reset_progress() -> void:
	best_phase = 0
	best_time_attack_ms = 0
	book = {}
	intro_seen = false


## 前のセーブのカードと灰（"cards"・"ash"）は読まずに捨てる。最高フェーズと遊び方を見たかは残す。
## 読めないほど壊れていたら、壊れたファイルを別名（_broken_path）に移して初期値で始める（#173）。
## 移せなければ、元のファイルを初期値で上書きしないよう、この起動の間は保存しない。
## 開けないときも、中身が壊れているとは限らないので移さず、この起動の間は保存しない。
func load_from_disk() -> void:
	var path := save_path
	# 本体がなく一時ファイルだけがあるのは、入れ替えの途中で落ちたとき。一時ファイルは書き終えているので読む。
	if not FileAccess.file_exists(path) and FileAccess.file_exists(_tmp_path()):
		path = _tmp_path()
	if not FileAccess.file_exists(path):
		return
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("セーブを開けなかったので、この起動の間は保存しません: %s" % path)
		_save_blocked = true
		return
	var data: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (data is Dictionary):
		push_warning("セーブを読めませんでした。%s に移して初めからにします: %s" % [_broken_path(), path])
		if DirAccess.rename_absolute(path, _broken_path()) != OK:
			push_warning("壊れたセーブを移せなかったので、この起動の間は保存しません")
			_save_blocked = true
		return
	best_phase = int(data.get("best_phase", 0))
	best_time_attack_ms = maxi(0, int(data.get("best_time_attack_ms", 0)))
	book = Cards.sanitize(data.get("book"))
	# 記録がない前のセーブは、もう遊んだ人（最高フェーズ 1 以上）なら見たことにする。
	intro_seen = bool(data.get("intro_seen", best_phase >= 1))
	# 一時ファイルから読んだら本体に戻す。次の保存が一時ファイルを書き直す前に、読めた記録を本体として残す。
	if path != save_path and DirAccess.rename_absolute(path, save_path) != OK:
		push_warning("一時ファイルを本体に戻せなかったので、この起動の間は保存しません: %s" % path)
		_save_blocked = true


## 一時ファイルに書き終えてから入れ替えるので、書いている途中で落ちても前のセーブが残る（#173）。
func save_to_disk() -> void:
	if _save_blocked:
		return
	var file := FileAccess.open(_tmp_path(), FileAccess.WRITE)
	if file == null:
		push_warning("セーブを書けませんでした: %s" % _tmp_path())
		return
	file.store_string(JSON.stringify({
		"best_phase": best_phase,
		"best_time_attack_ms": best_time_attack_ms,
		"book": book,
		"intro_seen": intro_seen,
	}))
	# 閉じる前に書き出して、書けなかったかを確かめる（バッファに残ったままでは失敗が分からない）。
	file.flush()
	var error := file.get_error()
	# Web 版は書いたファイルを閉じたあとの次のフレームで user:// をまとめて残すので、入れ替えもそこに入る。
	file.close()
	if error != OK:
		push_warning("セーブを書けませんでした: %s" % _tmp_path())
		return
	if DirAccess.rename_absolute(_tmp_path(), save_path) != OK:
		push_warning("セーブを入れ替えられませんでした: %s" % save_path)


func _tmp_path() -> String:
	return save_path.get_basename() + ".tmp.json"


func _broken_path() -> String:
	return save_path.get_basename() + ".broken.json"
