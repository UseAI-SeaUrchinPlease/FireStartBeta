extends Node
## タイトル・ラン・ゲームオーバー・PRAY・図鑑の画面を入れ替える。

const TITLE := preload("res://scenes/main/Title.tscn")
const MINING := preload("res://scenes/mining/Mining.tscn")
const GAME_OVER := preload("res://scenes/main/GameOver.tscn")
const PRAY := preload("res://scenes/main/Pray.tscn")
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
	title.pray_pressed.connect(_show_pray)
	title.zukan_pressed.connect(_show_zukan.bind(_show_title))
	_swap(title)


func _show_pray() -> void:
	var pray: Pray = PRAY.instantiate()
	pray.back_pressed.connect(_show_title)
	pray.zukan_pressed.connect(_show_zukan.bind(_show_pray))
	_swap(pray)


## 図鑑の「戻る」は来た画面へ戻る。
func _show_zukan(back_to: Callable) -> void:
	var zukan: Zukan = ZUKAN.instantiate()
	zukan.back_pressed.connect(back_to)
	_swap(zukan)


func _start_run() -> void:
	var mining: Mining = MINING.instantiate()
	# ランはデッキが空で始まる（#150）。セーブのカードは「見つけたカード」として渡し、NEW の判定だけに使う。
	mining.seen = MetaProgress.cards.duplicate()
	mining.show_intro = not MetaProgress.intro_seen
	mining.intro_closed.connect(_on_intro_closed)
	mining.finished.connect(_on_run_finished)
	_swap(mining)


func _on_intro_closed() -> void:
	MetaProgress.intro_seen = true
	MetaProgress.save_to_disk()


func _on_run_finished(result: Dictionary) -> void:
	var gain := MetaProgress.record_run(result.phase, result.total_heat, result.cause != Mining.Cause.GAVE_UP)
	var screen: GameOver = GAME_OVER.instantiate()
	screen.back_pressed.connect(_show_title)
	_swap(screen)
	screen.show_result(result, gain, MetaProgress.ash)


func _swap(next: Node) -> void:
	if _screen:
		_screen.queue_free()
	_screen = next
	add_child(next)
