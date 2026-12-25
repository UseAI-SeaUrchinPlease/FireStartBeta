extends Node
## 効果音と BGM を鳴らす。効果音の wav は tools/make_sounds.gd で作る（0048）。BGM は届いた曲（assets/bgm/、0060）。
## 遊ぶ人が決めた全体・BGM・効果音の音量をバスの音量で掛け、user:// に残す（0073）。

const SOUNDS: Array[StringName] = [
	&"break_wood", &"break_stone", &"break_copper", &"break_gold", &"break_diamond", &"break_hard",
	&"phase_clear", &"game_over", &"menu_select", &"boom", &"power", &"revive", &"tick",
	&"rarity_N", &"rarity_R", &"rarity_SR", &"rarity_SSR", &"new_card", &"feed", &"blaze", &"perfect",
	&"menu_hover", &"card_select", &"card_hover", &"pray_charge",
]
## 効果音ごとの音量補正（dB、0210）。素材の wav はそのまま使う。
const SOUND_DB: Dictionary[StringName, float] = {
	&"card_hover": 12.0, &"menu_hover": 5.0,
	&"feed": 2.0, &"card_select": 4.0, &"menu_select": -3.0,
	&"break_wood": 5.0, &"tick": 8.0, &"break_stone": 0.0,
	&"pray_charge": -4.0, &"break_copper": 2.0, &"break_gold": 1.0,
	&"break_hard": -1.0, &"rarity_N": 2.0, &"new_card": 1.0, &"break_diamond": 8.0,
	&"rarity_R": -1.0, &"power": -2.0, &"blaze": 0.0, &"boom": 0.0,
	&"perfect": 1.0, &"phase_clear": 1.0, &"rarity_SR": 1.0,
	&"rarity_SSR": 2.0, &"revive": 3.0, &"game_over": 0.0,
}
## ブロックが壊れたときの音。素材ごとに変える。
const BREAK_SOUNDS: Dictionary[Rules.Block, StringName] = {
	Rules.Block.WOOD: &"break_wood",
	Rules.Block.STONE: &"break_stone",
	Rules.Block.EMBER: &"break_stone",
	Rules.Block.COPPER: &"break_copper",
	Rules.Block.GOLD: &"break_gold",
	Rules.Block.DIAMOND: &"break_diamond",
	Rules.Block.HARD: &"break_hard",
}
## 同時に鳴らせる効果音の数。素材が焚き火に着く音（0076）が増えたので 8 から増やした。
const POOL_SIZE := 16
## BGM と、ffmpeg の ebur128 で測った曲ごとの大きさ（LUFS）。Rules.music_lufs にそろえる（0060）。
const MUSIC: Dictionary[StringName, float] = {
	&"mining": -18.6,
	&"miningdopa": -17.3,
	&"pray": -21.5,
	&"pray2": -26.4,
	&"theme": -20.3,
	&"gameover": -16.6,
}
## ラン中の曲。虹の間は dopa に入れ替え、mining は絞って鳴らし続ける（戻ったら続きから）。
const RUN_MUSIC: Array[StringName] = [&"mining", &"miningdopa"]
## タイトルの曲（0079）。タイトルとタイトルから開いた図鑑で鳴らす。
const TITLE_MUSIC := &"theme"
## ガチャの曲。開くたびにどちらかを選ぶ。
const PRAY_MUSIC: Array[StringName] = [&"pray", &"pray2"]
## ゲームオーバーの画面の曲（0114）。繰り返さないジングルで、鳴り終えたら曲なしにする。
const GAME_OVER_MUSIC := &"gameover"
## 一時停止に入る・出るときに音量を変える秒数。入れ替えの秒数などは Rules（数値設定で直せる）。
const PAUSE_FADE_SECONDS := 0.2
const SILENT_DB := -80.0
## 音量の名前とバス。% は振幅に比例する。
const VOLUME_BUSES: Dictionary[String, StringName] = {"master": &"Master", "bgm": &"BGM", "se": &"SE"}
## 初期値。初期値のときにバスは素通し（0dB）で、振幅は初期値との比で掛ける。
## BGM・効果音は 50% が基準の大きさで、100% は約 +6dB（そろえたあとの一番大きい所が −7.5dB 前後なので、1つの音では割れない）。
const DEFAULT_VOLUMES: Dictionary[String, int] = {"master": 100, "bgm": 50, "se": 50}
const SETTINGS_PATH := "user://settings.json"
## カードの押した音・乗った音を鳴らすもの（0099）の group。カードの絵（CardView）、デッキの枠、一時停止の能力のアイコン。
const CARD_GROUP := &"card_sound"
## 押した音を自分で鳴らすボタンに付ける meta（0099）。キーと同じ処理を通る「II」と、灰が足りないと断る音だけにする PRAY。
const OWN_PRESS_SOUND := &"own_press_sound"
## 乗った音を続けて鳴らしすぎないよう、前に鳴らしてからこの秒数はあける（0099。素材が着く音と同じ）。
const HOVER_GAP := 0.05

