extends Node
## 効果音と BGM を鳴らす。効果音の wav は tools/make_sounds.gd で作る（0048）。BGM は届いた曲（assets/bgm/、0060）。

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
## BGM と、曲ごとの大きさをそろえる分（dB）。目標 -28 LUFS − 測った LUFS（0060。値は todo.md）。
const MUSIC: Dictionary[StringName, float] = {
	&"mining": -9.4,
	&"miningdopa": -10.7,
	&"pray": -6.5,
	&"pray2": -1.6,
}
## ラン中の曲。虹の間は dopa に入れ替え、mining は絞って鳴らし続ける（戻ったら続きから）。
const RUN_MUSIC: Array[StringName] = [&"mining", &"miningdopa"]
## ガチャの曲。開くたびにどちらかを選ぶ。
const PRAY_MUSIC: Array[StringName] = [&"pray", &"pray2"]
## 入れ替えと止めるときの秒数、虹が消えてから dopa を続ける秒数、一時停止で絞る量と秒数。
const FADE_SECONDS := 0.5
const RAINBOW_HOLD_SECONDS := 2.0
const PAUSE_DB := -10.0
const PAUSE_FADE_SECONDS := 0.2
const SILENT_DB := -80.0

## 今聞こえるようにしている曲（なければ空）。
var music: StringName = &""
## ガチャの曲を選ぶ乱数。テストは seed を決める。
var rng := RandomNumberGenerator.new()
var _music_players: Dictionary[StringName, AudioStreamPlayer] = {}
## 曲ごとの音の大きさ（振幅、0〜1）。入れ替えはこれを直線に動かす。
var _levels: Dictionary[StringName, float] = {}
var _pause_level := 1.0
var _rainbow_hold := 0.0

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
	rng.randomize()
	for track in MUSIC:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/bgm/%s.wav" % track)
		add_child(player)
		_music_players[track] = player
		_levels[track] = 0.0


func play(sound: StringName) -> void:
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % POOL_SIZE
	player.stream = _streams[sound]
	player.play()


## ランを始めた。mining を頭から鳴らし、虹の状態を戻す。
func start_run_music() -> void:
	for track in RUN_MUSIC:
		_music_players[track].stop()
		_levels[track] = 0.0
	_rainbow_hold = 0.0
	_fade_to(&"mining")


## ガチャを開いた。ガチャの曲が鳴っていれば続け、なければどちらかを選ぶ。
func play_pray_music() -> void:
	if music not in PRAY_MUSIC:
		_fade_to(PRAY_MUSIC[rng.randi() % PRAY_MUSIC.size()])


func stop_music() -> void:
	music = &""


## ラン中、ゲームの時間で毎フレーム呼ぶ。虹の間と、消えてから 2秒は dopa にする。
func set_rainbow(rainbow: bool, delta: float) -> void:
	if music not in RUN_MUSIC:
		return
	_rainbow_hold = RAINBOW_HOLD_SECONDS if rainbow else maxf(_rainbow_hold - delta, 0.0)
	_fade_to(&"miningdopa" if _rainbow_hold > 0.0 else &"mining")


func _process(delta: float) -> void:
	step(delta)


## 音量を進める。テストは _process を止めてこれを直接呼ぶ。
func step(delta: float) -> void:
	var paused := get_tree().paused
	_pause_level = move_toward(_pause_level, db_to_linear(PAUSE_DB) if paused else 1.0, delta / PAUSE_FADE_SECONDS)
	for track in MUSIC:
		var player := _music_players[track]
		_levels[track] = move_toward(_levels[track], 1.0 if track == music else 0.0, delta / FADE_SECONDS)
		var level := _levels[track] * _pause_level
		player.volume_db = maxf(MUSIC[track] + linear_to_db(level), SILENT_DB) if level > 0.0 else SILENT_DB
		# 消えた曲は止める。ラン中の2曲は、戻ったら続きから鳴るように絞ったまま鳴らす。
		if _levels[track] == 0.0 and player.playing and not (music in RUN_MUSIC and track in RUN_MUSIC):
			player.stop()


func _fade_to(track: StringName) -> void:
	music = track
	if not _music_players[track].playing:
		_music_players[track].play()


## テスト用: 曲の音の大きさ（0〜1）と鳴っているか。
func music_level(track: StringName) -> float:
	return _levels[track]


func music_playing(track: StringName) -> bool:
	return _music_players[track].playing
