extends Node
## タイトル・ラン・ゲームオーバー・PRAY の画面を入れ替える。

const TITLE := preload("res://scenes/main/Title.tscn")
const MINING := preload("res://scenes/mining/Mining.tscn")
const GAME_OVER := preload("res://scenes/main/GameOver.tscn")
const PRAY := preload("res://scenes/main/Pray.tscn")

var _screen: Node


func _ready() -> void:
	_show_title()


func _show_title() -> void:
	var title: Title = TITLE.instantiate()
	title.play_pressed.connect(_start_run)
	title.pray_pressed.connect(_show_pray)
	_swap(title)


func _show_pray() -> void:
	var pray: Pray = PRAY.instantiate()
	pray.back_pressed.connect(_show_title)
	_swap(pray)


func _start_run() -> void:
	var mining: Mining = MINING.instantiate()
	mining.cards = MetaProgress.cards
	mining.finished.connect(_on_run_finished)
	_swap(mining)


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
