extends Node
## タイトル・ラン・ゲームオーバー・図鑑の画面を入れ替える。

const TITLE := preload("res://scenes/main/Title.tscn")
const MINING := preload("res://scenes/mining/Mining.tscn")
const GAME_OVER := preload("res://scenes/main/GameOver.tscn")
const ZUKAN := preload("res://scenes/main/Zukan.tscn")

var _screen: Node


func _ready() -> void:
	# 数値設定（0059）: コードの値を初期値として控えてから、直して残した値を入れる。
	Tuning.capture_defaults()
	Tuning.load_saved()
	_show_title()


func _show_title() -> void:
	var title: Title = TITLE.instantiate()
	title.play_pressed.connect(_start_run)
	title.time_attack_pressed.connect(_start_run.bind(true))
	title.zukan_pressed.connect(_show_zukan.bind(_show_title))
	_swap(title)


## 図鑑の「戻る」は来た画面へ戻る。
func _show_zukan(back_to: Callable) -> void:
	var zukan: Zukan = ZUKAN.instantiate()
	zukan.back_pressed.connect(back_to)
	_swap(zukan)


func _start_run(time_attack := false) -> void:
	var mining: Mining = MINING.instantiate()
	mining.time_attack = time_attack
	if time_attack:
		mining.time_attack_ranked = Tuning.changed_keys().is_empty()
	# ランはデッキが空で始まる（#150）。図鑑の記録は「見つけたカード」として渡し、NEW の判定だけに使う。
	mining.seen = MetaProgress.book.duplicate()
	if not time_attack:
		mining.card_found.connect(MetaProgress.discover)
	mining.show_intro = not MetaProgress.intro_seen
	mining.intro_closed.connect(_on_intro_closed)
	mining.finished.connect(_on_run_finished)
	_swap(mining)


func _on_intro_closed() -> void:
	MetaProgress.intro_seen = true
	MetaProgress.save_to_disk()


func _on_run_finished(result: Dictionary) -> void:
	# 数値設定でデッキを直したランは、最高フェーズを残さない（0111）。
	var time_attack: bool = result.get("time_attack", false)
	if time_attack:
		result["new_best"] = false
		if result.cause == Mining.Cause.GOAL and result.time_attack_ranked and not result.picked:
			result["new_best"] = MetaProgress.record_time_attack(result.time_attack_ms)
		result["best_time_attack_ms"] = MetaProgress.best_time_attack_ms
	elif not result.picked:
		MetaProgress.record_run(result.phase)
	var screen: GameOver = GAME_OVER.instantiate()
	screen.back_pressed.connect(_show_title)
	screen.retry_pressed.connect(_start_run.bind(time_attack))
	_swap(screen)
	screen.show_result(result)


func _swap(next: Node) -> void:
	if _screen:
		_screen.queue_free()
	_screen = next
	add_child(next)