## 音量（0〜100 の %）。変えるのは set_volume で。
var volumes: Dictionary[String, int] = DEFAULT_VOLUMES.duplicate()
## 音量の保存先。テストは別のパスにして load_settings で読み直す。
var settings_path := SETTINGS_PATH
## 今聞こえるようにしている曲（なければ空）。
var music: StringName = &""
## ガチャの曲を選ぶ乱数。テストは seed を決める。
var rng := RandomNumberGenerator.new()
var _music_players: Dictionary[StringName, AudioStreamPlayer] = {}
## 曲ごとの音の大きさ（振幅、0〜1）。入れ替えはこれを直線に動かす。
var _levels: Dictionary[StringName, float] = {}
## PRAY の結果の窓で決めた、曲ごとの入れ替えの秒数（0144）。ほかの曲へ入れ替えたら消す。
var _fade_seconds: Dictionary[StringName, float] = {}
## ラン中の PRAY の結果の窓を開いてから閉じ切るまで。この間は一時停止で絞らない（0144）。
var _pray_window := false
var _pause_level := 1.0
var _rainbow_hold := 0.0
## ラン中に PRAY の結果の窓を開いている間、戻る先のラン中の曲（#149）。開いていなければ空。
var _run_music: StringName = &""

var _streams: Dictionary[StringName, AudioStream] = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player := 0
## 前に乗った音を鳴らした時刻（ミリ秒）。テストは戻して続けて鳴らす。
var hover_at := -1000000


func _ready() -> void:
	# 一時停止中に押したボタンの音も鳴らす。
	process_mode = Node.PROCESS_MODE_ALWAYS
	# preload にしない: wav を作る前でもこのスクリプトを読めるようにする。
	for sound in SOUNDS:
		_streams[sound] = load("res://assets/sounds/%s.wav" % sound)
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = &"SE"
		add_child(player)
		_players.append(player)
	rng.randomize()
	for track in MUSIC:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/bgm/%s.wav" % track)
		player.bus = &"BGM"
		add_child(player)
		_music_players[track] = player
		_levels[track] = 0.0
	_music_players[GAME_OVER_MUSIC].finished.connect(_on_game_over_music_finished)
	load_settings()
	# 画面ごとにつなぐと新しいボタンで書き忘れるので、木に入るボタンをここで見る（0099。MouseOnly と同じ）。
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	# 外して入れ直したボタンにも二重につながない。
	if node is BaseButton and not node.pressed.is_connected(_on_button_pressed):
		node.pressed.connect(_on_button_pressed.bind(node))
		node.mouse_entered.connect(hover.bind(node))


## ボタンの押した音。押しても何も起きない（押したときの処理がここのほかにつながっていない）ボタンは鳴らさない。
func _on_button_pressed(button: BaseButton) -> void:
	if button.disabled or button.has_meta(OWN_PRESS_SOUND) or button.pressed.get_connections().size() <= 1:
		return
	play(&"card_select" if button.is_in_group(CARD_GROUP) else &"menu_select")


