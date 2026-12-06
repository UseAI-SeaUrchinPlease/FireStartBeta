extends Node
## 効果音を鳴らす。wav は tools/make_sounds.gd で作る（0048）。

const SOUNDS: Array[StringName] = [
	&"break_wood", &"break_stone", &"break_copper", &"break_gold", &"break_diamond",
	&"phase_clear", &"game_over", &"menu_select", &"boom", &"power", &"revive", &"tick",
	&"rarity_N", &"rarity_R", &"rarity_SR", &"rarity_SSR",
]
## ブロックが壊れたときの音。素材ごとに変える。
const BREAK_SOUNDS: Dictionary[Rules.Block, StringName] = {
	Rules.Block.WOOD: &"break_wood",
	Rules.Block.STONE: &"break_stone",
	Rules.Block.COPPER: &"break_copper",
	Rules.Block.GOLD: &"break_gold",
	Rules.Block.DIAMOND: &"break_diamond",
}
const POOL_SIZE := 8

var _streams: Dictionary[StringName, AudioStream] = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0


func _ready() -> void:
	# 一時停止中に押したボタンの音も鳴らす。
	process_mode = Node.PROCESS_MODE_ALWAYS
	# preload にしない: wav を作る前でもこのスクリプトを読めるようにする。
	for sound in SOUNDS:
		_streams[sound] = load("res://assets/sounds/%s.wav" % sound)
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)


func play(sound: StringName) -> void:
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % POOL_SIZE
	player.stream = _streams[sound]
	player.play()