## ボタンやカードに乗った音。押せないボタンでは鳴らさない。ボタンでない物（能力のアイコン）は画面が自分でつなぐ。
func hover(control: Control) -> void:
	if control is BaseButton and control.disabled:
		return
	var now := Time.get_ticks_msec()
	if now - hover_at < HOVER_GAP * 1000.0:
		return
	hover_at = now
	play(&"card_hover" if control.is_in_group(CARD_GROUP) else &"menu_hover")


## pitch で高さを変える（素材が着く音は素材で変える。0076）。db で小さくする（タイトルの鉱夫。0089）。
func play(sound: StringName, pitch := 1.0, db := 0.0) -> void:
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % POOL_SIZE
	player.stream = _streams[sound]
	player.pitch_scale = pitch
	player.volume_db = SOUND_DB[sound] + db
	player.play()


## 断る音（0210）。短い警告音を低く鳴らし、決定の上がる音と聞き分ける。
func deny() -> void:
	play(&"tick", 0.45, -3.0)


## ランを始めた。mining を頭から鳴らし、虹の状態を戻す。
func start_run_music() -> void:
	for track in RUN_MUSIC:
		_music_players[track].stop()
		_levels[track] = 0.0
	_rainbow_hold = 0.0
	_run_music = &""
	_fade_to(&"mining")


## ガチャを開いた。ガチャの曲が鳴っていれば続け、なければどちらかを選ぶ。
func play_pray_music() -> void:
	if music not in PRAY_MUSIC:
		_fade_to(PRAY_MUSIC[rng.randi() % PRAY_MUSIC.size()])


## ラン中に PRAY の結果の窓を開いた（#149）。ガチャの曲へ入れ替え、ラン中の曲は閉じたら続きから戻れるよう絞ったまま鳴らす。
func play_run_pray_music() -> void:
	_pray_window = true
	_run_music = music
	play_pray_music()
	for track in RUN_MUSIC:
		_fade_seconds[track] = Rules.pray_open_seconds
	_fade_seconds[music] = Rules.pray_music_fade_in_seconds


## ラン中の PRAY の結果の窓を閉じ始めた。ラン中の曲へ戻す。
func resume_run_music() -> void:
	_fade_to(_run_music if _run_music != &"" else &"mining")
	for track in RUN_MUSIC + PRAY_MUSIC:
		_fade_seconds[track] = Rules.pray_close_seconds
	_run_music = &""


## ラン中の PRAY の結果の窓を閉じ切った。一時停止で絞るのを戻す（入れ替えの秒数は、入れ替えが終わるまで残す）。
func end_run_pray_music() -> void:
	_pray_window = false


## タイトルを開いた。図鑑から戻ったとき（theme が鳴っている）は続け、ほかの画面から来たら頭から鳴らす。
func play_title_music() -> void:
	if music == TITLE_MUSIC:
		return
	_music_players[TITLE_MUSIC].stop()
	_fade_to(TITLE_MUSIC)


func stop_music() -> void:
	_fade_seconds.clear()
	music = &""


## ゲームオーバーの画面の曲を頭から鳴らす（0114）。ジングルなので、入れ替えのフェードで頭を弱めない。
func play_game_over_music() -> void:
	var player := _music_players[GAME_OVER_MUSIC]
	player.stop()
	_fade_seconds.clear()
	music = GAME_OVER_MUSIC
	_levels[GAME_OVER_MUSIC] = 1.0
	# 鳴らす前に音量を当てる（止まっていた曲は無音にしてあるので、次の step まで待つと頭が消える）。
	step(0.0)
	player.play()


## 鳴り終えたら曲なしにする。途中でほかの曲へ替えていたら触らない。
func _on_game_over_music_finished() -> void:
	if music == GAME_OVER_MUSIC:
		music = &""


## 効果音の長さ（秒）。ゲームオーバーの曲を効果音のあとに鳴らすのに使う。
func sound_seconds(sound: StringName) -> float:
	return _streams[sound].get_length()


## ラン中、ゲームの時間で毎フレーム呼ぶ。虹の間と、消えてから 2秒は dopa にする。
func set_rainbow(rainbow: bool, delta: float) -> void:
	if music not in RUN_MUSIC:
		return
	_rainbow_hold = Rules.rainbow_music_hold_seconds if rainbow else maxf(_rainbow_hold - delta, 0.0)
	_fade_to(&"miningdopa" if rainbow or _rainbow_hold > 0.0 else &"mining")


func _process(delta: float) -> void:
	step(delta)


## 音量を進める。テストは _process を止めてこれを直接呼ぶ。
func step(delta: float) -> void:
	var paused := get_tree().paused and not _pray_window
	_pause_level = move_toward(_pause_level, db_to_linear(Rules.music_pause_db) if paused else 1.0, delta / PAUSE_FADE_SECONDS)
	for track in MUSIC:
		var player := _music_players[track]
		_levels[track] = move_toward(_levels[track], 1.0 if track == music else 0.0, delta / maxf(_fade_seconds.get(track, Rules.music_fade_seconds), 0.01))
		# ラン中の PRAY の結果の窓は止めて開くので、ガチャの曲は一時停止の分だけ絞らない。
		var level := _levels[track] * (1.0 if track in PRAY_MUSIC else _pause_level)
		if level <= 0.0:
			player.volume_db = SILENT_DB
		elif track in PRAY_MUSIC:
			player.volume_db = gain_db(track) + (level - 1.0) * 40.0
		else:
			player.volume_db = maxf(gain_db(track) + linear_to_db(level), SILENT_DB)
		# 消えた曲は止める。ラン中の2曲は、戻ったら続きから鳴るように絞ったまま鳴らす。
		if _levels[track] == 0.0 and player.playing and not ((music in RUN_MUSIC or _run_music != &"") and track in RUN_MUSIC):
			player.stop()


func _fade_to(track: StringName) -> void:
	# 虹の曲は毎フレーム同じ曲を呼ぶので、曲が変わったときだけ PRAY の秒数を消す。
	if track != music:
		_fade_seconds.clear()
	music = track
	if not _music_players[track].playing:
		_music_players[track].play()


## 音量を変えてバスに掛ける（保存はしない）。0% はバスを止める。
func set_volume(key: String, percent: int) -> void:
	volumes[key] = clampi(percent, 0, 100)
	var bus := AudioServer.get_bus_index(VOLUME_BUSES[key])
	AudioServer.set_bus_mute(bus, volumes[key] == 0)
	AudioServer.set_bus_volume_db(bus, volume_db(key))


## その音量で掛けるバスの音量（dB）。
func volume_db(key: String) -> float:
	if volumes[key] == 0:
		return SILENT_DB
	return linear_to_db(float(volumes[key]) / DEFAULT_VOLUMES[key])


func save_settings() -> void:
	var file := FileAccess.open(settings_path, FileAccess.WRITE)
	if file == null:
		push_warning("音量を保存できませんでした: %s" % settings_path)
		return
	file.store_string(JSON.stringify(volumes))


## 保存した音量を読んで掛ける。ないとき・壊れているときは初期値。知らない名前は捨て、範囲の外は 0〜100 に丸める。
func load_settings() -> void:
	var saved: Variant = null
	if FileAccess.file_exists(settings_path):
		saved = JSON.parse_string(FileAccess.get_file_as_string(settings_path))
	for key in VOLUME_BUSES:
		var value: Variant = saved.get(key) if saved is Dictionary else null
		set_volume(key, roundi(value) if value is float else DEFAULT_VOLUMES[key])


## 曲を Rules.music_lufs にそろえるために足す量（dB）。
func gain_db(track: StringName) -> float:
	return Rules.music_lufs - MUSIC[track]


## テスト用: 曲の音の大きさ（0〜1）と鳴っているか。
func music_level(track: StringName) -> float:
	return _levels[track]


func music_playing(track: StringName) -> bool:
	return _music_players[track].playing
