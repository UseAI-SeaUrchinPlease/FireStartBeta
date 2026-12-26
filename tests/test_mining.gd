extends Node

const MINING := preload("res://scenes/mining/Mining.tscn")
const TITLE := preload("res://scenes/main/Title.tscn")
const ZUKAN := preload("res://scenes/main/Zukan.tscn")
const PRAY := preload("res://scenes/main/Pray.tscn")
const GAME_OVER := preload("res://scenes/main/GameOver.tscn")
const TEST_SAVE_PATH := "user://beta_meta_test.json"
const TEST_TUNING_PATH := "user://tuning_test.json"
const TEST_SETTINGS_PATH := "user://settings_test.json"

var _failures := 0
var _result: Dictionary = {}


func _ready() -> void:
	# ゲームオーバーの画面を作るたびにリーダーボードのサーバーへ通信しない（#154）。
	LeaderboardView.fetch_enabled = false
	# 仮決めの数値を直してもテストが壊れないように固定値を入れる。
	Rules.pray_open_seconds = 0.0
	Rules.pray_close_seconds = 0.0
	Rules.phase_seconds = 10.0
	Rules.early_heat_relief = 0.0
	Rules.early_scroll_relief = 0.0
	Rules.base_scroll_speed = 0.0
	Rules.dig_seconds = {Rules.Block.WOOD: 0.2, Rules.Block.STONE: 0.2, Rules.Block.COPPER: 0.2, Rules.Block.GOLD: 0.2, Rules.Block.DIAMOND: 0.2, Rules.Block.HARD: 0.2}
	# 急スクロールは確かめるテストだけで入れる（空の盤面を使うテストが変わらないように）。
	Rules.rush_rate = 1.0
	# 氷結はいつでも止まり、割合では解けない（確かめるテストだけで値を入れる）。
	Rules.freeze_start_ratio = 0.0
	Rules.freeze_thaw_ratio = 0.0
	# 時間切れの警告は出さない（フェーズが 10秒なので、出すとどのテストでも始めから鳴る）。
	Rules.warning_seconds = 0.0
	Rules.restore_delay = 0.5
	Rules.heat = {Rules.Block.WOOD: 1.0, Rules.Block.STONE: 1.0, Rules.Block.COPPER: 1.0, Rules.Block.GOLD: 1.0, Rules.Block.DIAMOND: 1.0, Rules.Block.HARD: 1.0}
	await _run()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_TUNING_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS_PATH))
	if _failures == 0:
		print("test_mining: OK")
	get_tree().quit(1 if _failures > 0 else 0)


## 既存のテストは温度 0 のまま着火後から始める。
func _skip_ember(mining: Mining) -> void:
	if mining.intro:
		mining.intro.skip.pressed.emit()
	mining._campfire.lit = true
	mining._board.clear_block(Mining.EMBER_CELL)
	mining._ember.hide()
	mining._dark.hide()
	mining._hud.show_ash(mining.ash)
	mining._refresh()


func _run_ember() -> void:
	var speed := Rules.base_scroll_speed
	Rules.base_scroll_speed = 10.0
	var mining: Mining = MINING.instantiate()
	add_child(mining)
	mining.set_process(false)
	var board := mining._board
	var cell := Vector2i(Mining.START_CELL) + Vector2i(3, 0)
	_check(board.block_at(cell) == Rules.Block.EMBER and board.block_at(cell - Vector2i.RIGHT) == Rules.Block.EMPTY
		and board.block_at(cell - 2 * Vector2i.RIGHT) == Rules.Block.EMPTY, "the path to the ember is clear")
	_check(mining._dark.visible and not mining._campfire.lit and mining._hud.phase_banner == null, "the run opens dark without a phase banner")
	var ash := mining.ash
	mining.pray()
	mining.pray(true)
	_check(mining.ash == ash and mining.pray_window == null, "both PRAY inputs are denied before ignition")
	mining._on_pause_pressed()
	_check(get_tree().paused, "pause works before ignition")
	mining._pause_menu.close()
	for id in ["range", "blast", "mspd", "meteor", "magnet"]:
		mining._set_slot(mining.deck.find(""), id, 1)
	var other := cell + Vector2i.RIGHT
	while board.block_at(other) == Rules.Block.EMPTY:
		other.x += 1
	var before := board._columns.duplicate(true)
	var wait := mining._meteor_wait
	mining.step(30.0, Vector2.ZERO, other)
	_check(board._columns == before and board.progress_at(other) == 0.0 and mining._meteor_wait == wait, "other blocks and timed cards wait")
	mining.step(0.5, Vector2.ZERO, cell)
	mining.step(0.75, Vector2.ZERO, Mining.NO_CELL)
	_check(board.progress_at(cell) == 0.25, "the ember recovers after the normal delay")
	mining.step(1.5, Vector2.ZERO, cell)
	_check(board.progress_at(cell) == 1.75, "speed cards do not shorten the dig")
	_check(mining._effects.breaks.is_empty(), "partial digging has no break effect")
	mining.step(0.25, Vector2.ZERO, cell)
	_check(mining._effects.breaks.size() == 1 and mining._effects.breaks[0].cell == cell
		and mining._effects.breaks[0].block == Rules.Block.EMBER, "the ember has a break effect")
	before[cell.x][cell.y] = Rules.Block.EMPTY
	_check(board._columns == before and not mining._ember.visible and mining._combo == 0 and mining._streak == 0.0, "only the ember breaks")
	var piece: Shards = mining.get_node("Ui/EmberShards").get_child(0)
	piece.advance(Shards.FLY_SECONDS * 0.5)
	_check(mining.time_left == mining.time_full and mining.elapsed == 0.0 and mining.scroll_x == 0.0
		and mining.heat == 0.0 and not mining._campfire.lit, "the clock waits for landing")
	piece.advance(Shards.FLY_SECONDS * 0.5)
	piece.advance(Shards.LAST_SECONDS)
	_check(mining._campfire.lit and mining.heat == 10.0 and mining.total_heat == 10.0 and mining.momentum() > 0.0
		and mining._hud.phase_banner != null, "the first shard ignites phase one exactly once")
	mining.step(0.1, Vector2.ZERO, Mining.NO_CELL)
	_check(mining.time_left < mining.time_full and mining.scroll_x > 0.0, "time and scrolling start on landing")
	await get_tree().create_timer(0.6).timeout
	_check(not mining._dark.visible, "the screen fades back in")
	mining.queue_free()
	Rules.base_scroll_speed = speed


func _run_breaks() -> void:
	await get_tree().process_frame
	var mining := _start()
	var effects := mining._effects
	effects.set_process(false)
	var board := mining._board
	var cell := _block_cell(board, 5)
	var block := board.block_at(cell)
	board.break_block(cell)
	_check(effects.breaks.size() == 1 and effects.breaks[0].cell == cell and effects.breaks[0].block == block, "the effect keeps the broken block and cell")
	board.break_block(cell)
	_check(effects.breaks.size() == 1, "an empty cell adds no effect")
	effects._process(0.4)
	_check(effects.breaks.size() == 1 and effects.breaks[0].t == 0.0, "a new break starts at zero even on a long frame")
	await get_tree().process_frame
	effects._process(0.08)
	_check(effects.breaks.size() == 1 and effects.breaks[0].t == Effects.POP_SECONDS, "only debris remains after 0.08 seconds")
	effects._process(0.32)
	_check(effects.breaks.is_empty(), "debris expires after 0.4 seconds")
	_check(Effects._pop_rect(Vector2(16, 16), 0.0) == Rect2(0, 0, 32, 32) and not Effects._pop_rect(Vector2(16, 16), Effects.POP_SECONDS).has_area(),
		"the pop starts at the cell and is not drawn after 0.08 seconds")
	_check(Effects._pop_side(0.0) == 32 and Effects._pop_side(0.5) == 39 and Effects._pop_side(0.999) == 42, "the pop eases out to 1.3 times the cell size")
	_check(Effects._debris_position(Vector2(16, 16), Vector2(50, -100), 0.2) == Vector2(24, 9), "debris follows gravity and snaps to the 3px grid")
	for x in range(6, 10):
		board.break_block(_block_cell(board, x))
	_check(effects.breaks.size() == 4, "all four simultaneous breaks have effects")
	mining.queue_free()


func _test_first_screen() -> void:
	var a := Board.new()
	var b := Board.new()
	a.setup(1)
	b.setup(7)
	var differs := false
	for x in 40:
		for y in ColumnGenerator.ROWS:
			var cell := Vector2i(x, y)
			var same := a.block_at(cell) == b.block_at(cell)
			if x < 20:
				_check(same, "first screen matches at %s" % cell)
			elif not same:
				differs = true
	_check(differs, "different run seeds change blocks after the first screen")
	_check(a.is_solid(Mining.EMBER_CELL + Vector2i.RIGHT), "a block is available beside the ember")
	a.free()
	b.free()


## 序盤は目標もスクロールも緩めるが、追いつかれれば負ける（#185）。
func _run_early_relief() -> void:
	Rules.early_heat_relief = 10.0
	Rules.early_scroll_relief = 0.075
	Rules.base_scroll_speed = 24.0
	Rules.phase_seconds = 30.0
	var mining := _start()
	mining._board.setup(1)
	mining._board.clear_block(Mining.EMBER_CELL)
	mining.add_heat(Rules.EMBER_HEAT)
	for i in 180:
		mining.step(0.05, Vector2.ZERO, Mining.NO_CELL)
	_check(_result.is_empty() and mining.phase == 1, "着火後9秒は道を掘る余裕がある")
	for i in 60:
		if mining._over:
			break
		mining.step(0.05, Vector2.ZERO, Mining.NO_CELL)
	_check(_result.get("cause") == Mining.Cause.CAUGHT, "道を掘らずにいると序盤でも追いつかれる")
	mining.queue_free()

	mining = _start()
	mining.add_heat(60.0)
	_check(mining.phase == 2 and mining._campfire.target == 95.0, "フェーズ2の目標が表示に反映される")
	mining.add_heat(95.0)
	_check(mining.phase == 3 and mining._campfire.target == 132.0, "フェーズ3の目標が表示に反映される")
	mining.add_heat(132.0)
	_check(mining.phase == 4 and mining.time_left == 30.0, "序盤の3フェーズをクリアしても制限時間は30秒")
	mining.queue_free()
	Rules.early_heat_relief = 0.0
	Rules.early_scroll_relief = 0.0
	Rules.base_scroll_speed = 0.0
	Rules.phase_seconds = 10.0


func _run() -> void:
	_run_early_relief()
	_test_first_screen()
	await _run_breaks()
	await _run_ember()
	_run_scroll_teleport()
	var mining := _start()
	mining.add_heat(Rules.target_heat(1) - 1.0)
	_check(mining.phase == 1, "just below the target stays in phase 1")
	mining.step(4.0, Vector2.ZERO, Mining.NO_CELL)
	mining.add_heat(1.0)
	_check(mining.phase == 2 and mining.heat == 0.0, "reaching the target moves on at once and resets the heat")
	_check(mining.time_left == 10.0, "the next phase gets the full time")
	_check(mining.total_heat == Rules.target_heat(1), "total heat keeps what was collected")
	mining.step(10.1, Vector2.ZERO, Mining.NO_CELL)
	_check(_result.get("cause") == Mining.Cause.COLD, "running out of time below the target is game over")
	_check(_result.get("phase") == 2, "the result has the phase reached")
	mining.queue_free()

	mining = _start()
	var board: Board = mining.get_node("%Board")
	board.setup(1)
	var cell := Vector2i(5, 0)
	while board.block_at(cell) == Rules.Block.EMPTY:
		cell.y += 1
	mining.step(0.15, Vector2.ZERO, cell)
	var miner: Player = mining.get_node("%Player")
	# 掘っている間はつるはしを振り、やめると持つだけに戻る（0069）。0.15秒は打ち下ろしの途中のコマ（0104）。
	_check(miner._swing > 0.0 and miner.pickaxe_degrees() == Player.swing_degrees(0.15 / Player.SWING_SECONDS), "the miner swings the pickaxe while digging")
	mining.step(0.01, Vector2.ZERO, Mining.NO_CELL)
	_check(miner.pickaxe_degrees() == Player.REST_DEGREES, "the pickaxe rests when digging stops")
	# 振りはコマで切り替える（0104）: 振りかぶって止め、1コマで打ち下ろし、当たった形で止め、1コマで戻る。
	var poses := []
	for i in 32:
		poses.append(Player.swing_degrees(i / 32.0))
	_check(poses.slice(0, 12).all(func(d: float) -> bool: return d == Player.RAISED_DEGREES)
		and poses[12] == Player.REST_DEGREES and poses.slice(16, 26).all(func(d: float) -> bool: return d == Player.STRUCK_DEGREES)
		and poses[26] == Player.REST_DEGREES and poses[31] == Player.REST_DEGREES,
		"the swing holds the wind-up, strikes in one frame, holds the hit and comes back in one frame")
	var kinds := {}
	for d in poses:
		kinds[d] = true
	_check(kinds.size() == 3, "the swing uses only fixed poses, no in-between angles")
	_check(Player.swing_degrees(Player.STRIKE_SHARE) == Player.STRUCK_DEGREES and Player.swing_degrees(Player.STRIKE_SHARE - 0.01) != Player.STRUCK_DEGREES,
		"the strike lands at STRIKE_SHARE")
	mining.step(0.1, Vector2.ZERO, cell)
	_check(board.block_at(cell) == Rules.Block.EMPTY, "digging progress stays on the block while the cursor is briefly away")
	_check(mining.get_node("%Flying").get_child_count() == 1, "the broken block flies to the fire")
	# 粒は 24 個の 3px の片に砕け、最初の片が着くと温度が上がり、最後の片が着くと消える（0088）。
	var shards: Shards = mining.get_node("%Flying").get_child(0)
	var at := shards.positions()
	_check(at.size() == Shards.COUNT and at.all(func(p: Vector2) -> bool: return fmod(p.x, Shards.DOT) == 0.0 and fmod(p.y, Shards.DOT) == 0.0),
		"the broken block becomes 24 shards on the shard grid")
	_check(Shards.alpha_at(0.0) == 0.7 and Shards.alpha_at(0.5) == 0.7 and is_equal_approx(Shards.alpha_at(0.75), 0.45)
		and is_equal_approx(Shards.alpha_at(1.0), 0.2), "the shards start at 0.7 and fade to 0.2 over the second half of the flight")
	_check(mining.heat == 0.0, "heat waits until the piece reaches the fire")
	await get_tree().create_timer(Mining.FLY_SECONDS + 0.2).timeout
	_check(mining.heat == 1.0, "heat rises when the piece arrives")
	_check(is_instance_valid(shards) and shards.positions().size() < Shards.COUNT, "the later shards are still flying in")
	await get_tree().create_timer(Shards.LAST_SECONDS - Mining.FLY_SECONDS).timeout
	_check(not is_instance_valid(shards) and mining.heat == 1.0, "the shards vanish once the last one lands, without more heat")

	# 掘るのをやめたマスは restore_delay 秒おいて、1秒で掘る1秒分ずつ戻る。戻る途中に掘れば続きから（0082）。
	var left := cell + Vector2i(1, 0)
	while board.block_at(left) == Rules.Block.EMPTY:
		left.x += 1
	mining.step(0.15, Vector2.ZERO, left)
	mining.step(0.45, Vector2.ZERO, Mining.NO_CELL)
	_check(is_equal_approx(board.progress_at(left), 0.15), "progress waits before it starts to go back")
	mining.step(0.1, Vector2.ZERO, Mining.NO_CELL)
	_check(is_equal_approx(board.progress_at(left), 0.1), "abandoned progress goes back at the base digging speed from the end of the wait")
	# 掘ったあとに戻すので、戻ってきたフレームはもう戻らない（#175）。
	mining.step(0.05, Vector2.ZERO, left)
	_check(is_equal_approx(board.progress_at(left), 0.15), "digging again continues from what is left")
	mining.step(0.8, Vector2.ZERO, Mining.NO_CELL)
	_check(board.progress_at(left) == 0.0 and board.block_at(left) != Rules.Block.EMPTY, "an abandoned block goes back to whole")
	# 戻り始める秒数が 0 でも、掘り続ければ壊れる（#175）。
	Rules.restore_delay = 0.0
	for i in 5:
		mining.step(0.05, Vector2.ZERO, left)
	_check(board.block_at(left) == Rules.Block.EMPTY, "a block still breaks when the wait before going back is 0")
	Rules.restore_delay = 0.5

	var player: Player = mining.get_node("%Player")
	var overlapped := false
	for i in 60:
		mining.step(0.05, Vector2.RIGHT, Mining.NO_CELL)
		overlapped = overlapped or player._blocked(player.position, board)
	_check(not overlapped, "the player never overlaps a block")
	for i in 60:
		mining.step(0.05, Vector2.UP, Mining.NO_CELL)
	_check(player.position.y >= Player.SIZE.y / 2.0, "the player stays inside the board")
	mining.queue_free()

	# フレームが跳んで1回で大きく動いても、壁や盤面の端を飛び越えない（#46）。
	mining = _start()
	board = mining.get_node("%Board")
	player = mining.get_node("%Player")
	player.position = Vector2(2.5, 0.5) * Board.CELL
	mining.step(0.5, Vector2.UP, Mining.NO_CELL)
	_check(player.position.y >= Player.SIZE.y / 2.0, "a long frame does not carry the player above the board")
	player.position = Vector2(2.5, ColumnGenerator.ROWS - 0.5) * Board.CELL
	mining.step(0.5, Vector2.DOWN, Mining.NO_CELL)
	_check(player.position.y <= ColumnGenerator.ROWS * Board.CELL - Player.SIZE.y / 2.0, "a long frame does not carry the player below the board")
	player.position = Vector2(2.5, 2.5) * Board.CELL
	var first_wall := 5
	while not board.is_solid(Vector2i(first_wall, 2)):
		first_wall += 1
	mining.step(3.0, Vector2.RIGHT, Mining.NO_CELL)
	_check(player.right_edge() <= first_wall * Board.CELL, "a long frame does not carry the player through a block")
	mining.queue_free()

	Rules.base_scroll_speed = 1000.0
	mining = _start()
	_wall(mining, [3])
	mining.step(0.2, Vector2.ZERO, Mining.NO_CELL)
	_check(_result.get("cause") == Mining.Cause.CAUGHT, "the scroll catching a player pinned against a wall is game over")
	mining.queue_free()
	Rules.base_scroll_speed = 0.0

	# セーブ（#153）: 残すのは最高フェーズ・図鑑の記録（見つけたカードと届いた最高 Lv）・遊び方を見たか。
	MetaProgress.save_path = TEST_SAVE_PATH
	MetaProgress.reset_progress()
	MetaProgress.record_run(3)
	MetaProgress.record_run(2)
	_check(MetaProgress.best_phase == 3, "the best phase is recorded and a worse run keeps it")
	MetaProgress.discover("bless", 1)
	MetaProgress.discover("bless", 3)
	MetaProgress.discover("bless", 2)
	_check(MetaProgress.book == {"bless": 3}, "the book keeps the best level a card reached")
	MetaProgress.reset_progress()
	_check(MetaProgress.book.is_empty() and MetaProgress.best_phase == 0, "resetting clears the book and the best phase")
	MetaProgress.load_from_disk()
	_check(MetaProgress.best_phase == 3 and MetaProgress.book == {"bless": 3}, "the best phase and the book survive a reload")
	# 前のセーブのカードと灰は捨て、最高フェーズと遊び方を見たかは残す。
	var old := FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	old.store_string(JSON.stringify({"ash": 80, "best_phase": 7, "cards": {"mspd": 3}, "intro_seen": true}))
	old.close()
	MetaProgress.load_from_disk()
	_check(MetaProgress.best_phase == 7 and MetaProgress.book.is_empty() and MetaProgress.intro_seen and MetaProgress.best_time_attack_ms == 0,
		"an old save drops its cards and ash and keeps the best phase")
	MetaProgress.save_to_disk()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE_PATH))
	_check(not saved.has("ash") and not saved.has("cards"), "the next save no longer holds cards or ash")
	# 一時ファイルに書いてから入れ替え、壊れたセーブは別名に移して初期値で始める（#173）。
	var tmp_path := TEST_SAVE_PATH.get_basename() + ".tmp.json"
	var broken_path := TEST_SAVE_PATH.get_basename() + ".broken.json"
	_check(not FileAccess.file_exists(tmp_path), "saving leaves no temporary file behind")
	DirAccess.rename_absolute(TEST_SAVE_PATH, tmp_path)
	MetaProgress.reset_progress()
	MetaProgress.load_from_disk()
	_check(MetaProgress.best_phase == 7 and FileAccess.file_exists(TEST_SAVE_PATH) and not FileAccess.file_exists(tmp_path),
		"a save left only in the temporary file is read and put back in place")
	old = FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	old.store_string("{broken")
	old.close()
	# 起動したときと同じく、初期値から読む。
	MetaProgress.reset_progress()
	MetaProgress.load_from_disk()
	_check(MetaProgress.best_phase == 0 and not FileAccess.file_exists(TEST_SAVE_PATH)
		and FileAccess.get_file_as_string(broken_path) == "{broken", "a broken save is moved aside and the game starts fresh")
	MetaProgress.record_run(2)
	_check(FileAccess.get_file_as_string(broken_path) == "{broken", "saving after that keeps the broken file")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(broken_path))
	MetaProgress.reset_progress()

	_run_title_reset()
	_run_sounds()
	_run_button_sounds()
	_run_music()
	await _run_card_art()
	_run_skill_popups()
	await _run_zukan_sections()
	await _run_fire_feel()
	await _run_how_to_play()
	_run_banners()
	await _run_perfect()
	_run_center_fire()
	_run_pray_fade()
	await _run_run_pray()
	_run_timed_first()
	await _run_pray_plus()
	await _run_flight()
	await _run_deck()
	_run_window_moves()
	await _run_window_drag()
	_run_hold()
	await _run_game_over()
	await _run_leaderboard()
	await _run_ash_count()
	_run_text_tiers()
	await _run_volume()
	_run_tuning_next()
	_run_tuning_deck()
	await _run_time_attack()
	_run_wide_screen()

	await _run_cards()


## タイトルからゴール、リトライ、失敗、セーブの読み直しまでを確かめる（#252）。
func _run_time_attack() -> void:
	var endless := _start()
	_check("time" not in endless._maxed() and "sand" not in endless._maxed(), "エンドレスでは延長と時の砂を引ける")
	endless.queue_free()
	var race: Mining = MINING.instantiate()
	race.time_attack = true
	add_child(race)
	race.set_process(false)
	_skip_ember(race)
	_check("time" in race._maxed() and "sand" in race._maxed(), "タイムアタックでは延長と時の砂を引けない")
	_check(not race._hud.get_node("%TimeLabel").visible and not race._hud.get_node("%TimeGauge").visible, "残り秒数とゲージを隠す")
	race.step(2.0, Vector2.ZERO, Mining.NO_CELL)
	var before := race.ash
	race.add_heat(Rules.target_heat(1))
	_check(race.ash - before == Rules.clear_ash(Rules.phase_seconds - 2.0, 1), "フェーズにかかった秒数を引いて灰を計算する")
	race.step(Rules.phase_seconds + 1.0, Vector2.ZERO, Mining.NO_CELL)
	_check(race.time_left < 0.0 and not race._over and race.warning_level() == 0, "時間を超えても警告も敗北もない")
	before = race.ash
	race.add_heat(Rules.target_heat(2))
	_check(race.ash - before == Rules.clear_ash(0.0, 2), "時間を超えたら残り0秒として灰を計算する")
	var caught := [{}]
	race.finished.connect(func(r: Dictionary) -> void: caught[0] = r)
	race.time_left = 0.0
	race.step(0.1, Vector2.ZERO, Mining.NO_CELL)
	_wall(race, [3])
	var speed := Rules.base_scroll_speed
	Rules.base_scroll_speed = 1000.0
	race.step(0.2, Vector2.ZERO, Mining.NO_CELL)
	Rules.base_scroll_speed = speed
	_check(caught[0].get("cause") == Mining.Cause.CAUGHT, "時間を超えたあとも追いつかれたら負ける")
	race.queue_free()

	MetaProgress.reset_progress()
	MetaProgress.intro_seen = true
	MetaProgress.best_phase = 3
	MetaProgress.book = {"bless": 2}
	var main := Node.new()
	add_child(main)
	main.set_script(load("res://scenes/main/main.gd"))
	Tuning.capture_defaults()
	main._show_title()
	var title: Title = main._screen
	title.get_node("%TimeAttackButton").pressed.emit()
	var mining: Mining = main._screen
	mining.set_process(false)
	_check(mining.time_attack and mining.elapsed == 0.0 and not mining.card_found.is_connected(MetaProgress.discover),
		"タイムアタックは図鑑を記録せず、着火前は時計が止まる")
	# 始めの数列だけでは seed が違っても同じ並びになることがある。
	mining._board.block_at(Vector2i(29, 0))
	var columns := mining._board._columns.duplicate(true)
	var first_seed := mining.board_seed
	var same: Mining = MINING.instantiate()
	same.time_attack = true
	same.board_seed = first_seed
	add_child(same)
	same.set_process(false)
	same._board.block_at(Vector2i(29, 0))
	_check(same._board._columns == columns, "seed を差し替えると同じ盤面を再現できる")
	same.queue_free()
	_skip_ember(mining)
	mining.step(0.5, Vector2.ZERO, Mining.NO_CELL)
	_check(is_equal_approx(mining.elapsed, 0.5), "着火後に時計が進む")
	mining.phase = Rules.TIME_ATTACK_GOAL - 2
	mining.add_heat(Rules.target_heat(mining.phase))
	_check(not mining._over and mining.phase == Rules.TIME_ATTACK_GOAL - 1 and mining.ash > Rules.run_start_ash,
		"ゴール手前までは通常のフェーズクリアと灰の獲得")
	mining.elapsed = 12.345
	mining.add_heat(Rules.target_heat(mining.phase))
	_check(main._screen is GameOver and mining._over and MetaProgress.best_time_attack_ms == 12345,
		"目標到達で終わり、タイムを保存する")
	_check(MetaProgress.best_phase == 3 and MetaProgress.book == {"bless": 2}, "通常ランの記録は変わらない")
	var result: GameOver = main._screen
	var goal_run := result._result.duplicate()
	_check(result.get_node("%CauseLabel").text == "自己ベスト更新！", "結果に自己ベスト更新を出す")
	_check(result.leaderboard.visible and result.can_register() and result.leaderboard.mode == "time_attack", "ゴール時はタイムアタックのランキングを出す")
	var times: Array[Dictionary] = []
	for i in 10:
		times.append({"rank": i + 1, "name": "ひの%d" % i, "time_ms": 10000 + i * 300})
	result.leaderboard.show_runs(times)
	var cells := result.leaderboard._table.get_children()
	_check(cells.size() == 33 and (cells[5] as Label).text == "0:10.000", "順位・名前・ミリ秒までのタイムを出す")
	_check(result.entry != null and result.entry._heading.text == "9 位に入りました！", "速ければ名前入力を出す")
	_check(result.entry.payload.seed == first_seed and result.entry.payload.time_ms == 12345
		and result.entry.payload.mode == "time_attack" and result.entry.payload.cause == "goal"
		and result.entry.payload.phase == Rules.TIME_ATTACK_GOAL, "実際のランの seed と計測タイムで登録する")
	await get_tree().process_frame
	var column: Control = result.get_node("Center/Column")
	_check(column.size.x <= 640.0 and column.size.y <= 360.0, "タイムアタックの結果とランキングが画面に収まる")
	LeaderboardEntry.send_enabled = false
	result.entry.name_edit.text = "ひの"
	result.entry.submit()
	_check(result.entry.last_payload.seed == first_seed and result.entry.last_payload.time_ms == 12345, "登録時にも seed とタイムを送る")
	result.entry.on_completed(HTTPRequest.RESULT_SUCCESS, 201, PackedStringArray(), '{"rank":9}'.to_utf8_buffer())
	await get_tree().process_frame
	var registered := times.duplicate()
	registered.insert(8, {"rank": 9, "name": "ひの", "time_ms": 12345})
	registered.resize(10)
	registered[9] = {"rank": 10, "name": "ひの8", "time_ms": 12400}
	result.leaderboard.show_runs(registered)
	var mine: Label = result.leaderboard._table.get_children()[3 * 9 + 1]
	_check(result.entry == null and mine.get_theme_color("font_color").is_equal_approx(LeaderboardView.MINE_COLOR), "登録後は自分の行を橙にし、登録窓を閉じる")
	LeaderboardEntry.send_enabled = true
	result.get_node("%RetryButton").pressed.emit()
	mining = main._screen
	mining.set_process(false)
	mining._board.block_at(Vector2i(29, 0))
	_check(mining.time_attack and mining.board_seed != first_seed and mining._board._columns != columns and mining.elapsed == 0.0,
		"リトライは新しい盤面で同じモードを始める")
	_skip_ember(mining)
	mining.elapsed = 1.0
	mining._end(Mining.Cause.COLD)
	_check(MetaProgress.best_time_attack_ms == 12345, "失敗は記録しない")
	result = main._screen
	result.leaderboard.show_runs([])
	_check(not result.leaderboard.visible and result.entry == null and not result.can_register(), "失敗時はランキングも登録窓も出さない")
	for milliseconds: int in [15000, 12000]:
		result = main._screen
		result.get_node("%RetryButton").pressed.emit()
		mining = main._screen
		mining.set_process(false)
		_skip_ember(mining)
		mining.phase = Rules.TIME_ATTACK_GOAL - 1
		mining.elapsed = milliseconds / 1000.0
		mining.add_heat(Rules.target_heat(mining.phase))
		_check(MetaProgress.best_time_attack_ms == mini(12345, milliseconds), "盤面が変わっても最速の記録を残す")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MetaProgress.save_path))
	_check(saved.keys().size() == 4 and saved.best_time_attack_ms == 12000, "seed はセーブに残さない")
	MetaProgress.reset_progress()
	MetaProgress.load_from_disk()
	_check(MetaProgress.best_time_attack_ms == 12000, "自己ベストを読み直せる")
	result = main._screen
	result.get_node("%RetryButton").pressed.emit()
	mining = main._screen
	mining.set_process(false)
	_skip_ember(mining)
	mining._open_tuning()
	mining.tuning.close()
	mining.phase = Rules.TIME_ATTACK_GOAL - 1
	mining.elapsed = 2.0
	mining.add_heat(Rules.target_heat(mining.phase))
	_check(MetaProgress.best_time_attack_ms == 12000, "数値設定を開いたランは記録しない")
	result = main._screen
	result.leaderboard.show_runs([])
	_check(result.leaderboard.visible and not result.can_register() and result.entry == null and result.leaderboard._note.visible,
		"数値設定を開いたランはランキングを出すが登録しない")
	result.get_node("%BackButton").pressed.emit()
	title = main._screen
	_check(title.get_node("%BestTimeLabel").text.ends_with("0:12.000"), "タイトルに自己ベストを出す")
	title.get_node("%PlayButton").pressed.emit()
	mining = main._screen
	_check(not mining.time_attack, "PLAY はエンドレスを始める")
	main.queue_free()
	await get_tree().process_frame
	MetaProgress.reset_progress()
	_check(MetaProgress.best_time_attack_ms == 0, "初期化で自己ベストを消す")

	# リーダーボードを読めた場合の登録の分岐。
	for case in ["空き", "同タイム", "遅い", "デッキ編集", "あきらめ"]:
		result = GAME_OVER.instantiate()
		add_child(result)
		var run := goal_run.duplicate()
		run.time_attack_ms = times[-1].time_ms
		if case == "遅い":
			run.time_attack_ms += 1
		if case == "デッキ編集":
			run.picked = true
		if case == "あきらめ":
			run.cause = Mining.Cause.GAVE_UP
		result.show_result(run)
		var board_rows: Array[Dictionary] = []
		if case in ["同タイム", "遅い"]:
			board_rows = times
		result.leaderboard.show_runs(board_rows)
		_check(result.leaderboard.visible == (case != "あきらめ"), "%s のランキング表示" % case)
		_check((result.entry != null) == (case == "空き"), "%s の登録窓の表示" % case)
		result.queue_free()
	await get_tree().process_frame


## 数値設定で「次から効く」値は、今のランやフェーズを変えない。引けるカードがない PRAY は断る（#175）。
func _run_tuning_next() -> void:
	var slots := Rules.deck_slots
	var mining := _start()
	Rules.deck_slots = slots + 3
	mining.phase = Rules.deck_slot_every
	mining.add_heat(Rules.target_heat(mining.phase))
	_check(mining.deck.size() == slots + 1, "changing the first slot count mid-run waits for the next run")
	Rules.deck_slots = slots
	mining.queue_free()

	mining = _start()
	mining.add_heat(12.0)
	var pace := mining.momentum()
	Rules.phase_seconds = 60.0
	_check(is_equal_approx(mining.momentum(), pace), "changing the phase length leaves the current phase's fire alone")
	mining.add_heat(Rules.target_heat(1))
	_check(mining.time_left == 60.0, "the new phase length starts with the next phase")
	Rules.phase_seconds = 10.0
	mining.queue_free()

	var all := {}
	for card in Cards.ALL:
		all[card.id] = Cards.MAX_LEVEL
	mining = _start(all)
	mining.ash = Gacha.cost(1) * 2
	_pull(mining)
	var deny: Tween = mining.get_node("%Hud")._deny_tween
	_check(deny != null and deny.is_valid() and not is_instance_valid(mining.pray_window) and mining.ash == Gacha.cost(1) * 2,
		"with every card at the cap PRAY is refused with a shake and costs nothing")
	mining.queue_free()


## 数値設定のデッキの欄（0111）: ラン中だけ出し、枠ごとにカードと Lv を直すとすぐ効く。直したランは帯に出し、図鑑と最高フェーズに残さない。
func _run_tuning_deck() -> void:
	MetaProgress.intro_seen = true
	var main := Node.new()
	add_child(main)
	main.set_script(load("res://scenes/main/main.gd"))
	main._start_run()
	var mining: Mining = main._screen
	_skip_ember(mining)
	var panel := mining.tuning
	mining._pause_menu.tuning_requested.emit()
	var pick: OptionButton = panel._deck_box.find_child("Card0", true, false)
	var level: SpinBox = panel._deck_box.find_child("Level0", true, false)
	_check(panel.visible and pick != null and panel._deck_box.find_child("Card%d" % (mining.deck.size() - 1), true, false) != null,
		"tuning opened in a run lists every deck slot")
	_check(not level.editable and not mining._band.visible, "an empty slot has no level and nothing is marked yet")
	var drill := Cards.ALL.map(func(card: Dictionary) -> String: return card.id).find("drill") + 1
	pick.select(drill)
	pick.item_selected.emit(drill)
	level.value = 3
	_check(mining.deck[0] == "drill" and mining.cards == {"drill": 3} and mining.get_node("%Hud").deck_view.deck[0] == "drill",
		"picking a card puts it in the slot at the chosen level at once")
	var other: OptionButton = panel._deck_box.find_child("Card1", true, false)
	_check(other.is_item_disabled(drill), "a card already in a slot cannot go in another")
	level.value = 5
	_check(mining.cards == {"drill": 5}, "changing the level changes the card's level")
	var range_index := Cards.ALL.map(func(card: Dictionary) -> String: return card.id).find("range") + 1
	other.select(range_index)
	other.item_selected.emit(range_index)
	var range_level: SpinBox = panel._deck_box.find_child("Level1", true, false)
	range_level.value = 1
	var previous_shape := mining._drill_shape
	range_level.value = 3
	_check(mining._drill_shape == Cards.range_shape({"range": 3}) and mining._drill_shape != previous_shape,
		"changing range level updates the drill path at once")
	other.select(0)
	other.item_selected.emit(0)
	mining._band.refresh()
	_check(mining._band.visible and mining._band._label.text == "カードを選んだラン", "the band says the deck was picked")
	pick.select(0)
	pick.item_selected.emit(0)
	mining._band.refresh()
	_check(mining.deck[0] == "" and mining.cards.is_empty() and mining._band.visible, "picking 空 empties the slot and the band stays")
	panel.close()
	var book := MetaProgress.book.duplicate()
	var best := MetaProgress.best_phase
	mining.ash = Gacha.cost(1)
	_pull(mining)
	_check(MetaProgress.book == book, "a card drawn in a picked run is not written to the book")
	mining.pray_window.close_results()
	mining.phase = best + 5
	mining._end(Mining.Cause.GAVE_UP)
	_check(MetaProgress.best_phase == best, "a picked run does not set the best phase")
	_check(not Audio._players.any(func(player: AudioStreamPlayer) -> bool: return player.playing and player.stream == Audio._streams[&"game_over"]),
		"the run ends without the game over sound, so the end does not come twice (0114)")
	main.queue_free()
	MetaProgress.reset_progress()


## 横に広い画面では、磁石とダイヤの雨も右側の列まで見る（#174）。
func _run_wide_screen() -> void:
	var window := get_tree().root
	var size := window.size
	window.size = Vector2i(1280, 360)
	var mining := _start({"magnet": 5})
	_check(mining._view_width() > Board.CELL * 30, "the test screen is wide")
	_wall(mining, [])
	var board: Board = mining.get_node("%Board")
	board._columns[30][2] = Rules.Block.STONE
	mining.step(Cards.magnet_interval({"magnet": 5}), Vector2.ZERO, Mining.NO_CELL)
	_check(board.block_at(Vector2i(30, 2)) == Rules.Block.EMPTY, "the magnet finds a block on the right of a wide screen")
	mining.queue_free()

	mining = _start({"rain": 1})
	_wall(mining, range(21, 40))
	board = mining.get_node("%Board")
	mining.rain_diamonds()
	var diamonds := 0
	for x in 40:
		for y in ColumnGenerator.ROWS:
			if board.block_at(Vector2i(x, y)) == Rules.Block.DIAMOND:
				diamonds += 1
	_check(diamonds == Cards.rain_count({"rain": 1}), "the diamond rain reaches the right of a wide screen")
	mining.queue_free()
	window.size = size


## 文字の4段と3つの色（0072）。各画面はテーマの型で大きさと色を決め、個別の大きさ指定を持たない。
func _run_text_tiers() -> void:
	const BODY := Color("e8e0d0")
	const NUMBER := Color("ffe27a")
	for path in ["res://scenes/main/Title.tscn", "res://scenes/main/Pray.tscn", "res://scenes/main/Zukan.tscn",
			"res://scenes/main/GameOver.tscn", "res://scenes/mining/Mining.tscn"]:
		_check(not FileAccess.get_file_as_string(path).contains("theme_override_font_sizes"), "%s has no size of its own" % path.get_file())
	var screen: GameOver = GAME_OVER.instantiate()
	add_child(screen)
	screen.show_result({"cause": Mining.Cause.COLD, "phase": 3, "total_heat": 100.0, "seconds": 30.0, "deck": [] as Array[String], "cards": {}, "ash_earned": 10})
	var heading: Label = screen.get_node("Center/Column/Heading")
	var cause: Label = screen.get_node("%CauseLabel")
	var cells := screen.get_node("%Stats").get_children()
	_check(heading.get_theme_font_size("font_size") == 32 and cause.get_theme_font_size("font_size") == 16, "the big heading is 32 and body text 16")
	_check(cause.get_theme_color("font_color").is_equal_approx(BODY) and cells[0].get_theme_color("font_color").is_equal_approx(BODY)
		and cells[1].get_theme_color("font_color").is_equal_approx(NUMBER), "names are body colour and values are the number colour")
	screen.queue_free()
	var zukan: Zukan = ZUKAN.instantiate()
	add_child(zukan)
	var note: RichTextLabel = zukan.get_node("%DetailLabel")
	_check(zukan.get_node("Margin/Column/Header/Heading").get_theme_font_size("font_size") == 24, "a screen heading is 24")
	_check(note.get_theme_font_size("normal_font_size") == 12 and is_equal_approx(note.get_theme_color("default_color").a, 0.6), "a note is 12 and faint")
	# 文の中にアイコンを入れる RichTextLabel も、本文の色は Label と同じ（0152）。
	var rich := RichTextLabel.new()
	var plain := Label.new()
	add_child(rich)
	add_child(plain)
	_check(rich.get_theme_color("default_color") == plain.get_theme_color("font_color") and plain.get_theme_color("font_color") != Color.WHITE, "rich text uses the body colour")
	_check(rich.get_theme_constant("line_separation") == plain.get_theme_constant("line_spacing"), "rich text keeps the label line spacing")
	rich.free()
	plain.free()
	zukan.queue_free()
	# カードの絵の中の文字は絵の一部なので、本文の色にしない。
	var card := CardView.new().setup(Cards.find("drill"), 1)
	add_child(card)
	_check(card.name_label.get_theme_color("font_color") == Color.WHITE, "text inside the card art stays white")
	card.free()
	var mining := _start()
	var heat: Label = mining.get_node("Ui/Hud/HeatLabel")
	_check(heat.get_theme_font_size("font_size") == 32 and heat.get_theme_color("font_color").is_equal_approx(Color("ffb040")), "the HUD heat is a 32 number")
	mining.queue_free()


## 音量（0073）。全体・BGM・効果音をバスの音量で掛け、user:// に残す。設定は「戻る」・Esc で閉じる（0078）。
func _run_volume() -> void:
	Audio.settings_path = TEST_SETTINGS_PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS_PATH))
	Audio.load_settings()
	var master := AudioServer.get_bus_index(&"Master")
	var bgm := AudioServer.get_bus_index(&"BGM")
	var se := AudioServer.get_bus_index(&"SE")
	_check(bgm > 0 and se > 0, "music and sounds have their own buses")
	_check(Audio._music_players[&"mining"].bus == &"BGM" and Audio._players[0].bus == &"SE", "music and sounds play on their buses")
	_check(Audio.volumes == Audio.DEFAULT_VOLUMES and is_zero_approx(AudioServer.get_bus_volume_db(master))
		and is_zero_approx(AudioServer.get_bus_volume_db(bgm)) and is_zero_approx(AudioServer.get_bus_volume_db(se)),
		"the defaults keep the loudness as it was")
	Audio.set_volume("bgm", 100)
	Audio.set_volume("master", 50)
	Audio.set_volume("se", 0)
	_check(is_equal_approx(AudioServer.get_bus_volume_db(bgm), linear_to_db(2.0)), "100% doubles the amplitude (about 6dB)")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(master), linear_to_db(0.5)), "the master at 50% halves the amplitude")
	_check(AudioServer.is_bus_mute(se) and not AudioServer.is_bus_mute(bgm), "0% is silent")
	Audio.set_volume("se", 120)
	_check(Audio.volumes["se"] == 100 and not AudioServer.is_bus_mute(se), "a volume stays within 0 to 100")
	Audio.save_settings()
	for key in Audio.DEFAULT_VOLUMES:
		Audio.set_volume(key, Audio.DEFAULT_VOLUMES[key])
	Audio.load_settings()
	_check(Audio.volumes == {"master": 50, "bgm": 100, "se": 100}, "saved volumes come back")
	MetaProgress.reset_progress()
	_check(Audio.volumes["master"] == 50, "starting over keeps the volumes")
	var file := FileAccess.open(TEST_SETTINGS_PATH, FileAccess.WRITE)
	file.store_string('{"bgm": 250, "se": "loud", "speed": 3}')
	file.close()
	Audio.load_settings()
	_check(Audio.volumes == {"master": 100, "bgm": 100, "se": 50}, "odd values fall back or are clamped")
	file = FileAccess.open(TEST_SETTINGS_PATH, FileAccess.WRITE)
	file.store_string("{broken")
	file.close()
	Audio.load_settings()
	_check(Audio.volumes == Audio.DEFAULT_VOLUMES, "a broken file gives the defaults")

	# 一時停止の「設定」は中身を切り替え、Esc で一時停止に戻る。P は効かない（0078）。
	var mining := _start()
	var menu: PauseMenu = mining.get_node("%PauseMenu")
	menu.open()
	menu.get_node("%SettingsButton").pressed.emit()
	var panel := menu.settings
	_check(panel.visible and not menu.get_node("%Menu").visible and get_viewport().gui_get_focus_owner() == null,
		"settings replace the pause menu without choosing a slider")
	var left := InputEventAction.new()
	left.action = "ui_left"
	left.pressed = true
	Input.parse_input_event(left)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(Audio.volumes["master"] == 100, "the keyboard does not move the sliders (0083)")
	await _press_key(KEY_P)
	_check(panel.visible, "P does nothing in the settings")
	await _press_key(KEY_ESCAPE)
	_check(not panel.visible and menu.get_node("%Menu").visible and menu.visible and get_tree().paused, "Esc goes back to the pause menu")
	menu.close()
	# ラン中は Esc だけで一時停止を開閉する。
	await _press_key(KEY_P)
	_check(not menu.visible and not get_tree().paused, "P no longer pauses")
	await _press_key(KEY_ESCAPE)
	_check(menu.visible and get_tree().paused, "Esc pauses")
	await _press_key(KEY_ESCAPE)
	_check(not menu.visible and not get_tree().paused, "Esc resumes")
	mining.queue_free()

	# タイトルは小窓で開き、Esc で閉じる。
	var title: Title = TITLE.instantiate()
	add_child(title)
	title.get_node("%SettingsButton").pressed.emit()
	_check(title.get_node("%SettingsDialog").visible and title.settings.visible and title.settings.sliders["bgm"].value == 50,
		"the title opens settings in a window")
	# マウスで溝を押して離す・ホイールを回すと、そのたびに保存する。
	var slider: HSlider = title.settings.sliders["bgm"]
	# 小窓の中を並べ終えてから位置を取る。
	await get_tree().process_frame
	# 画面の倍率に左右されないよう、キャンバスの座標で押す。
	var at := slider.get_global_transform_with_canvas() * Vector2(slider.size.x * 0.25, slider.size.y / 2.0)
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = at
		click.global_position = at
		get_viewport().push_input(click, true)
		await get_tree().process_frame
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(TEST_SETTINGS_PATH))
	_check(Audio.volumes["bgm"] < 50 and saved.bgm == float(Audio.volumes["bgm"]), "clicking the groove sets and saves the volume")
	# クリックしたあとも選択は取らないので、左右のキーで動かない（0083）。
	var clicked := Audio.volumes["bgm"]
	_check(slider.focus_mode == Control.FOCUS_NONE and get_viewport().gui_get_focus_owner() == null, "clicking a slider does not choose it")
	Input.parse_input_event(left)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(Audio.volumes["bgm"] == clicked, "the keyboard does not move a clicked slider")
	var before := Audio.volumes["bgm"]
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	wheel.position = at
	wheel.global_position = at
	get_viewport().push_input(wheel, true)
	await get_tree().process_frame
	saved = JSON.parse_string(FileAccess.get_file_as_string(TEST_SETTINGS_PATH))
	_check(Audio.volumes["bgm"] > before and saved.bgm == float(Audio.volumes["bgm"]), "the wheel changes and saves the volume")
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	Input.parse_input_event(cancel)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not title.get_node("%SettingsDialog").visible, "Esc closes the settings window")
	title.queue_free()
	for key in Audio.DEFAULT_VOLUMES:
		Audio.set_volume(key, Audio.DEFAULT_VOLUMES[key])


## 灰の数（0071）。絵と数で出し、増え減りは前の数から数える。
func _run_ash_count() -> void:
	var ash := AshCount.new().setup(50, true)
	add_child(ash)
	_check(ash.number.text == "50" and ash.icon_rect.texture == AshCount.ICON, "ash shows the icon and the number")
	ash.count_to(40)
	await get_tree().create_timer(AshCount.COUNT_SECONDS * 0.5).timeout
	var halfway := int(ash.number.text)
	_check(halfway < 50 and halfway > 40 and ash.icon_rect.scale != Vector2.ONE, "a change counts down and bounces the icon")
	await get_tree().create_timer(AshCount.COUNT_SECONDS).timeout
	_check(ash.number.text == "40" and ash.icon_rect.scale == Vector2.ONE, "the count lands on the new number")
	ash.queue_free()


## ゲームオーバーの結果は、項目名が左、値が右にそろう（0067）。
## 行は 到達フェーズ・デッキ（空き枠も）・獲得灰・集めた温度・時間。ヒントは出さない（#153）。
func _run_game_over() -> void:
	var screen: GameOver = GAME_OVER.instantiate()
	add_child(screen)
	var deck: Array[String] = ["mspd", "drill", ""]
	screen.show_result({"cause": Mining.Cause.COLD, "phase": 24, "total_heat": 1234.5, "seconds": 75.0,
		"deck": deck, "cards": {"mspd": 2, "drill": 5}, "ash_earned": 345})
	await get_tree().process_frame
	await get_tree().process_frame
	var cells := screen.get_node("%Stats").get_children()
	_check(cells.size() == 10 and cells[0].text == "到達フェーズ" and cells[1].text == "24" and cells[6].text == "集めた温度"
		and cells[7].text == "1234℃" and cells[8].text == "時間" and cells[9].text == "1:15", "the result is a table of names and values")
	_check(cells[2].text == "デッキ" and cells[3] is DeckView and cells[3].deck == deck and cells[3].levels == {"mspd": 2, "drill": 5},
		"the deck row shows the slots at the end, empty ones too")
	_check(cells[4].text == "獲得灰" and cells[5] is AshCount and cells[5].value == 345, "the ash earned in the run is in the same table")
	# デッキの枠に重ねると、その枠のカードの吹き出し（0103）。空き枠と枠の外では消す。
	var view: DeckView = cells[3]
	view.hover(view.slot_rect(1).position + Vector2(5.0, 5.0))
	var deck_tip: Array = screen.tip.get_child(0).get_children().map(func(label: Control) -> String: return label.text)
	_check(screen.tip._name.text.begins_with("SSR　") and screen.tip._name.get_theme_color("font_color") == Pray.RARITY_COLORS["SSR"], "the tip starts with the rarity and colors the whole name line by rarity")
	_check(screen.tip.visible and deck_tip == ["SSR　ドリルラッシュ Lv5", Cards.describe("drill", 5)], "a deck slot shows its card in a tip")
	view.hover(view.slot_rect(2).position + Vector2(5.0, 5.0))
	_check(not screen.tip.visible, "an empty slot shows no tip")
	view.hover(view.slot_rect(0).position + Vector2(DeckView.SLOT + 1.0, 5.0))
	_check(not screen.tip.visible and view.mouse_filter == Control.MOUSE_FILTER_PASS, "the gap between slots shows no tip")
	_check(not screen.has_node("%HintLabel"), "the game over gives no hints")
	var lefts := {}
	var rights := {}
	for i in cells.size():
		var cell: Control = cells[i]
		if i % 2 == 0:
			lefts[cell.position.x] = true
		else:
			# 値は右揃えなので、文字の右端 = 枠の右端 − 余白。枠の右端がそろっていれば桁がそろう。灰の部品は枠ごと右に寄せる。
			rights[cell.position.x + cell.size.x] = true
			if cell is Label:
				_check(cell.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT, "the value %s is right aligned" % cell.text)
	_check(lefts.size() == 1 and rights.size() == 1, "names start and values end at the same place")
	screen.show_result({"cause": Mining.Cause.GAVE_UP, "phase": 2, "total_heat": 50.0, "seconds": 40.0,
		"deck": deck, "cards": {"mspd": 2, "drill": 5}, "ash_earned": 18})
	cells = screen.get_node("%Stats").get_children()
	_check(screen.get_node("%CauseLabel").text == "あきらめた" and cells[5].value == 18, "giving up says so and still shows the ash")
	# 「もう一度」は「タイトルへ」の左に同じ幅で並ぶ（0110）。
	var retry: Button = screen.get_node("%RetryButton")
	var back: Button = screen.get_node("%BackButton")
	_check(retry.get_parent() == back.get_parent() and retry.get_index() < back.get_index() and retry.size.x == back.size.x,
		"retry sits left of the title button at the same width")
	screen.queue_free()

	# 「もう一度」を押すと、タイトルを通らずに新しいランが始まる（0110）。
	MetaProgress.intro_seen = true
	var main := Node.new()
	add_child(main)
	main.set_script(load("res://scenes/main/main.gd"))
	main._on_run_finished({"cause": Mining.Cause.COLD, "phase": 2, "total_heat": 50.0, "seconds": 40.0,
		"deck": deck, "cards": {"mspd": 2, "drill": 5}, "ash_earned": 18, "picked": false})
	var over: GameOver = main._screen
	over.get_node("%RetryButton").pressed.emit()
	_check(main._screen is Mining and main._screen.phase == 1 and main._screen.cards.is_empty(), "retry starts a new run at once")
	_check(main._screen.intro.stage == 1, "retry repeats the tutorial")
	_check(not main._screen._campfire.lit and main._screen._ember.visible, "retry starts with a fresh ember")
	main.queue_free()
	MetaProgress.reset_progress()


## ゲームオーバーの画面のリーダーボード（#154）。結果の表の右にいつも並べ、読めないときは表の代わりに知らせる。
func _run_leaderboard() -> void:
	var screen: GameOver = GAME_OVER.instantiate()
	add_child(screen)
	screen.show_result({"cause": Mining.Cause.COLD, "phase": 3, "total_heat": 100.0, "seconds": 30.0, "deck": [] as Array[String], "cards": {}, "ash_earned": 10})
	var board := screen.leaderboard
	var stats: Control = screen.get_node("%Stats")
	_check(board.get_parent() == stats.get_parent() and board.get_index() > stats.get_index(), "the leaderboard sits right of the result")
	var status: Label = board._status
	_check(status.visible and status.text == LeaderboardView.LOADING_TEXT and not board._table.visible, "the leaderboard says it is loading at first")
	var rows: Array[Dictionary] = []
	for i in 10:
		rows.append({"rank": i + 1, "name": "なまえ%d" % i, "phase": 20 - i, "temperature": 1000 - i, "seconds": 75})
	rows[0].name = "とてもながいなまえのひとですよね"
	board.show_runs(rows)
	await get_tree().process_frame
	var cells := board._table.get_children()
	_check(cells.size() == 5 * 11 and (cells[5] as Label).text == "1" and (cells[6] as Label).text == rows[0].name
		and (cells[7] as Label).text == "20" and (cells[8] as Label).text == "1000℃" and (cells[9] as Label).text == "1:15",
		"the leaderboard is a table of rank, name, phase, heat and time")
	var name_cell: Label = cells[6]
	_check(name_cell.size.x <= LeaderboardView.NAME_WIDTH + 0.5 and name_cell.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS,
		"a long name is cut to the name column")
	_check(name_cell.get_theme_font_size("font_size") == 12 and (cells[7] as Label).get_theme_font_size("font_size") == 12
		and (cells[7] as Label).get_theme_color("font_color").is_equal_approx(Color("ffe27a")), "the table is 12 and the numbers are the number colour")
	_check(not status.visible and board._table.visible, "the table replaces the loading text")
	# 画面（640×360）からはみ出さない。
	var column: Control = screen.get_node("Center/Column")
	_check(column.size.x <= 640.0 and column.size.y <= 360.0, "the game over with the leaderboard fits the screen")
	board._on_completed(HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray())
	_check(status.visible and status.text == LeaderboardView.FAILED_TEXT and not board._table.visible, "a failed load says so instead of the table")
	board._on_completed(HTTPRequest.RESULT_SUCCESS, 403, PackedStringArray(), "forbidden origin".to_utf8_buffer())
	_check(status.text == LeaderboardView.FAILED_TEXT, "a refused load says so too")
	board._on_completed(HTTPRequest.RESULT_SUCCESS, 200, PackedStringArray(), '{"runs":[]}'.to_utf8_buffer())
	_check(status.visible and status.text == LeaderboardView.EMPTY_TEXT, "an empty board says there are no records yet")
	screen.queue_free()
	await get_tree().process_frame

	# 10 位以内に入ったら名前を入れる窓を出す（#154）。
	LeaderboardEntry.send_enabled = false
	var full: Array[Dictionary] = []
	for i in 10:
		full.append({"id": i + 1, "rank": i + 1, "name": "p%d" % i, "phase": 10, "temperature": 1000 - i * 10, "seconds": 60})
	var run := {"cause": Mining.Cause.GAVE_UP, "phase": 10, "total_heat": 975.9, "seconds": 61.5, "seed": 456, "deck": [] as Array[String], "cards": {}, "ash_earned": 10, "picked": false}
	screen = GAME_OVER.instantiate()
	add_child(screen)
	screen.show_result(run)
	screen.leaderboard.show_runs(full)
	var entry := screen.entry
	_check(entry != null and entry._heading.text == "4 位に入りました！", "a top ten run opens the name entry with its rank")
	entry.name_edit.text = "   "
	entry.submit()
	_check(entry.status.visible and entry.status.text == "名前を入れてください" and entry.last_payload.is_empty(), "an empty name is not sent")
	entry.name_edit.text = " ひの "
	entry.submit()
	_check(entry.last_payload.name == "ひの" and entry.last_payload.phase == 10 and entry.last_payload.temperature == 975
		and entry.last_payload.seed == 456 and entry.last_payload.time_ms == 61500 and entry.last_payload.cause == "gave_up" and entry.last_payload.env == "local"
		and entry.submit_button.disabled, "the run is sent with the trimmed name and waits for the reply")
	entry.on_completed(HTTPRequest.RESULT_SUCCESS, 409, PackedStringArray(), '{"error":"not_personal_best"}'.to_utf8_buffer())
	_check(entry.status.text.contains("同じ名前") and not entry.submit_button.disabled and entry.submit_button.visible, "a better record under the same name asks for another name")
	entry.on_completed(HTTPRequest.RESULT_SUCCESS, 201, PackedStringArray(), '{"id":42,"rank":4,"env":"local"}'.to_utf8_buffer())
	await get_tree().process_frame
	_check(screen.entry == null and screen.leaderboard.highlight_id == 42, "a registered run closes the entry and marks its row")
	full[3] = {"id": 42, "rank": 4, "name": "ひの", "phase": 10, "temperature": 975, "seconds": 61}
	screen.leaderboard.show_runs(full)
	var mine: Label = screen.leaderboard._table.get_children()[5 * 4 + 1]
	_check(mine.text == "ひの" and mine.get_theme_color("font_color").is_equal_approx(LeaderboardView.MINE_COLOR) and screen.entry == null,
		"the own row is marked and the entry does not open again")
	screen.queue_free()
	await get_tree().process_frame

	# 先を越されたら、閉じるだけにする。
	screen = GAME_OVER.instantiate()
	add_child(screen)
	screen.show_result(run)
	screen.leaderboard.show_runs(full.slice(0, 5))
	entry = screen.entry
	entry.name_edit.text = "ひの"
	entry.submit()
	entry.on_completed(HTTPRequest.RESULT_SUCCESS, 409, PackedStringArray(), '{"error":"not_top10"}'.to_utf8_buffer())
	_check(entry.status.text.contains("先を越され") and not entry.submit_button.visible and entry.skip_button.text == "閉じる", "a run pushed out can only close")
	entry.skip_button.pressed.emit()
	await get_tree().process_frame
	_check(screen.entry == null, "closing removes the entry")
	screen.queue_free()

	# 10 位に届かない・デッキを直した・数値設定を変えたランには窓を出さない。
	for case in ["low", "picked", "tuned"]:
		screen = GAME_OVER.instantiate()
		add_child(screen)
		var r := run.duplicate()
		if case == "low":
			r.total_heat = 900.0
		if case == "picked":
			r.picked = true
		if case == "tuned":
			Tuning.capture_defaults()
			Rules.base_scroll_speed += 1.0
		screen.show_result(r)
		screen.leaderboard.show_runs(full)
		_check(screen.entry == null, "no name entry for a %s run" % case)
		if case != "low":
			_check(screen.leaderboard._note.visible and screen.leaderboard._note.text == GameOver.NOT_ELIGIBLE_TEXT, "a %s run says it cannot be registered" % case)
		if case == "tuned":
			Rules.base_scroll_speed -= 1.0
			Tuning.defaults.clear()
		screen.queue_free()
	await get_tree().process_frame
	LeaderboardEntry.send_enabled = true


## 焚き火の手応え（0076）: 着くたびの数字と音、勢いの大きさ、金・虹に入った瞬間。
func _run_fire_feel() -> void:
	Audio.play(&"feed", 1.3)
	var last: AudioStreamPlayer = Audio._players[(Audio._next_player - 1 + Audio.POOL_SIZE) % Audio.POOL_SIZE]
	_check(Audio.POOL_SIZE == 16 and is_equal_approx(last.pitch_scale, 1.3), "a sound can play higher")
	var mining := _start()
	var fire: Campfire = mining._campfire
	var board: Board = mining.get_node("%Board")
	board.setup(1)
	mining.step(0.25, Vector2.ZERO, _block_cell(board, 5))
	await get_tree().create_timer(Mining.FLY_SECONDS + 0.2).timeout
	_check(fire._material.get_shader_parameter("log_half") == 10.0, "the run logs span 10 dots on each side")
	_check(fire._material.get_shader_parameter("log_bottom") == 6.0, "the run fire is cut at the bottom of the logs under them")
	_check(mining.get_node("%HeatLabel").offset_top == 120.0, "the heat label starts at y 120")
	var top_dots: float = fire._material.get_shader_parameter("top_dots")
	_check(top_dots == (120.0 - Campfire.POP_TOP) / 2.0 and fire._material.get_shader_parameter("bottom_dots") == 2.0,
		"the run fire fits between the screen margin and the middle of the logs")
	_check(fire.pop_total > 0.0 and fire.pop.visible and fire.pop.text == "+%d℃" % roundi(fire.pop_total), "a piece that lands shows the heat it brought")
	var first := fire.pop_total
	mining._on_fed(5.0, 1.0)
	_check(fire.pop_total == first + 5.0, "pieces that keep landing add up in one number")
	fire._process(Campfire.POP_HOLD + 0.01)
	mining._on_fed(3.0, 1.0)
	_check(fire.pop_total == 3.0, "after a pause the number starts again")

	# 火の大きさ（0087）は割合と勢いへ寄せ、金・虹の帯は 0.5秒で切り替える。
	fire.ratio = 1.0
	fire.momentum = Campfire.RAINBOW_MOMENTUM
	fire._process(1.0)
	_check(is_equal_approx(fire.fire_size, Campfire.size_for(1.0, Campfire.RAINBOW_MOMENTUM)) and is_equal_approx(fire.rainbow, 1.0) and fire.gold == 0.0,
		"a blazing pace at the target grows the biggest rainbow fire")
	fire.momentum = Campfire.GOLD_MOMENTUM + 0.5
	fire._process(Campfire.TINT_SECONDS / 2.0)
	_check(is_equal_approx(fire.gold, 0.5) and is_equal_approx(fire.rainbow, 0.5), "gold and rainbow change over half a second")
	fire.momentum = 1.0
	fire._process(1.0)
	_check(is_equal_approx(fire.fire_size, Campfire.size_for(1.0, 1.0)) and fire.gold == 0.0 and fire.rainbow == 0.0,
		"a calm pace settles back to a plain campfire")
	# 着くと一瞬大きくなって 0.25秒で戻り、火花が3つはじける。
	var sparks := fire._sparks.size()
	fire.feed(1.0)
	_check(is_equal_approx(fire.shown_size(), fire.fire_size + Campfire.BUMP) and fire._sparks.size() == sparks + Campfire.FEED_SPARKS,
		"a piece that lands bumps the fire and bursts sparks")
	fire._process(Campfire.BUMP_SECONDS)
	_check(is_equal_approx(fire.shown_size(), fire.fire_size), "the bump goes back")
	# いちばん大きな炎で炎の先が画面の上に近づいても、数字は画面の中に止める。
	fire.momentum = Campfire.RAINBOW_MOMENTUM
	fire._process(1.0)
	fire.feed(1.0)
	# 置いた位置（拡大前の左上）は上の余白にそろえ、弾んで拡大した上の端もその下に収める。
	_check(is_equal_approx(fire.get_global_transform_with_canvas().origin.y + fire._pop_y, Campfire.POP_TOP)
		and (fire.pop.get_global_transform_with_canvas() * Vector2.ZERO).y >= Campfire.POP_TOP - 0.01, "the heat number stays on screen above the biggest fire")
	fire.momentum = 1.0
	fire._process(1.0)
	_check(fire._front.get_index() > fire._fire.get_index() and fire._material.shader == Campfire.SHADER,
		"the logs and sparks are drawn in front of the shader fire")

	mining._shake = 0.0
	mining._check_blaze(Campfire.GOLD_MOMENTUM + 0.1)
	_check(mining._shake == Mining.GOLD_SHAKE and fire.shown_size() > fire.fire_size, "turning gold shakes a little and flares the fire")
	mining._shake = 0.0
	mining._check_blaze(Campfire.GOLD_MOMENTUM + 0.2)
	mining._check_blaze(Mining.GOLD_REARM + 0.1)
	mining._check_blaze(Campfire.GOLD_MOMENTUM + 0.1)
	_check(mining._shake == 0.0, "wobbling around gold does not repeat the moment")
	mining._check_blaze(Mining.GOLD_REARM - 0.1)
	mining._check_blaze(Campfire.GOLD_MOMENTUM + 0.1)
	_check(mining._shake == Mining.GOLD_SHAKE, "dropping clearly below gold lets it happen again")
	mining._shake = 0.0
	mining._check_blaze(Campfire.RAINBOW_MOMENTUM + 0.1)
	_check(mining._shake == Mining.RAINBOW_SHAKE, "turning rainbow shakes harder")
	fire.fixed_size = 0.95
	fire.settle()
	fire._sparks.clear()
	fire.bump()
	var spark_y := -minf(Campfire._height(0.95), top_dots / 1.2) * 0.5
	_check(fire._sparks.size() == 3, "a bump scatters three sparks")
	for spark in fire._sparks:
		_check(is_equal_approx(spark.y, spark_y), "each spark starts halfway up the capped fire")
	# 揺れで根元が上へ動いたフレームは、コマ送りを待たずに上限を縮める。
	mining.position.y = -6.0
	fire._process(0.0)
	_check(fire._material.get_shader_parameter("top_dots") == (120.0 - 6.0 - Campfire.POP_TOP) / 2.0, "the flame limit follows the screen shake every frame")
	mining.position = Vector2.ZERO
	mining.queue_free()

	var title: Title = TITLE.instantiate()
	add_child(title)
	var title_fire: Campfire = title.get_node("Scene/Campfire")
	_check(is_equal_approx(title_fire.fire_size, TitleScene.FIRE_SIZE) and title_fire.dot == 1.0 and title_fire.rainbow == 0.0 and title_fire.gold == 0.0,
		"the title fire opens as a fixed plain campfire in 2px dots")
	var title_scene: TitleScene = title.get_node("Scene")
	title_scene.set_anchors_preset(Control.PRESET_TOP_LEFT)
	title_scene.size = Vector2(640, 360)
	title_scene._layout()
	title_fire._step()
	_check(title_fire._material.get_shader_parameter("log_half") == 20.0, "the title logs span 20 dots on each side")
	_check(title_fire._material.get_shader_parameter("log_bottom") == 12.0, "the title fire is cut at the bottom of the logs under them")
	_check(title_fire.position.y + Campfire.BASE_RECT.end.y * 2.0 == title_scene._ground_top(), "the title logs rest on the ground")
	var root_y := title_fire.get_global_transform_with_canvas().origin.y
	_check(is_equal_approx(title_fire._material.get_shader_parameter("top_dots"), (root_y - Campfire.POP_TOP) / 2.0)
		and title_fire._material.get_shader_parameter("bottom_dots") == 4.0, "the title fire accounts for its scale and dot size")
	title_fire._process(1.0)
	_check(is_equal_approx(title_fire.fire_size, TitleScene.FIRE_SIZE), "the title fire does not grow with its pace")
	# 火花は大きさ 0.35 から上がる。
	var small := Campfire.new()
	add_child(small)
	_check(small._material.get_shader_parameter("top_dots") == 1.0, "a fire at the origin has one dot of headroom")
	small.fixed_size = 0.3
	small.settle()
	for i in 60:
		small._step()
	var none := small._sparks.is_empty()
	small.fixed_size = 0.6
	small.settle()
	for i in 12:
		small._step()
	_check(none and not small._sparks.is_empty(), "sparks rise only from a fire of 0.35 and up")
	small.queue_free()
	title.queue_free()


## ルールの伝え方（0081）: 毎回のランのチュートリアル（0230）、負けた理由のヒント、ガチャを促す一文、PRAY の札。
func _run_how_to_play() -> void:
	MetaProgress.reset_progress()
	var main := Node.new()
	add_child(main)
	main.set_script(load("res://scenes/main/main.gd"))
	main._show_title()
	var speed := Rules.base_scroll_speed
	Rules.base_scroll_speed = 10.0
	main._screen.get_node("%PlayButton").pressed.emit()
	var mining: Mining = main._screen
	mining.set_process(false)
	var guide := mining.intro
	_check(Engine.time_scale == 1.0, "tutorial keeps normal game speed")
	_check(guide.stage == 1 and not mining._dark.visible, "first PLAY starts the tutorial directly")
	_check(Tutorial.TEXT[1] == "カーソルを重ねてブロックを掘ろう" and guide._targets() == [Rect2(mining._ember.position, Vector2.ONE * Board.CELL)], "digging lesson highlights the ember")
	_check(Tutorial.TEXT[2] == "掘った素材が焚き火に飛んで、温度が上がる", "heat follows the ember")
	mining.step(2.0, Vector2.ZERO, Mining.EMBER_CELL)
	var ember: Shards = mining.get_node("Ui/EmberShards").get_child(0)
	_check(guide.stage == 2 and ember.z_index > guide.z_index, "breaking the ember shows the heat lesson and lights the shards")
	ember.advance(Shards.FLY_SECONDS)
	_check(guide.stage == 2 and not mining._campfire.lit, "ember is still flying after normal flight time")
	ember.advance(Shards.FLY_SECONDS)
	_check(guide.stage == 2, "ignition keeps the heat lesson")
	var before := mining.time_left
	mining.step(0.5, Vector2.ZERO, Mining.NO_CELL)
	_check(mining.time_left == before and mining.scroll_x == 0, "tutorial freezes time and scroll")
	var cell := Mining.EMBER_CELL + Vector2i.RIGHT
	mining._board.set_block(cell, Rules.Block.STONE)
	mining._board.break_block(cell)
	var stone: Shards = mining._flying.get_child(0)
	_check(stone._flight_seconds == 2.0 * Shards.FLY_SECONDS, "tutorial doubles material flight time")
	_check(guide.stage == 2, "breaking a block does not advance the heat lesson")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = Vector2(300, 200)
	click.pressed = true
	_check(mining._intro_seconds == mining.elapsed and mining.elapsed > 0.0, "lesson time is kept apart from the run time")
	guide._input(click)
	_check(guide.stage == 3, "click advances the heat lesson")
	mining.ash = Gacha.cost(1)
	var origin := mining._player.position
	Input.action_press("move_right")
	mining._process(0.05)
	Input.action_release("move_right")
	_check(mining._player.position == origin, "reading blocks movement")
	mining.set_process(true)
	var held_w := InputEventKey.new()
	held_w.keycode = KEY_W
	held_w.physical_keycode = KEY_W
	held_w.pressed = true
	Input.parse_input_event(held_w)
	await get_tree().process_frame
	mining.set_process(false)
	_check(guide.stage == 4 and mining._player.position == origin, "W advances without moving")
	mining.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	held_w.pressed = false
	Input.parse_input_event(held_w)
	await get_tree().process_frame
	mining._pause_menu.close()
	mining.ash = 0
	await _press_key(KEY_SPACE)
	_check(guide.stage == 4 and not mining.pray_window, "Space cannot draw during movement")
	mining.step(1.0 / mining._player.speed, Vector2.RIGHT, Mining.NO_CELL)
	_check(mining._player.position != origin, "movement resumes after releasing W while unfocused")
	_check(guide.stage == 4 and not guide._show_hint(), "one pixel hides the movement hint")
	origin = mining._player.position
	var target := cell
	mining._board.place_ember(target)
	mining._board.set_block(target, Rules.Block.STONE)
	mining.step(0.0625, Vector2.RIGHT, target)
	_check(mining._player.position != origin and mining._board.progress_at(target) > 0, "can move and dig between lessons")
	mining.step(1.875, Vector2.ZERO, Mining.NO_CELL)
	_check(guide.stage == 4 and not guide._show_hint(), "no hint before two seconds")
	var row_at := mining._board.cell_of(mining._player.position) + Vector2i(2, 0)
	var row_before := []
	for i in 6:
		row_before.append(mining._board.block_at(row_at + Vector2i(i, 0)))
	mining.step(0.0625, Vector2.ZERO, Mining.NO_CELL)
	_check(guide.stage == 5 and guide._show_hint(), "block types appear after two seconds")
	_check(Tutorial.TEXT[5].split("\n")[1] == "黒い岩盤は硬く温度も上がりづらい", "explain bedrock drawbacks")
	origin = mining._player.position
	var first_cell := mining._board.cell_of(origin) + Vector2i(2, 0)
	var types := [Rules.Block.WOOD, Rules.Block.STONE, Rules.Block.COPPER, Rules.Block.GOLD, Rules.Block.DIAMOND, Rules.Block.HARD]
	var row := guide._cell_rect(first_cell).merge(guide._cell_rect(first_cell + Vector2i(5, 0)))
	_check(guide._targets() == [row] and Rect2(Vector2.ZERO, guide.size).encloses(row), "one visible highlight covers all six blocks")
	for i in types.size():
		_check(mining._board.block_at(first_cell + Vector2i(i, 0)) == types[i], "block types appear in order")
	mining.step(0.1, Vector2.RIGHT, first_cell)
	_check(mining._player.position == origin and mining._board.progress_at(first_cell) == 0, "reading blocks movement and digging")
	await _press_key(KEY_ESCAPE)
	_check(guide.stage == 6 and not get_tree().paused and mining.ash == Gacha.cost(1), "Esc advances to PRAY without pausing and covers the cost")
	for i in types.size():
		_check(mining._board.block_at(first_cell + Vector2i(i, 0)) == types[i], "the row remains after reading")
	origin = mining._player.position
	Input.action_press("move_right")
	mining._process(0.05)
	Input.action_release("move_right")
	_check(mining._player.position == origin, "movement is blocked during PRAY")
	mining.ash = 2 * Gacha.cost(1)
	mining.rng.seed = 1
	await _press_key(KEY_SPACE)
	var window := mining.pray_window
	_check(guide.stage == 7 and not guide._show_hint(), "wait for the result animation")
	await _press_key(KEY_ENTER)
	_check(window.closeup != null, "Enter skips to the new card")
	if window.closeup:
		await _press_key(KEY_SPACE)
		await _press_key(KEY_SPACE)
		_check(window.closeup.state == CardCloseup.State.CLOSING, "Space closes the new card")
		window.closeup._finish()
	window.skip_presentation()
	window._again_wait = 0.0
	await _press_key(KEY_SPACE)
	_check(mining.ash == Gacha.cost(1), "Space cannot draw again during the result lesson")
	_check(guide.stage == 8 and mining.pray_window == window and Engine.time_scale == 1.0, "the final message keeps the result open at normal game speed")
	await _press_key(KEY_ENTER)
	for i in 6:
		_check(mining._board.block_at(row_at + Vector2i(i, 0)) == row_before[i], "finishing puts the original blocks back")
	_check(not mining.intro and mining.pray_window == window and not window._closing, "Enter finishes the tutorial without closing the result")
	var normal := mining._block_shards(Rules.Block.STONE, Vector2.ZERO)
	_check(Engine.time_scale == 1.0 and normal._flight_seconds == Shards.FLY_SECONDS, "completion restores normal shard speed")
	normal.free()
	await _press_key(KEY_ENTER)
	if is_instance_valid(window) and window._closing:
		window._closing.custom_step(1.0)
	_check(not mining.pray_window, "result input returns after the final click")
	_check(not mining.intro and MetaProgress.intro_seen, "finishing saves the tutorial")
	mining.step(0.1, Vector2.ZERO, Mining.NO_CELL)
	_check(mining.time_left < mining.time_full and mining.scroll_x > 0, "the run starts after all lessons")
	main._start_run()
	_check(main._screen.intro.stage == 1, "second run starts the tutorial")
	mining = main._screen
	mining.ash = Gacha.cost(1)
	await _press_key(KEY_SPACE)
	_check(mining.intro.stage == 1 and not mining.pray_window, "Space cannot draw during digging")
	mining.intro.skip.pressed.emit()
	_check(mining._dark.visible and mining._ember.visible and mining.get_node("Ui/Ember/Hint").visible, "skip restores the ember guide before ignition")
	main._show_title()
	await get_tree().process_frame
	_check(Engine.time_scale == 1.0, "leaving the run restores normal speed")
	main._start_run()
	var reading: Mining = main._screen
	reading._ignite()
	reading.step(5.0, Vector2.ZERO, Mining.NO_CELL)
	var ended := [{}]
	reading.finished.connect(func(r: Dictionary) -> void: ended[0] = r)
	reading._end(Mining.Cause.COLD)
	_check(ended[0].seconds == 0.0, "reading time is not in the result")
	main._start_run()
	var lesson: Mining = main._screen
	lesson.set_process(false)
	lesson._ignite()
	lesson.intro.advance()
	lesson.intro.advance()
	_check(lesson.intro.stage == 3 and lesson.intro._targets().size() == 3
		and lesson.intro._note_text() == Tutorial.TEXT[3] + "\nクリックまたはキーで次へ", "エンドレスの③は残り時間も案内する")
	Tuning.capture_defaults()
	main._start_run(true)
	var racing: Mining = main._screen
	racing.set_process(false)
	_check(racing.time_attack and racing.intro != null, "time attack shows the tutorial too")
	racing._ignite()
	racing.step(5.0, Vector2.ZERO, Mining.NO_CELL)
	racing._refresh()
	_check(racing.play_seconds() == 0.0 and racing._hud.get_node("%ElapsedLabel").text == "タイム 0:00.000", "time attack clock stays still during the tutorial")
	racing.intro.advance()
	racing.intro.advance()
	_check(racing.intro.stage == 3 and racing.intro._targets().size() == 2
		and racing.intro._note_text() == "目標温度までメーターを満たすと次のフェーズへ\nクリックまたはキーで次へ", "タイムアタックの③は温度とメーターだけを案内する")
	racing.intro.skip.pressed.emit()
	racing.step(1.5, Vector2.ZERO, Mining.NO_CELL)
	var raced := [{}]
	racing.finished.connect(func(r: Dictionary) -> void: raced[0] = r)
	racing._end(Mining.Cause.COLD)
	_check(raced[0].time_attack_ms == 1500 and raced[0].seconds == 1.5, "time attack counts only after the tutorial")
	Tuning.defaults.clear()
	_check(Engine.time_scale == 1.0, "game over restores normal speed")
	main._show_title()
	main._screen.get_node("%PlayButton").pressed.emit()
	mining = main._screen
	_check(mining.intro != null, "PLAY repeats the tutorial after completion")
	MetaProgress.intro_seen = false
	mining._ignite()
	mining.set_process(false)
	guide = mining.intro
	Input.action_press("move_up")
	guide.advance()
	guide._input(click)
	guide._input(click)
	origin = mining._player.position
	mining._process(0.05)
	_check(guide.stage == 4 and mining._player.position == origin, "clicking through lessons ignores movement held since entry")
	Input.action_release("move_up")
	mining._process(0.05)
	Input.action_press("move_up")
	mining._process(0.05)
	Input.action_release("move_up")
	_check(mining._player.position != origin, "pressing again restores movement")
	mining._player.position.x = guide.size.x - Board.CELL * 0.5
	mining.step(2.0, Vector2.ZERO, Mining.NO_CELL)
	row = guide._targets()[0]
	_check(guide.stage == 5 and row.size.x == 6 * Board.CELL and row.position.y >= Mining.BOARD_TOP
		and Rect2(Vector2.ZERO, guide.size).encloses(row) and row.end.x <= mining._player.global_position.x,
		"all six blocks fit left of the player at the right edge")
	mining.intro.skip.pressed.emit()
	_check(Engine.time_scale == 1.0, "skip restores normal speed")
	mining.step(0.1, Vector2.ZERO, Mining.NO_CELL)
	_check(MetaProgress.intro_seen and not mining.intro and mining.time_left < mining.time_full and mining.scroll_x > 0, "skip saves and starts the run")
	main.queue_free()
	await get_tree().process_frame

	Rules.base_scroll_speed = speed
	# 見たかはセーブに残り、データ初期化で消える。記録のない前のセーブは、遊んだ人なら見たことにする。
	MetaProgress.reset_progress()
	_check(not MetaProgress.intro_seen, "a new save has not seen the sheet")
	MetaProgress.intro_seen = true
	MetaProgress.save_to_disk()
	MetaProgress.reset_progress()
	MetaProgress.load_from_disk()
	_check(MetaProgress.intro_seen, "seeing the sheet is saved")
	for best in [0, 2]:
		var file := FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify({"ash": 50, "best_phase": best, "cards": {}}))
		file.close()
		MetaProgress.load_from_disk()
		_check(MetaProgress.intro_seen == (best >= 1), "an old save with best phase %d counts as seen: %s" % [best, best >= 1])
	MetaProgress.reset_progress()

	# タイトル（#153）: PRAY・「引ける！」・灰はなく、最高フェーズを出す。図鑑のボタンは PLAY と同じ高さ。
	MetaProgress.best_phase = 4
	var title: Title = TITLE.instantiate()
	add_child(title)
	await get_tree().process_frame
	_check(not title.has_node("%PrayButton") and title.find_children("*", "AshCount", true, false).is_empty()
		and title.get_node("%BestLabel").text == "最高フェーズ 4", "the title has no PRAY or ash and shows the best phase")
	_check(title.get_node("%ZukanButton").global_position.y == title.get_node("%PlayButton").global_position.y,
		"the book button lines up with PLAY")
	_check(title.get_node("%VersionLabel").text == "", "the title shows no version when the build has none")
	title.queue_free()
	MetaProgress.reset_progress()

	# 版（0097）: 公開のワークフローが書いた短いハッシュを左上に出す。
	ProjectSettings.set_setting("application/config/version", "3f2a1c9")
	title = TITLE.instantiate()
	add_child(title)
	await get_tree().process_frame
	var version: Label = title.get_node("%VersionLabel")
	_check(version.text == "3f2a1c9" and version.get_global_rect().position.x < 40.0 and version.get_global_rect().position.y < 40.0,
		"the title shows the build's short hash in the top left")
	ProjectSettings.set_setting("application/config/version", null)
	title.queue_free()


## 焚き火と温度を真ん中に（0102）: 焚き火は画面の横の真ん中、温度はその下に真ん中そろえ。デッキは左上。
## 温度は増えると弾んで数え上がり、減ったらすぐ合わせる。
func _run_center_fire() -> void:
	var mining := _start()
	var hud: Hud = mining.get_node("%Hud")
	var fire: Campfire = mining.get_node("%Campfire")
	var heat: Label = mining.get_node("%HeatLabel")
	mining.step(0.01, Vector2.ZERO, Mining.NO_CELL)
	var width := mining.get_viewport_rect().size.x
	_check(fire.position.x == width / 2.0 and absf((heat.position.x + hud._goal_label.get_rect().end.x - width) / 2.0) <= 1.0 and heat.position.y == 120 and heat.get_rect().get_center().y > fire.position.y and hud._goal_label.get_theme_font_size("font_size") == 16,
		"the fire sits in the middle and the heat right under it")
	_check(hud.deck_view.position.x == Hud.DECK_X, "the deck moves to the top left")
	var ten: Array[String] = []
	ten.resize(10)
	ten.fill("")
	hud.show_deck(ten, {})
	var view := hud.deck_view
	# ホールドの枠（#195）は左端で、デッキはその右に1段6枠（0126）。デッキの右端は x 274。
	# 「+N℃」にはかからない。虹の炎（0.75）の左端は1段目の高さで x 242 あたり（Claude が画面を撮って測った）なので、6枠目には少しかかることがある。
	var right := view.position.x + view.size.x
	fire.feed(999.0)
	fire._process(0.5)
	_check(view.slot_rect(10) == Rect2(0, 0, DeckView.SLOT, DeckView.SLOT) and view.slot_rect(0).position.x == DeckView.SLOT + DeckView.HOLD_GAP
		and view.slot_rect(Hud.DECK_COLUMNS).position == Vector2(DeckView.SLOT + DeckView.HOLD_GAP, DeckView.SLOT + DeckView.LEVEL_HEIGHT + DeckView.GAP)
		and right == Hud.DECK_X + DeckView.SLOT + DeckView.HOLD_GAP + Hud.DECK_COLUMNS * (DeckView.SLOT + DeckView.GAP) - DeckView.GAP
		and right < fire.pop.get_global_rect().position.x, "the hold sits at the left, ten slots fold after six and the deck stays clear of the +N℃")
	var row := DeckView.new()
	row.show_deck(ten, {})
	_check(row.size.y == DeckView.SLOT + DeckView.LEVEL_HEIGHT, "the game over deck stays in one row")
	row.free()
	hud.show_state(50.0, 100.0, 20.0, 30.0, 1, 1.0)
	_check(hud.shown_heat == 0.0 and heat.scale.x > 1.0, "a rise bounces the heat and does not jump to the new number")
	hud._count_heat(0.05)
	var halfway := hud.shown_heat
	for i in 30:
		hud._count_heat(0.05)
	_check(halfway > 0.0 and halfway < 50.0 and hud.shown_heat == 50.0 and heat.text == "50" and hud._goal_label.text == "/ 100℃" and heat.scale == Vector2.ONE,
		"the heat counts up to the new number and stops bouncing")
	hud.show_state(5.0, 125.0, 20.0, 30.0, 2, 1.0)
	_check(hud.shown_heat == 5.0 and heat.text == "5" and hud._goal_label.text == "/ 125℃", "a drop at phase clear shows at once")
	var fx := hud._heat_fx
	hud.offset_right = 800 - width
	_check(absf((heat.position.x + hud._goal_label.get_rect().end.x) / 2 - 400) <= 1 and fx.bar_rect.get_center().x == 400, "the pair and meter center in a wide window")
	# 大きさ 0 のまま小数の位置へ揺らすと描かれなくなったので、画面と同じ大きさを持たせる。
	_check(fx.size == hud.size, "the meter layer covers the HUD so a shaken meter is still drawn")
	hud.offset_right = 640 - width
	hud.show_state(6, 100, 20, 30, 2, 1)
	var small := heat.scale.x
	var count := fx.sparks.size()
	hud._count_heat(1)
	hud.show_state(79, 100, 20, 30, 2, 1)
	var big := heat.scale.x
	_check(big > small and fx.sparks.size() > count, "larger gains bounce higher and scatter more sparks")
	hud._count_heat(1)
	_check(fx.fill == Campfire.FLAME, "79 percent is orange")
	hud.show_state(80, 100, 20, 30, 2, 1)
	hud._count_heat(1)
	_check(fx.fill == Campfire.NEAR and heat.get_theme_color("font_color") == Campfire.NEAR, "80 percent is yellow")
	hud.show_state(120, 100, 20, 30, 2, 1, 0, 2)
	big = heat.scale.x
	hud.show_state(121, 100, 20, 30, 2, 1, 0, 2)
	_check(heat.scale.x == big and fx.ghost_start == 0.8 and fx.ghost == 1, "a small gain preserves the big bounce and white interval")
	hud._count_heat(0.1)
	_check(fx.ratio == 1 and fx.hue_t > 0 and is_equal_approx(fx.stripe_hue(0), 1 - fx.hue_t), "rainbow stripes wrap negative hues and the meter caps at one")
	hud.show_state(-1, 125, 20, 30, 3, 1)
	_check(fx.ratio == 0 and fx.ghost_a == 0 and not fx.sparks.is_empty(), "a drop clears the white interval but keeps sparks")
	fire.target = 100
	fire.feed(1)
	small = fire.pop.scale.x
	fire.feed(30)
	big = fire.pop.scale.x
	_check(big > small and fire.pop.get_theme_constant("outline_size") == 6, "the outlined gain bounces higher for larger pieces")
	fire.tier = 1
	fire.feed(30)
	_check(is_equal_approx(fire.pop.scale.x - 1, (big - 1) * 1.25), "gold gain bounce")
	fire.tier = 2
	for x in [0, width]:
		fire.position.x = x
		fire.feed(30)
		var rect := fire.pop.get_global_rect()
		_check(is_equal_approx(fire.pop.scale.x - 1, (big - 1) * 1.55) and rect.position.x >= 3.99 and rect.end.x <= width - 3.99, "rainbow gain bounce stays inside both edges")
	# 炎が大きく「+N℃」が上の余白に止まっているときも、弾んだ上の端は余白より下。
	fire.position.x = width / 2.0
	fire.feed(30)
	var top: float = (fire.pop.get_global_transform_with_canvas() * Vector2.ZERO).y
	_check(fire.pop.scale.x > 1.5 and top >= Campfire.POP_TOP - 0.01, "a big gain bounce keeps the top of +N℃ at %.1f below the screen margin" % top)
	# 続けて増えても、白は満ちた所より先だけに描く。
	var fx2: Hud.HeatFx = mining._hud._heat_fx
	fx2.ratio = 0.6
	fx2.ghost_start = 0.4
	fx2.ghost = 0.7
	fx2.ghost_a = 1.0
	_check(fx2.ghost_from() == 0.6, "the white interval starts at the filled end, not at the first gain")
	fx2.ratio = 0.3
	_check(fx2.ghost_from() == 0.4, "before the fill reaches the first gain, the white starts at the first gain")
	mining.queue_free()
	_run_pray_hint()


func _run_pray_hint() -> void:
	var mining := _start()
	var hud := mining._hud
	var button := hud.pray_button
	mining.scroll_x = 20
	mining._player.position.x = 20 + 96 + Player.SIZE.x / 2
	mining.ash = Gacha.cost(1) * 2
	hud.show_ash(mining.ash)
	mining._update_pray_hint()
	_check(button.modulate.r > 1 and hud.pray_plus_button.modulate.r == 1, "only regular PRAY shines at three cells")
	mining._player.position.x += 1
	mining._update_pray_hint()
	_check(button.modulate == Color.WHITE, "one pixel farther stops the hint")
	mining._player.position.x = 20
	mining.ash = 0
	hud.show_ash(0)
	mining._update_pray_hint()
	_check(button.modulate.is_equal_approx(Color(1, 1, 1, Hud.PRAY_DIM)), "unaffordable PRAY stays dim without a hint")
	mining.ash = Gacha.cost(1) * 2
	hud.show_ash(mining.ash)
	mining._update_pray_hint()
	_check(button.modulate.r > 1, "the hint continues past the left edge")
	mining.pray()
	_check(button.modulate == Color.WHITE, "opening PRAY clears the hint immediately")
	mining._update_pray_hint()
	_check(button.modulate == Color.WHITE, "no hint during results")
	mining.pray_window.close_results()
	mining.queue_free()


## パーフェクト（0101）: 残っていた画面のブロックが全部なくなった瞬間に、金の文字・白い光・金の輪を出す。1フェーズ1回。
func _run_perfect() -> void:
	var mining := _start()
	var board: Board = mining.get_node("%Board")
	var hud: Hud = mining.get_node("%Hud")
	# 空のマスには置けないので、ブロックを戻すときは盤面を作り直す。
	var clear := func() -> void:
		for x in range(0, 40):
			for y in ColumnGenerator.ROWS:
				board.set_block(Vector2i(x, y), Rules.Block.EMPTY)
	board.setup(1)
	mining.step(0.01, Vector2.ZERO, Mining.NO_CELL)
	_check(not is_instance_valid(hud.perfect_banner), "no perfect while blocks remain")
	clear.call()
	mining.step(0.01, Vector2.ZERO, Mining.NO_CELL)
	var first := hud.perfect_banner
	_check(is_instance_valid(first) and (first.get_child(0) as Label).text == "PERFECT!" and hud.flash_rect.color.a > 0.0,
		"clearing every block on screen shows PERFECT! and flashes")
	await get_tree().process_frame
	_check(hud.flash_rect.get_global_rect() == mining.get_viewport_rect(), "the flash covers the whole screen, the board too: %s" % hud.flash_rect.get_global_rect())
	board.setup(1)
	mining.step(0.01, Vector2.ZERO, Mining.NO_CELL)
	clear.call()
	mining.step(0.01, Vector2.ZERO, Mining.NO_CELL)
	_check(hud.perfect_banner == first, "a second clear in the same phase shows nothing")
	mining.add_heat(Rules.target_heat(mining.phase))
	mining.step(0.01, Vector2.ZERO, Mining.NO_CELL)
	_check(hud.perfect_banner == first, "a screen that stays empty into the next phase is not a perfect")
	board.setup(1)
	mining.step(0.01, Vector2.ZERO, Mining.NO_CELL)
	clear.call()
	mining.step(0.01, Vector2.ZERO, Mining.NO_CELL)
	_check(is_instance_valid(hud.perfect_banner) and hud.perfect_banner != first, "the next phase can be a perfect again")
	mining.queue_free()


## 大きな文字は右の外から左の外へ流れる（0075）。PHASE は真ん中で止まって手前に、カードの発動は止まらず重なると下へずれる。
func _run_banners() -> void:
	var mining := _start()
	var hud: Hud = mining.get_node("%Hud")
	var width := hud.size.x
	hud.show_phase(2)
	var phase := hud.phase_banner
	var tween: Tween = phase.get_meta("tween")
	_check(phase.position.x >= width and (phase.get_child(0) as Label).text == "PHASE 2"
		and phase.get_child(0).get_theme_font_size("font_size") == 32, "PHASE starts outside on the right in the biggest size")
	tween.custom_step(Hud.PHASE_IN + Hud.PHASE_HOLD / 2.0)
	_check(is_equal_approx(phase.position.x + phase.size.x / 2.0, width / 2.0), "PHASE stops in the middle")
	tween.custom_step(Hud.PHASE_HOLD / 2.0 + Hud.PHASE_OUT + 0.01)
	_check(phase.is_queued_for_deletion(), "PHASE flows out to the left and goes away")

	hud.show_banner("FREEZE", "スクロール停止")
	hud.show_banner("METEOR SHOWER")
	var first := hud.card_banners[0]
	var second := hud.card_banners[1]
	_check(first.get_child_count() == 2 and first.get_child(0).get_theme_font_size("font_size") == 24
		and second.position.y == first.position.y + Hud.STACK_STEP, "a card banner that comes while another flows sits a line lower")
	hud.show_phase(3)
	_check(hud.phase_banner.z_index > first.z_index, "PHASE flows in front of the card banners")
	hud.show_banner("GOLDEN AGE", "全ブロックが10℃に！")
	_check(hud.card_banners[2].position.y == first.position.y, "the third card banner goes back to the first height")
	var card_tween: Tween = first.get_meta("tween")
	var start := first.position.x
	card_tween.custom_step(Hud.CARD_SECONDS / 4.0)
	var fast := start - first.position.x
	card_tween.custom_step(Hud.CARD_SECONDS / 4.0)
	var slow := start - fast - first.position.x
	_check(is_equal_approx(slow * 2.0, fast), "a card banner slows to half speed in the middle")
	card_tween.custom_step(Hud.CARD_SECONDS / 2.0 + 0.01)
	_check(first.is_queued_for_deletion(), "a card banner flows all the way out in the same time")
	# 1つ目が抜けて元の高さが空いたら、2段目がまだ流れていても、新しい文字は空いた元の高さに入る。
	# 抜けた文字がもう解放されていても、一覧から外れる（#126）。
	first.free()
	(hud.card_banners[2].get_meta("tween") as Tween).custom_step(Hud.CARD_SECONDS)
	hud.show_banner("FREEZE", "スクロール停止")
	_check(hud.card_banners[-1].position.y == Hud.BANNER_Y and second.position.y == Hud.BANNER_Y + Hud.STACK_STEP,
		"a new card banner takes a free height, not the one still in use")
	_check(hud.card_banners.size() == 2 and hud.card_banners.all(func(banner: Variant) -> bool: return is_instance_valid(banner)),
		"freed card banners drop out of the list")
	mining.queue_free()


## PRAY の結果の窓を開く・閉じるとき、幕と窓と曲を一緒に切り替える（#226、0144）。
func _run_pray_fade() -> void:
	Rules.pray_open_seconds = 0.3
	Rules.pray_music_fade_in_seconds = 1.0
	Rules.pray_close_seconds = 0.2
	Audio.set_process(false)
	var mining := _start()
	mining.ash = 100
	Audio.step(Rules.music_fade_seconds)
	var state := Audio.rng.state
	mining.pray()
	var window := mining.pray_window
	var dim: ColorRect = window.get_node("ResultLayer/Dim")
	var tile: CardView = window.get_node("%Results").find_children("*", "CardView", true, false)[0]
	_check(is_zero_approx(dim.color.a) and window.is_presenting(), "PRAY opens from transparent")
	window._opening.custom_step(0.15)
	_check(is_equal_approx(dim.color.a, 0.46) and is_zero_approx(tile.modulate.a) and window._presenting.is_empty() and window._window_ash._tween == null,
		"the card and the ash count wait for the curtain")
	window._opening.custom_step(0.15)
	_check(is_equal_approx(dim.color.a, 0.92), "the curtain reaches its full opacity")
	var song := Audio.music
	var player: AudioStreamPlayer = Audio._music_players[song]
	Audio.step(0.3)
	_check(Audio.music_level(&"mining") == 0.0 and Audio.music_playing(&"mining"), "the run keeps playing silently")
	Audio.step(0.2)
	_check(is_equal_approx(player.volume_db, Audio.gain_db(song) - 20.0), "PRAY fades linearly in dB")
	Audio.step(0.5)
	_check(is_equal_approx(player.volume_db, Audio.gain_db(song)), "PRAY reaches full volume")
	window.close_results()
	_check(get_tree().paused and mining.pray_window == window, "the run waits for the closing fade")
	var ash := mining.ash
	window.get_node("%AgainButton").pressed.emit()
	_check(mining.ash == ash and window._drag_from(window.slot_center(0) - window.deck_view.global_position, window.deck_view) == null,
		"closing blocks another draw and dragging")
	Audio.step(0.2)
	_check(not player.playing and is_equal_approx(Audio._music_players[&"mining"].volume_db, Audio.gain_db(&"mining")),
		"closing restores the run song without pause attenuation")
	window._closing.custom_step(0.2)
	_check(not get_tree().paused and not mining.pray_window and mining.get_node("%Hud").deck_view._glow[0] > 0.0,
		"the run resumes and the slot glows after the fade")
	_check(not Audio._pray_window, "a pause right after closing dims the music again")
	Audio.set_rainbow(true, 0.01)
	Audio.step(Rules.music_fade_seconds * 0.5)
	_check(is_equal_approx(Audio.music_level(&"miningdopa"), 0.5), "rainbow still uses the normal fade")
	Audio.rng.state = state
	mining.seen.clear()
	_pull(mining)
	window = mining.pray_window
	_check(Audio.music == song and player.playing and player.get_playback_position() < 0.1, "the next draw restarts the song")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	window._input(click)
	_check(is_equal_approx(window.get_node("ResultLayer/Dim").color.a, 0.92) and not window.is_presenting() and window.closeup != null
		and window._back == null and not window._charge_player.playing,
		"click skips opening and cards but keeps the first closeup")
	window.close_results()
	window._closing.custom_step(0.2)
	Audio.step(0.2)
	_pull(mining)
	window = mining.pray_window
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	window._unhandled_input(escape)
	_check(window._closing != null and not window.closeup, "Escape during opening starts closing without a closeup")
	window._closing.custom_step(0.2)
	Audio.step(0.2)
	# 開き切ってからカードが飛び、飛んでいる途中に閉じると飛ぶのを止めて消す（0141・0144）。
	_pull(mining)
	window = mining.pray_window
	window._opening.custom_step(0.15)
	_check(window._flying == null and window._wait_tween == null and not window._charge_player.playing,
		"the card waits to charge and fly until the window opens")
	window._opening.custom_step(0.15)
	# 弾み・待ち（大写しがあれば閉じる）を進め、飛び始めるところまで行く。
	for step in 7:
		if window._flying:
			break
		if window.closeup:
			window.closeup._show_text()
			window.closeup.close()
		for tween in window._presenting.duplicate():
			tween.custom_step(1.0)
		if window._wait_tween:
			window._wait_tween.custom_step(0.51)
	_check(window._flying != null, "the card flies after the window opens")
	window.close_results()
	_check(window._flying == null and window._closing != null, "closing stops the flying card before the fade")
	window._closing.custom_step(0.2)
	Audio.step(0.2)
	# 閉じる秒数が 0 でも、ガチャの曲は次の step で消えて止まる（次に開くと頭から鳴る）。
	Rules.pray_close_seconds = 0.0
	_pull(mining)
	window = mining.pray_window
	song = Audio.music
	window.close_results()
	Audio.step(0.02)
	_check(not Audio._music_players[song].playing, "a zero-second close still stops the PRAY song")
	mining.queue_free()
	Audio.set_process(true)
	Rules.pray_open_seconds = 0.0
	Rules.pray_music_fade_in_seconds = 0.0
	Rules.pray_close_seconds = 0.0


## 引いたカードが枠にぶつかるまでと、飛ばしたときの見せ方（0141）。
func _run_flight() -> void:
	var pray: Pray = PRAY.instantiate()
	add_child(pray)
	var draws: Array[Dictionary] = [{"id": "mspd", "rarity": "N", "level": 3, "new": false}]
	var start := func() -> void:
		pray.show_run_results({"draws": draws}, 5, 0, 0, 2)
		pray.show_deck(["mspd", "move"], {"mspd": 3, "move": 1}, "", "", 1, 1)
	var charge := Audio._streams[&"pray_charge"]
	# 実時間で音が先に終わらないよう、溜めの終了を Tween の進みだけで確かめる。
	var sound := charge.duplicate() as AudioStreamWAV
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.loop_end = roundi(sound.get_length() * sound.mix_rate)
	Audio._streams[&"pray_charge"] = sound
	start.call()
	_check(pray._charge_player.playing and pray._charge_player.stream == sound
		and pray._charge_player.pitch_scale == 1.0 and pray._charge_player.bus == &"SE", "the back plays pray_charge on SE")
	var face: CardView = pray.get_node("%Results").find_children("*", "CardView", true, false)[0]
	pray._wait_tween.custom_step(0.39)
	_check(not face.visible and absf(pray._back.position.x) > 0 and pray._back.scale == Vector2.ONE, "only the shaking back shows before 0.4s")
	pray._wait_tween.custom_step(0.011)
	_check(pray._back.position.x == 0 and not pray._charge_player.playing, "the charge ends centered and silent")
	await get_tree().process_frame
	await get_tree().process_frame
	pray._wait_tween.custom_step(0.11)
	var before := Audio._next_player
	pray._presenting.back().custom_step(0.16)
	pray._wait_tween.custom_step(0.16)
	var zoom := pray.closeup
	_check(zoom != null and not zoom.stamp.visible and Audio._next_player == before, "repeat close-up omits NEW and its sound")
	_check(zoom._text.get_child(2).text == "Lv2→Lv3" and pray.deck_view.levels.mspd == 2, "close-up shows the upgrade before impact")
	_check(pray.get_node("%Slots").modulate.r < 1 and pray.deck_view.get_mouse_filter_with_override() == Control.MOUSE_FILTER_IGNORE
		and pray._drag_from(pray.deck_view.slot_rect(0).get_center(), pray.deck_view) == null, "dark zones ignore the mouse")
	zoom._intro.custom_step(0.71)
	zoom._auto.custom_step(0.99)
	_check(not pray._flying and zoom._holder.scale == Vector2.ONE * 2, "the explanation stays for a second")
	zoom._auto.custom_step(0.02)
	zoom._flight.custom_step(0.2)
	_check(pray._flying == zoom.card and zoom._holder.scale.x > 1 and zoom._holder.scale.x < 2, "the close-up shrinks in flight")
	var original := Audio._streams[&"card_select"]
	Audio._streams[&"card_select"] = Audio._streams[&"feed"]
	zoom._flight.custom_step(0.21)
	_check(_last_player().stream == Audio._streams[&"feed"] and is_equal_approx(_last_player().pitch_scale, 1.3), "impact raises card_select pitch")
	Audio._streams[&"card_select"] = original
	_check(not face.visible and not pray.is_presenting() and pray.deck_view.levels.mspd == 3 and pray.get_node("%Slots").modulate == Color.WHITE
		and pray._change.text == "Lv2→Lv3" and pray.deck_view._glow[0] > 0 and pray.deck_view.bounce_scale > 1, "impact restores zones and updates the slot")
	var many: Array[String] = ["mspd"]
	for i in 19:
		many.append("")
	pray.show_deck(many, {"mspd": 3}, "", "", 1, 1)
	await get_tree().process_frame
	pray._process(0.0)
	var card_rect: Rect2 = pray._target_rect(pray._changed_slot)
	var label_rect := Rect2(pray._change.position, pray._change.size * pray._change.scale)
	_check(pray._change != null and pray._change.scale.x < 1 and card_rect.grow(0.5).encloses(label_rect),
		"the level change shrinks with a shrunken card and stays inside it: %s in %s" % [label_rect, card_rect])
	pray.deny_again()
	pray.refuse_swap()
	_check(pray._change != null, "refused actions preserve the change")
	pray.show_deck(["move", "mspd"], {"mspd": 3, "move": 1}, "", "", 1, 1)
	_check(pray._change == null, "moving the upgraded card clears the change")
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	var enter := InputEventKey.new()
	enter.keycode = KEY_ENTER
	enter.pressed = true
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	for event in [click, enter, space]:
		start.call()
		_check(not pray._change and pray.deck_view._glow[0] == 0 and pray.deck_view.bounce_scale == 1, "redrawing clears impact")
		var back := pray._back
		if event != click:
			pray._wait_tween.custom_step(0.41)
			pray._wait_tween.custom_step(0.05)
			_check(back.scale.x > 0 and back.scale.x < 1, "the back folds horizontally")
		if event == space:
			pray._wait_tween.custom_step(0.06)
			pray._presenting.back().custom_step(0.075)
		var skipped: CardView = pray.get_node("%Results").find_children("*", "CardView", true, false)[-1]
		_check(not skipped.is_queued_for_deletion() and (skipped.visible if event == space else back.visible),
			"the new tile is showing before the skip")
		if event == space:
			_check(is_equal_approx(skipped.scale.x, 0.5) and not back.visible, "the face opens horizontally")
		pray._input(event)
		_check(not back.visible and not pray._charge_player.playing and pray._effects.is_empty(), "skip clears back, sound and effects")
		_check(not is_instance_valid(skipped) or not skipped.visible, "skipping removes the tile at once")
		_check(not pray.is_presenting() and pray._change.text == "Lv2→Lv3" and pray.deck_view.levels.mspd == 3
			and pray.deck_view.bounce_scale > 1 and pray.deck_view._glow[0] > 0, "skipping lands immediately")
	pray.close_results()
	_check(not pray._change, "closing clears the change")
	for ok in [true, false]:
		start.call()
		var at := Audio._next_player
		if ok:
			pray.get_node("%OkButton").pressed.emit()
		else:
			var esc := InputEventAction.new()
			esc.action = "ui_cancel"
			esc.pressed = true
			pray._unhandled_input(esc)
		_check(not pray._back and not pray._charge_player.playing and not pray.is_presenting(), "closing cancels the charge")
		_check(pray.deck_view._glow[0] == 0 and (Audio._next_player == at or Audio._players[at].stream != original), "closing before impact suppresses feedback")
	# 溜めの途中と、裏をつぶしている途中に次を引いたら、前の裏・音・光・表を残さない。
	for steps: Array in [[0.2], [0.41, 0.05]]:
		start.call()
		var replaced := pray._back
		for step: float in steps:
			pray._wait_tween.custom_step(step)
		var at := Audio._next_player
		start.call()
		var fresh := pray._back
		await get_tree().process_frame
		_check(fresh != replaced and (not is_instance_valid(replaced) or not replaced.visible) and fresh.visible and pray._back == fresh
			and pray._charge_player.playing, "drawing again at once leaves only the new back")
		var faces := pray.get_node("%Results").find_children("*", "CardView", true, false)
		_check(faces.all(func(face: CardView) -> bool: return not face.visible) and pray._effects.is_empty() and Audio._next_player == at,
			"the replaced draw shows no face, light or rarity sound")
	draws[0].rarity = "SSR"
	draws[0].new = true
	start.call()
	var old_back := pray._back
	_check(pray._effects.is_empty(), "SSR gives no hint during charge")
	pray._wait_tween.custom_step(0.41)
	pray._wait_tween.custom_step(0.44)
	_check(pray._effects.size() == 1 and old_back.scale == Vector2.ONE, "SSR glows on the back after charge")
	pray._wait_tween.custom_step(0.011)
	pray._wait_tween.custom_step(0.11)
	_check(not pray._back and pray._effects.size() == 3 and _last_player().stream == Audio._streams[&"rarity_SSR"],
		"SSR sound and burst start at the face swap")
	pray._wait_tween.custom_step(0.54)
	_check(not pray.closeup, "SSR waits for the burst")
	pray._wait_tween.custom_step(0.011)
	_check(pray.closeup != null, "SSR discovery follows the burst")
	_check(not old_back.get_parent().has_node("RepeatNote"), "discovery has no repeat note")
	pray.closeup._finish()
	pray.show_run_results({"draws": draws}, 5, 0, 0, 2, true)
	pray.show_deck(["mspd"], {"mspd": 3}, "", "", 1, 1)
	pray._wait_tween.custom_step(0.19)
	_check(not old_back.visible and pray._effects.is_empty() and pray._charge_player.pitch_scale == 2.0,
		"again clears old effects and doubles charge pitch")
	pray._wait_tween.custom_step(0.011)
	_check(pray._effects.size() == 1 and not pray._charge_player.playing, "again glows after 0.2s")
	pray.skip_presentation()
	_check(pray.closeup != null and not pray._back and pray._effects.is_empty(), "skipping keeps discovery alone")
	pray.closeup._finish()
	_check(pray._change != null, "skipped discovery lands after close-up")
	draws[0].rarity = "N"
	draws[0].level = 1
	for slot in [0, 2]:
		draws[0].new = slot == 0
		pray.show_run_results({"draws": draws}, 5, 0, slot, 0)
		pray.show_deck(["mspd" if slot == 0 else "move"], {"mspd": 1, "move": 1}, "", "mspd" if slot == 2 else "", 1, 1)
		if slot == 0:
			pray._input(click)
			_check(pray.closeup.stamp.visible and _last_player().stream == Audio._streams[&"new_card"], "first skip keeps NEW and its sound")
			pray._input(enter)
			_check(pray.closeup.state == CardCloseup.State.READY, "second skip shows the explanation")
			pray._input(click)
		else:
			for step in [0.41, 0.11, 0.16]:
				pray._wait_tween.custom_step(step)
			pray.closeup._intro.custom_step(0.71)
			pray.closeup._auto.custom_step(1.01)
		pray._input(space)
		_check(pray._flying != null and pray._id_at(slot) == "", "flight ignores skip and keeps the slot empty")
		pray.closeup._flight.custom_step(0.41)
		_check(pray._id_at(slot) == "mspd" and not pray._change, "new and discarded cards land without a level change")
	for cancel in ["again", "close", "skip"]:
		start.call()
		for step in [0.41, 0.11, 0.16]:
			pray._wait_tween.custom_step(step)
		pray.closeup._intro.custom_step(0.71)
		var old := pray.closeup
		if cancel == "skip":
			pray._input(space)
			_check(not pray.closeup and pray._change != null, "one press lands a repeat during its explanation")
		else:
			if cancel == "again":
				start.call()
			else:
				pray.close_results()
			_check(not old._auto.is_valid(), "cancel stops the automatic advance")
			_check(not pray.closeup and not pray._change and pray.deck_view._glow[0] == 0, "cancelled wait cannot land")
	# 飛んでいる途中に「もう一度」: 古い1枚は着かず、光も「Lv2→Lv3」も出ない。
	start.call()
	for step in [0.41, 0.11, 0.16]:
		pray._wait_tween.custom_step(step)
	pray.closeup._intro.custom_step(0.71)
	pray.closeup._auto.custom_step(1.01)
	var flying := pray.closeup
	flying._flight.custom_step(0.2)
	_check(pray._flying != null, "the repeat is in flight before drawing again")
	start.call()
	if flying._flight.is_valid():
		flying._flight.custom_step(0.3)
	_check(not pray._change and pray.deck_view._glow[0] == 0 and pray.deck_view.bounce_scale == 1.0,
		"drawing again during the flight cancels the old landing")
	var six: Array[String] = ["move", "", "", "", "", "phoenix"]
	draws[0] = {"id": "phoenix", "rarity": "SSR", "level": 3, "new": false}
	for slot in [5, 6]:
		six[5] = "phoenix" if slot == 5 else ""
		pray.show_run_results({"draws": draws}, 5, 0, slot, 2)
		pray.show_deck(six, {"phoenix": 3}, "phoenix" if slot == 6 else "", "", 1, 1)
		for step in [0.41, 0.46, 0.11, 0.56]:
			pray._wait_tween.custom_step(step)
		_check(pray.closeup._text.get_child(2).text == "×2→×3", "phoenix close-up shows uses")
		pray.closeup._intro.custom_step(0.71)
		pray.closeup._auto.custom_step(1.01)
		pray.closeup._flight.custom_step(0.41)
		_check(pray._id_at(slot) == "phoenix" and pray._change.text == "×2→×3" and pray._view_of(slot).bounce_scale > 1, "phoenix lands in row two or hold")
	for tween in pray._presenting:
		if tween.is_valid():
			tween.custom_step(1.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var zone := pray.deck_view
	_check(pray.hold_view.get_global_rect().end.x <= zone.global_position.x and zone.get_global_rect().end.x <= pray.discard_view.global_position.x
		and pray.hold_view.panel_color.b > pray.hold_view.panel_color.r and zone.panel_color.g > zone.panel_color.b
		and pray.discard_view.panel_color.r > pray.discard_view.panel_color.g, "blue, gold and red zones do not overlap")
	_check(zone.slot_rect(5).position.x == zone.slot_rect(0).position.x and zone.slot_rect(5).position.y >= zone.slot_rect(0).end.y, "sixth slot starts row two")
	_check(pray.get_node("%InfoEffect").text == "カードはドラッグで動かせる", "idle drag hint")
	var moves := []
	pray.moved.connect(func(a: int, b: int) -> void: moves.append([a, b]))
	await _mouse_drag(pray.slot_center(0), pray.slot_center(5))
	_check(moves == [[0, 5]], "drag into row two")
	for side: PrayZone in [pray.hold_view, pray.discard_view]:
		_check(pray._drag_from(Vector2.ONE, side) == null and pray._can_drop(Vector2.ONE, {"slot": 0}, side), "side panels accept drops but only cards start drags")
	var ten: Array[String] = ["move", "", "", "", "", "", "", "", "", "phoenix"]
	pray.size = Vector2(640, 360)
	_check(_chip_button_matches(pray.get_node("%AgainButton"), "もう一度", "Space")
		and _chip_button_matches(pray.get_node("%OkButton"), "OK", "Enter"), "result button labels and keys")
	pray.pray_plus = true
	var open_seconds := Rules.pray_open_seconds
	Rules.pray_open_seconds = 0
	pray.open()
	Rules.pray_open_seconds = open_seconds
	pray._window_ash.show_value(210)
	pray.show_deck(ten, {"phoenix": 3}, "", "", 1, 1)
	var band: Label = pray.get_node("%InfoEffect")
	var bottom: Control = pray.get_node("%Bottom")
	var idle_rects := []
	for state in ["idle", "hold", "refuse"]:
		if state == "hold":
			pray._hover_slot(10)
		elif state == "refuse":
			pray.show_deck(ten, {"phoenix": 3}, "", "", 0, 0)
			pray.refuse_swap()
		await get_tree().process_frame
		await get_tree().process_frame
		var screen := pray.get_global_rect()
		_check(screen.size == Vector2(640, 360) and pray.get_node("%ResultLayer").size == screen.size, "pray layout at 640×360")
		var rects := [pray.hold_view.get_global_rect(), zone.get_global_rect(), pray.discard_view.get_global_rect()]
		if state == "idle":
			idle_rects = rects
			_check(band.text == "カードはドラッグで動かせる", "idle drag hint")
		else:
			var warning := "このフェーズはもう入れ替えた。" if state == "refuse" else ""
			_check(band.text == "ホールド：" + warning + "デッキに入れずに1枚取っておける。デッキのカードとの入れ替えは1フェーズに%d回" % Rules.hold_swaps, state + " explanation")
		_check(rects == idle_rects, state + " keeps all zones fixed")
		for rect: Rect2 in rects:
			_check(screen.encloses(rect) and rect.end.y <= bottom.global_position.y, state + " zones above bar")
		for i in ten.size():
			var slot := zone.slot_rect(i)
			_check(Rect2(Vector2.ZERO, zone.size).encloses(slot) and slot.size == Vector2(80, 136) and slot.end.y <= zone.size.y - 2,
				"ten full-size slots fit above the hold explanation")
		_check(screen.encloses(bottom.get_global_rect()) and bottom.size.y == 52 and band.get_line_count() <= 2
			and band.get_visible_line_count() == band.get_line_count(), "ash, hint and buttons fit below the zones")
	pray.close_results()
	Audio._streams[&"pray_charge"] = charge
	pray.queue_free()


func _run_pray_plus() -> void:
	var mining := _start()
	var hud: Hud = mining.get_node("%Hud")
	var button := hud.pray_plus_button
	for card in Cards.ALL:
		mining.seen[card.id] = true
	mining.ash = 99
	mining.apply_tuning()
	_check(not button.visible, "99 ash keeps PRAY+ hidden")
	mining.ash = 100
	mining.apply_tuning()
	_check(button.visible and button.scale == Vector2.ONE * 0.3 and _last_player().stream == Audio._streams[&"rarity_SR"], "100 ash announces PRAY+")
	mining.ash = 99
	mining.apply_tuning()
	button.pressed.emit()
	_check(button.visible and is_equal_approx(button.modulate.a, Hud.PRAY_DIM) and hud._deny_tween.is_running()
		and mining.ash == 99 and not mining.pray_window, "PRAY+ stays dim and shakes without spending")
	var at := Audio._next_player
	mining.ash = 310
	mining.apply_tuning()
	_check(at == Audio._next_player, "crossing the price again is silent")
	button.pressed.emit()
	var window := mining.pray_window
	var again: Button = window.get_node("%AgainButton")
	_check(mining.ash == 210 and Cards.find(mining.deck[0]).rarity in ["SR", "SSR"] and _chip_button_matches(again, "もう一度+", "Space"), "PRAY+ spends 100 for SR or better")
	window.skip_presentation()
	again.pressed.emit()
	_check(mining.ash == 110, "the button repeats PRAY+")
	window.skip_presentation()
	await _press_key(KEY_SPACE)
	_check(mining.ash == 110, "Space waits after PRAY+")
	await get_tree().create_timer(Rules.pray_again_seconds + 0.05).timeout
	await _press_key(KEY_SPACE)
	_check(mining.ash == 10 and is_equal_approx(again.modulate.a, Hud.PRAY_DIM), "Space repeats PRAY+ and dims the button")
	window.skip_presentation()
	again.pressed.emit()
	_check(mining.ash == 10 and mining._pulls == 3 and window._deny_tween.is_running(), "another PRAY+ is refused")
	window.close_results()
	mining.pray_plus()
	mining.pray()
	_check(not mining.pray_window and mining.ash == 10, "both draws wait after PRAY+")
	mining._pray_lock = 0.0
	await _press_key(KEY_SPACE)
	_check(mining.ash == 5 and not mining.pray_window.pray_plus, "Space opens ordinary PRAY after closing PRAY+")
	mining.pray_window.skip_presentation()
	mining.pray_window.get_node("%AgainButton").pressed.emit()
	_check(mining.ash == 0, "ordinary repeats still cost five")
	mining.pray_window.close_results()
	mining.queue_free()

	mining = _start()
	hud = mining.get_node("%Hud")
	mining.ash = 50
	Rules.pray_plus_cost = 50
	mining.apply_tuning()
	_check(hud.pray_plus_button.visible and hud._plus_price.value == 50 and _last_player().stream == Audio._streams[&"rarity_SR"], "a new run announces the tuned price")
	Rules.pray_plus_cost = 100
	mining.queue_free()


## ラン中の PRAY（#149）: ランの灰で1回引き、結果の窓を閉じるまでゲームを止める。
func _run_run_pray() -> void:
	Rules.base_scroll_speed = 24.0
	# どのカードも持っている状態で引き、初めてのカードの大写し（閉じるまで Esc が効かない）を出さない。
	var given := {}
	for card in Cards.ALL:
		given[card.id] = 1
	var mining := _start(given)
	# 持たせたカードは 0.5秒後に発動する（0160）。ここでは閉じたあとにスクロールが進むのを見るので、氷結などは待ちを丸ごと待たせる。
	mining._freeze_wait = Cards.freeze_interval(given)
	mining._meteor_wait = Cards.meteor_interval(given)
	mining._golden_wait = Cards.golden_interval(given)
	mining._magnet_wait = Cards.magnet_interval(given)
	var hud: Hud = mining.get_node("%Hud")
	_check(mining.ash == Rules.run_start_ash and hud.pray_ash.value == Rules.run_start_ash, "a run starts with its own ash on the PRAY button")
	# Space でも引けることを、ボタンの中の1段目にキーの札で示す（0149）。
	await get_tree().process_frame
	_check(hud.pray_key is KeyChip and _keys(hud.pause_button).is_empty(), "Space has a chip and II has none")
	var key_rect := hud.pray_key.get_global_rect()
	_check(hud.pray_button.get_global_rect().encloses(key_rect) and key_rect.position.y < hud._pray_price.get_global_rect().position.y
		and (hud.pray_key.get_child(0) as Label).text == "Space", "the PRAY button shows the Space key tag above the price")
	# 灰の絵は弾んで大きくなってもボタンの枠の中に収まる。赤い帯でボタンが 40px に縮んだときも（#276）。
	var plus_shown := hud.pray_plus_button.visible
	hud.pray_plus_button.show()
	for band in [false, true]:
		hud.shift_for_band(band)
		await get_tree().process_frame
		for pair in [[hud.pray_button, hud.pray_ash], [hud.pray_plus_button, hud._plus_price]]:
			var icon: TextureRect = pair[1].icon_rect
			var bounced := icon.size * AshCount.BOUNCE
			var grown := Rect2(icon.get_global_rect().get_center() - bounced / 2.0, bounced)
			_check(pair[0].get_global_rect().encloses(grown), "the bouncing ash icon stays inside the PRAY button (band %s)" % band)
	hud.shift_for_band(false)
	hud.pray_plus_button.visible = plus_shown
	mining.step(4.0, Vector2.ZERO, Mining.NO_CELL)
	var ash := Rules.run_start_ash + Rules.clear_ash(mining.time_left, 1, Cards.ash_multiplier(given))
	mining.add_heat(Rules.target_heat(1))
	_check(mining.ash == ash and hud.pray_ash.value == ash and mining.ash_earned == ash, "clearing a phase gives ash for the seconds left and the phase")
	mining.ash = Gacha.cost(1) - 1
	mining.pray()
	_check(not is_instance_valid(mining.pray_window) and mining.ash == Gacha.cost(1) - 1 and not get_tree().paused,
		"without enough ash PRAY says no")
	mining.ash = Gacha.cost(1)
	# 大写しを出さないよう、どのカードも見つけたことにしておく。
	for card in Cards.ALL:
		mining.seen[card.id] = true
	# 延長を引くと、閉じたときに秒数が足されて下の「the run moves on」が落ちる。延長を引かない種にする（#265）。
	mining.rng.seed = 1
	await _press_key(KEY_SPACE)
	_check(is_instance_valid(mining.pray_window) and get_tree().paused, "Space pulls a card and stops the game")
	var levels := func(cards: Dictionary) -> int: return cards.values().reduce(func(sum: int, level: int) -> int: return sum + level, 0)
	_check(mining.ash == 0 and levels.call(mining.cards) == levels.call(given) + 1 and given.values().all(func(level: int) -> bool: return level == 1),
		"the card works in this run without touching the cards passed in")
	_check(mining.ash_earned == ash, "spending ash on PRAY leaves the ash earned for the game over")
	_check(mining.pray_window.get_node("%ResultLayer").visible, "the result window shows over the board")
	_check(Audio.music in Audio.PRAY_MUSIC, "the pray music plays while the result is open")
	mining.set_process(true)
	var time_left := mining.time_left
	var scroll := mining.scroll_x
	await get_tree().create_timer(0.3).timeout
	_check(mining.time_left == time_left and mining.scroll_x == scroll, "the timer and the scroll wait while the result is open")
	await _press_key(KEY_ESCAPE)
	_check(not is_instance_valid(mining.pray_window) and not get_tree().paused and not mining.get_node("%PauseMenu").visible,
		"Esc closes the result and goes back to the run")
	_check(Audio.music == &"mining" and Audio.music_playing(&"mining"), "the mining music comes back")
	mining.ash = Gacha.cost(1) * 3
	mining.pray()
	_check(not is_instance_valid(mining.pray_window) and mining.ash == Gacha.cost(1) * 3 and not get_tree().paused,
		"PRAY waits a moment after the result closes (#133)")
	await get_tree().create_timer(0.2).timeout
	_check(mining.time_left < time_left and mining.scroll_x > scroll, "the run moves on after the result closes")
	await get_tree().create_timer(Mining.PRAY_AGAIN_SECONDS).timeout
	mining._streak = 3.0
	mining.pray()
	_check(mining._streak == 0.0, "opening PRAY resets streak")
	_check(is_instance_valid(mining.pray_window) and mining.ash == Gacha.cost(1) * 2, "PRAY works again after the moment")
	mining.pray_window.skip_presentation()
	var window := mining.pray_window
	# 出し終えてしばらく（Rules.pray_again_seconds）は、連打の Space でもう一度を引かない（0112、0147）。
	await _press_key(KEY_SPACE)
	_check(mining.pray_window == window and mining.ash == Gacha.cost(1) * 2, "Space right after the result shows does not pull again")
	await get_tree().create_timer(Rules.pray_again_seconds + 0.05).timeout
	# 押しっぱなしのキーの繰り返しは、待ちが明けても引かない（0147）。
	var held := InputEventKey.new()
	held.keycode = KEY_SPACE
	held.physical_keycode = KEY_SPACE
	held.pressed = true
	held.echo = true
	Input.parse_input_event(held)
	await get_tree().process_frame
	held = held.duplicate()
	held.pressed = false
	held.echo = false
	Input.parse_input_event(held)
	await get_tree().process_frame
	_check(mining.pray_window == window and mining.ash == Gacha.cost(1) * 2, "holding Space down does not pull again")
	var music := Audio.music
	await _press_key(KEY_SPACE)
	_check(mining.pray_window == window and get_tree().paused and mining.ash == Gacha.cost(1) and Audio.music == music,
		"Space on a shown result pulls once more in the same window")
	_check(window._charge_player.pitch_scale == 2.0, "Mining marks the repeat draw")
	window.skip_presentation()
	var at := Audio._next_player
	await _press_key(KEY_ENTER)
	_check(not is_instance_valid(mining.pray_window) and not get_tree().paused and mining.ash == Gacha.cost(1),
		"Enter closes a shown result without pulling again")
	# 閉じたあとはランが動き、ほかの音も鳴るので、押した音の数だけを数える。
	var presses := 0
	var i := at
	while i != Audio._next_player:
		presses += int(Audio._players[i].stream == Audio._streams[&"menu_select"])
		i = (i + 1) % Audio.POOL_SIZE
	_check(presses == 1, "closing the result with Enter plays the press sound once (%d)" % presses)
	# PRAY ボタンの押した音は Mining が鳴らす（0099）: 灰が足りなければ低い断る音だけ、引けたら押した音。
	await get_tree().create_timer(Mining.PRAY_AGAIN_SECONDS).timeout
	mining.ash = Gacha.cost(1) - 1
	at = Audio._next_player
	hud.pray_button.pressed.emit()
	_check(Audio._next_player == (at + 1) % Audio.POOL_SIZE and _last_player().stream == Audio._streams[&"menu_select"]
		and is_equal_approx(_last_player().pitch_scale, 0.7), "without enough ash the PRAY button only plays the low no")
	mining.ash = Gacha.cost(1)
	at = Audio._next_player
	hud.pray_button.pressed.emit()
	_check(Audio._players[at].stream == Audio._streams[&"menu_select"] and is_equal_approx(Audio._players[at].pitch_scale, 1.0),
		"pulling with the PRAY button plays the press sound")
	mining.pray_window.close_results()
	mining.queue_free()
	Rules.base_scroll_speed = 0.0

	# ランの途中で入ったカード: 延長は今のフェーズにも足し、時間で発動するカードは最初の待ちを短くする。不死鳥は回数が増える（0120）。
	mining = _start({"phoenix": 1})
	time_left = mining.time_left
	mining.cards = {"phoenix": 2, "time": 2, "meteor": 1}
	mining._apply_cards({"phoenix": 1})
	_check(mining.time_left == time_left + 3.0, "a new time card adds its seconds to this phase too")
	_check(mining._meteor_wait == 0.5 and Cards.revives(mining.cards) == 2,
		"a new timed card fires after half a second and a second phoenix adds one revive")
	mining.queue_free()


func _run_timed_first() -> void:
	var mining := _start()
	mining.cards = {"meteor": 1}
	mining._apply_cards({})
	_check(mining._meteor_wait == 0.5, "a new meteor waits half a second")
	mining._step_timers(0.49, 0.6)
	_check(mining._effects._meteors.is_empty(), "no meteor falls before half a second")
	mining._step_timers(0.02, 0.6)
	_check(not mining._effects._meteors.is_empty() and mining._meteor_wait == Cards.meteor_interval(mining.cards),
		"the first shower starts the next full interval")
	mining.cards = {}
	mining._apply_cards({"meteor": 1})
	_check(mining._meteor_wait == 0.0, "moving meteor to hold clears its wait")
	mining.cards = {"meteor": 1}
	mining._apply_cards({})
	_check(mining._meteor_wait == 0.5, "returning meteor from hold starts a new wait")
	mining.queue_free()

	mining = _start({"golden": 1})
	mining._golden_wait = 10.0
	mining._golden_left = 1.0
	mining.cards = {"golden": 2}
	mining._apply_cards({"golden": 1})
	_check(mining._golden_wait == 0.5, "leveling up shortens the golden wait")
	mining._step_timers(0.5, 0.6)
	_check(mining._golden_left == Cards.golden_seconds(mining.cards), "golden age restarts at its new level")
	mining._golden_wait = 10.0
	mining._apply_cards({"golden": 2})
	_check(mining._golden_wait == 10.0, "the same level keeps the wait")
	mining.cards = {"golden": 1}
	mining._apply_cards({"golden": 2})
	_check(mining._golden_wait == 10.0, "a lower level keeps the wait")
	mining._golden_wait = 0.2
	mining.cards = {"golden": 2}
	mining._apply_cards({"golden": 1})
	_check(mining._golden_wait == 0.2, "leveling up preserves a shorter wait")
	mining.queue_free()

	mining = _start({"freeze": 1, "meteor": 1, "golden": 1, "magnet": 1})
	_check(mining._freeze_wait == 0.5 and is_equal_approx(mining._meteor_wait, 1.3)
		and is_equal_approx(mining._golden_wait, 2.1) and mining._magnet_wait == 0.5,
		"only cards with banners stagger their first activations")
	var ratio := Rules.freeze_start_ratio
	Rules.freeze_start_ratio = 0.5
	mining._step_timers(1.0, 0.3)
	_check(mining._freeze_left <= 0.0, "freeze waits for enough blocks")
	mining._step_timers(0.01, 0.6)
	_check(mining._freeze_left > 0.0, "freeze fires as soon as enough blocks appear")
	Rules.freeze_start_ratio = ratio
	mining.queue_free()

	mining = _start({"magnet": 5, "meteor": 1, "phoenix": 1})
	_check(is_equal_approx(mining._magnet_wait, 0.4), "a fast magnet keeps its shorter interval")
	mining._meteor_wait = 3.0
	mining._revived()
	_check(mining._meteor_wait == 3.0, "reviving keeps the meteor wait")
	mining.queue_free()

	# Lv が上がって新しい間隔が 0.5秒より短ければ、その間隔で発動する。
	mining = _start({"magnet": 3})
	mining._magnet_wait = 0.6
	mining.cards = {"magnet": 4}
	mining._apply_cards({"magnet": 3})
	_check(is_equal_approx(mining._magnet_wait, Cards.magnet_interval({"magnet": 4})), "a magnet that levels up waits no longer than its new interval")
	mining.queue_free()


## デッキの枠（#150）: ランは空のデッキで始まり、引いたカードは空き枠の左から入る。いっぱいなら捨てる枠に置く（0127）。
func _run_deck() -> void:
	# Main から始めると、図鑑のカードは効かず「見つけたカード」にだけ入る。引いたカードはその場で図鑑に残る（#153）。
	MetaProgress.book = {"mspd": 5, "meteor": 3}
	MetaProgress.intro_seen = true
	var main := Node.new()
	add_child(main)
	main.set_script(load("res://scenes/main/main.gd"))
	main._start_run()
	var started: Mining = main._screen
	_check(started.cards.is_empty() and started.deck.count("") == Rules.deck_slots and started.seen.has("mspd")
		and started.get_node("%Player").speed == Rules.player_speed and started._meteor_wait == 0.0,
		"a run from the title starts with an empty deck and the saved cards do not work")
	_skip_ember(started)
	# 図鑑にもう高い Lv である移動速度・流星群を引くと保存しないので、下の「保存した」が確かめられない。それ以外を引く種にする（#266）。
	started.rng.seed = 2
	started.pray()
	var found: String = started.deck[0]
	var on_disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE_PATH))
	_check(MetaProgress.book.get(found, 0) >= 1 and on_disk.book.has(found), "a drawn card goes into the book and is saved at once")
	started.pray_window.close_results()
	main.queue_free()
	MetaProgress.reset_progress()

	var mining := _start()
	var last_found := ["", 0]
	mining.card_found.connect(func(id: String, level: int) -> void: last_found.assign([id, level]))
	_check(mining.deck == ["", "", "", "", ""] and mining.cards.is_empty(), "a run starts with five empty slots and no cards")
	_check(mining.get_node("%Hud").deck_view.deck.size() == Rules.deck_slots, "the HUD shows the empty slots")
	mining.ash = Gacha.cost(1) * 40
	mining.rng.seed = 7
	_pull(mining)
	var first: String = mining.deck[0]
	_check(first != "" and mining.cards == {first: 1} and mining.deck.slice(1).all(func(id: String) -> bool: return id == ""),
		"the first card goes into the leftmost slot and works")
	_check(mining.get_node("%Player").speed == Rules.player_speed and mining.get_node("%PauseMenu").get_node("%AbilityList").get_child(0) is Label,
		"the drawn card works only after the window closes (0127)")
	mining.pray_window.close_results()
	_check(mining.get_node("%Player").speed == Rules.player_speed * Cards.move_speed(mining.cards)
		and mining.get_node("%PauseMenu").get_node("%AbilityList").get_child(0).get_meta("id", "") == first,
		"the deck card's effect and the pause list follow the deck")
	_check(mining.get_node("%Hud").deck_view._glow[0] > 0.0, "the slot it went into lights up after the result closes")
	# 5枠が埋まるまで引き、そのあと枠にないカードが出たら捨てる枠に置く（0127）。
	var window: Pray
	for card in Cards.ALL:
		mining.seen[card.id] = true
	for i in 40:
		_pull(mining)
		window = mining.pray_window
		if not mining.discard.is_empty():
			window.skip_presentation()
			break
		window.close_results()
	var drawn: String = mining.discard.keys()[0]
	var slots: HBoxContainer = window.get_node("%Slots")
	_check(not mining.deck.has("") and window.discard_view.deck == [drawn] and window.deck_view.deck == mining.deck
		and slots.get_parent().get_index() < window.get_node("%Bottom").get_index() and _chip_button_matches(window.get_node("%OkButton"), "OK", "Enter")
		and not window.get_node("%AgainButton").disabled, "with a full deck the drawn card waits in the discard slot")
	# 重ねた枠は白い枠にして吹き出しを出す（0128）。
	window._hover_slot(1)
	_check(window.deck_view.hovered == 1 and window.deck_view.levels.has(mining.deck[1]) and window.tip.visible and window.get_node("%InfoEffect").text == "カードはドラッグで動かせる" and window.tip._name.text.begins_with(Cards.find(mining.deck[1]).rarity + "　" + Cards.find(mining.deck[1]).name),
		"hovering a deck slot outlines it and shows its card in a tip")
	window._hover_slot(mining.deck.size() + 1)
	_check(window.discard_view.hovered == 0 and window.tip.visible and window.tip._name.text.begins_with(Cards.find(drawn).rarity + "　" + Cards.find(drawn).name)
		and window.get_node("%InfoEffect").text == "捨てる枠：ここに残したカードは、窓を閉じるか「もう一度」で捨てる", "discard explains disposal separately from the card")
	var kept := mining.deck.duplicate()
	var cards_before := mining.cards.duplicate()
	_check(last_found == [drawn, 1], "a card left in the discard slot still counts as found at Lv1")
	window.close_results()
	_check(not window.tip.visible and window.discard_view.hovered == -1, "closing clears the tip and outline")
	_check(mining.deck == kept and mining.cards == cards_before and mining.discard.is_empty() and not mining.held.has(drawn),
		"closing throws away the card left in the discard slot")
	for i in 40:
		_pull(mining)
		window = mining.pray_window
		if not mining.discard.is_empty():
			window.skip_presentation()
			break
		window.close_results()
	var old: String = mining.deck[2]
	drawn = mining.discard.keys()[0]
	mining._move(mining.deck.size() + 1, 2)
	_check(mining.deck[2] == drawn and mining.discard.has(old) and mining.pray_window == window and mining.swaps_left == Rules.hold_swaps,
		"dropping the drawn card on a deck slot swaps them without using the swap, and the window stays open")
	# もう一度（0112）: 灰が足りなければ断って、灰も窓もそのまま。足りれば同じ窓で次を引く。
	mining.ash = Gacha.cost(1) - 1
	window.get_node("%AgainButton").pressed.emit()
	_check(mining.pray_window == window and mining.ash == Gacha.cost(1) - 1 and window._deny_tween != null and window._deny_tween.is_valid(),
		"one more pull without enough ash is refused with a shake")
	mining.ash = Gacha.cost(1)
	var pulls := mining._pulls
	window.get_node("%AgainButton").pressed.emit()
	_check(mining.pray_window == window and mining._pulls == pulls + 1 and mining.ash == 0 and window.get_node("%AgainButton").modulate.a < 1.0
		and not mining.cards.has(old) and not mining.held.has(old), "one more pull throws away the discard slot and draws in the same window")
	window.close_results()
	_check(mining.get_node("%Hud").deck_view._glow[2] > 0.0, "slots filled while the window was open light up after it closes")
	mining.queue_free()

	# 入れ替えで外れた時間で発動するカードは、もう発動しない。
	mining = _start({"meteor": 1, "magnet": 1})
	var before := mining.cards.duplicate()
	mining.cards = {"magnet": 1}
	mining._apply_cards(before)
	_check(mining._meteor_wait == 0.0 and mining._magnet_wait > 0.0, "a timed card taken out stops, the one left keeps waiting")
	mining.queue_free()
	# 発動中に外したカードの効果もその場で消える。残したカードは続く（#172）。
	mining = _start({"golden": 1, "freeze": 1, "drill": 1})
	mining._golden_left = 5.0
	mining._freeze_left = 3.0
	mining._drill_left = 4.0
	mining._drill_count = 3
	before = mining.cards.duplicate()
	mining.cards = {"golden": 1}
	mining._apply_cards(before)
	_check(mining._golden_left == 5.0 and mining._freeze_left == 0.0 and mining._drill_left == 0.0 and mining._drill_count == 0,
		"a running effect stops when its card is taken out, the one left keeps going")
	mining.queue_free()

	# 自動の Lv アップ（#151）: デッキのカードが出たら Lv が上がり、窓に UP、閉じたら枠が光る。上限のカードは出ない。
	var all_n := {}
	for card in Gacha._cards_of("N"):
		all_n[card.id] = 1
	mining = _start(all_n)
	for card in Cards.ALL:
		mining.seen[card.id] = true
	var maxed: String = mining.deck[0]
	mining.cards[maxed] = Cards.MAX_LEVEL
	mining.ash = Gacha.cost(1) * 60
	var up_slot := -1
	# 結果の窓に出たカードの id。上限のカードが出たかを見る。
	var drawn_ids := func(pray: Pray) -> Array:
		pray.skip_presentation()
		return pray.get_node("%Results").find_children("*", "CardView", true, false).map(func(tile: CardView) -> String: return tile.get_meta("id"))
	var maxed_drawn := false
	for i in 60:
		var levels := mining.cards.duplicate()
		_pull(mining)
		window = mining.pray_window
		maxed_drawn = maxed_drawn or drawn_ids.call(window).has(maxed)
		for slot in mining.deck.size():
			if levels.has(mining.deck[slot]) and mining.cards[mining.deck[slot]] == levels[mining.deck[slot]] + 1:
				up_slot = slot
		var change := window._change.text if window._change else ""
		window.close_results()
		if up_slot >= 0:
			var id := mining.deck[up_slot]
			_check(change == Cards.level_text(id, levels[id]) + "→" + Cards.level_text(id, mining.cards[id])
				and mining.get_node("%Hud").deck_view._glow[up_slot] > 0.0,
				"a deck card shows its level change and its HUD slot lights up")
			break
	_check(up_slot >= 0, "a deck card comes up within 60 pulls")
	mining.queue_free()
	mining = _start(all_n)
	for id in all_n:
		mining.cards[id] = Cards.MAX_LEVEL
	mining.ash = Gacha.cost(1) * 60
	for i in 60:
		_pull(mining)
		maxed_drawn = maxed_drawn or drawn_ids.call(mining.pray_window).any(func(id: String) -> bool: return all_n.has(id))
		mining.pray_window.close_results()
	_check(not maxed_drawn and mining.cards.values().all(func(level: int) -> bool: return level == Cards.MAX_LEVEL),
		"deck cards at the cap are never drawn")
	mining.queue_free()

	# 10フェーズごとに枠が増える（#152）: フェーズ 11 に入ると右に空き枠が1つ増えて光り、そこに引いたカードが入る。
	mining = _start({"mspd": 1, "range": 1, "move": 1, "wood": 1, "stoneb": 1})
	mining.phase = 10
	mining.add_heat(Rules.target_heat(10))
	var deck_view: DeckView = mining.get_node("%Hud").deck_view
	_check(mining.phase == 11 and mining.deck.size() == 6 and mining.deck[5] == "" and deck_view.deck.size() == 6 and deck_view._glow[5] > 0.0
		and deck_view._glow.slice(0, 5).all(func(glow: float) -> bool: return glow == 0.0),
		"entering phase 11 adds one empty slot and only that slot lights up")
	mining.ash = Gacha.cost(1) * 40
	for i in 40:
		_pull(mining)
		mining.pray_window.close_results()
		if mining.deck[5] != "":
			break
	_check(mining.deck[5] != "" and mining.cards.get(mining.deck[5]) == 1, "a new card goes into the added slot")
	mining.phase = 20
	mining.add_heat(Rules.target_heat(20))
	_check(mining.deck.size() == 7, "the next slot comes at phase 21")
	mining.phase = 60
	mining.add_heat(Rules.target_heat(60))
	_check(mining.deck.size() == Rules.deck_slot_cap, "slots stop at the cap")
	mining.queue_free()
	Rules.deck_slot_cap = 4
	_check(Tuning.check_note("deck_slots") != "" and Tuning.check_note("deck_slot_cap") != "", "a first slot count over the cap gets a note")
	Rules.deck_slot_cap = 10


## カードの絵（0061）。全カードに絵があり、図鑑は伏せ、PRAY は結果を窓に出す。
func _run_card_art() -> void:
	for rarity in Gacha.RARITY_ORDER:
		_check(CardView.frame_for(rarity).get_size() == CardView.SIZE, "the %s frame is one pixel per dot" % rarity)
	for card in Cards.ALL:
		var icon := CardView.icon_for(card.id)
		_check(icon != null and icon.get_size() == CardView.ICON_SIZE, "the card %s has an icon" % card.id)

		_check(icon.get_size() == Vector2(30, 30), "%s keeps the small icon" % card.id)
		var large := CardView.icon60_for(card.id)
		_check(large != null and large.get_size() == Vector2(62, 62), "%s has a large icon" % card.id)
		var src := Image.load_from_file(ProjectSettings.globalize_path("res://images/cards/icon_%s.png" % card.id))
		var saved := Image.load_from_file(ProjectSettings.globalize_path("res://images/cards/icon60_%s.png" % card.id))
		var expected := preload("res://tools/make_card_icons60.gd").convert_icon(card.id, src)
		_check(saved.get_data() == expected.get_data(), "%s has current artwork" % card.id)
		# 絵の外側に接する画素（上下左右のどれかが透明か画像の外）は、どれも足した黒いふち。
		var outlined := true
		for y in saved.get_height():
			for x in saved.get_width():
				var pixel := saved.get_pixel(x, y)
				if pixel.a <= 0.5:
					continue
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var q := Vector2i(x, y) + d
					var outside := q.x < 0 or q.y < 0 or q.x >= saved.get_width() or q.y >= saved.get_height() or saved.get_pixelv(q).a <= 0.5
					if outside and not pixel.is_equal_approx(Color("0d0a14")):
						outlined = false
		_check(outlined, "%s has a black outer edge" % card.id)
		var view := CardView.new().setup(card, 1)
		_check(view.icon_rect.texture == large and view.icon_rect.position == Vector2(9, 19) and view.icon_rect.size == Vector2(62, 62),
			"%s uses the large icon at native size" % card.id)
		_check(view.plate.color.is_equal_approx(Color(Pray.RARITY_COLORS[card.rarity], 0.3)), "%s has a rarity plate" % card.id)
		view.free()

	# 砕きの5枚は、同じハンマーの後ろのブロックで見分ける（0136）。
	var crushers := {}
	for id in ["crushw", "crush", "crushc", "crushg", "crushd"]:
		crushers[CardView.icon_for(id).get_image().get_data()] = id
	_check(crushers.size() == 5, "the five crushers have distinct icons")

	# 銅・金の目利きの絵が届くまで、石の目利きと同じ形で色だけを変える（0131、0146）。
	var stone := CardView.icon_for("stoneb").get_image()
	var eyes := {stone.get_data(): "stoneb"}
	for id in ["copperb", "goldb"]:
		var eye := CardView.icon_for(id).get_image()
		eyes[eye.get_data()] = id
		_check(eye.get_size() == Vector2i(30, 30) and stone.get_size() == eye.get_size(), "both icons are 30 by 30")
		for y in eye.get_height():
			for x in eye.get_width():
				var a := stone.get_pixel(x, y)
				var b := eye.get_pixel(x, y)
				_check(a.a == b.a, "%s preserves stone's opacity at %d,%d" % [id, x, y])
				if a.a > 0:
					_check(a != b, "%s recolors stone at %d,%d" % [id, x, y])
	_check(eyes.size() == 3, "stone, copper and gold eyes have distinct images")

	var shown := CardView.new().setup(Cards.find("drill"), Cards.MAX_LEVEL)
	_check(shown.name_label.text == "ドリルラッシュ" and shown.level_label.text == "MAX" and shown.icon_rect.self_modulate == Color.WHITE,
		"an owned card shows its name, level and icon")
	var hidden := CardView.new().setup(Cards.find("drill"), 0)
	_check(hidden.name_label.text == Cards.HIDDEN and hidden.level_label.text == "" and hidden.icon_rect.self_modulate == Color.BLACK,
		"a missing card is a silhouette")
	_check(hidden.plate == null, "a missing card has no plate")
	shown.free()
	hidden.free()

	var pray: Pray = PRAY.instantiate()
	add_child(pray)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var pulled := Gacha.pull({}, 10, rng)
	pray.show_results(pulled)
	var layer: Control = pray.get_node("%ResultLayer")
	var cards := pray.get_node("%Results").find_children("*", "CardView", true, false)
	_check(layer.visible and cards.size() == 10, "the result window shows every drawn card")
	_check(get_viewport().gui_get_focus_owner() == null and cards.all(func(card: CardView) -> bool: return card.focus_mode == Control.FOCUS_NONE),
		"no card takes the keyboard focus (0083)")
	_check(not pray.tip.visible and pray.get_node("%InfoEffect").text == "", "results open with no tip or band text")
	cards[1].gui_input.emit(InputEventMouseMotion.new())
	_check(not pray.tip.visible, "unrevealed tiles have no tip")
	var badges := cards.filter(func(card: CardView) -> bool: return card.has_node("NewBadge")).size()
	_check(badges > 0 and badges == pulled.draws.filter(func(draw: Dictionary) -> bool: return draw.new).size(), "every first-time card has a NEW badge")
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	var closed := [false]
	pray.closed.connect(func() -> void: closed[0] = true)
	pray._unhandled_input(esc)
	_check(not layer.visible and closed[0], "Esc closes the result window")

	# SSR は前ぶれのあとに出て、あとのカードは待つ。クリックで全部すぐ出る（0063）。初めてのカードはない（大写しは下で確かめる）。
	var fake: Array[Dictionary] = [
		{"id": "mspd", "rarity": "N", "level": 2, "new": false},
		{"id": "drill", "rarity": "SSR", "level": 2, "new": false},
		{"id": "blast", "rarity": "SR", "level": 2, "new": false},
	]
	layer.show()
	pray._show_tiles(fake)
	await get_tree().create_timer(Pray.POP_SECONDS + 0.05).timeout
	var popped := pray.get_node("%Results").find_children("*", "CardView", true, false)
	_check(popped[0].modulate.a == 1.0 and popped[1].modulate.a == 0.0 and popped[2].modulate.a == 0.0,
		"an SSR holds back while the cards after it wait")
	_check(pray._effects.any(func(effect: Node) -> bool: return is_instance_valid(effect) and effect is PrayBurst and effect.mode == PrayBurst.Mode.GLOW),
		"an SSR glows before it shows")
	_check(pray.is_presenting(), "the result is still being shown")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	pray._input(click)
	_check(not pray.is_presenting() and popped.all(func(card: CardView) -> bool: return card.modulate.a == 1.0 and card.scale == Vector2.ONE),
		"a click shows every card at once")
	popped[0].gui_input.emit(InputEventMouseMotion.new())
	_check(pray.tip.visible and pray.tip._name.text == "N　" + Cards.find("mspd").name + " Lv2"
		and pray.tip._effect.text == Cards.describe("mspd", 2) and pray.get_node("%InfoEffect").text == "", "tile tip uses the drawn level")
	popped[0].mouse_exited.emit()
	_check(not pray.tip.visible, "leaving a tile hides the tip")
	popped[0].gui_input.emit(InputEventMouseMotion.new())
	pray.get_node("%ResultScroll").get_v_scroll_bar().value_changed.emit(1.0)
	_check(not pray.tip.visible, "scrolling hides the tip")
	popped[0].gui_input.emit(InputEventMouseMotion.new())
	pray.show_results({"draws": fake})
	_check(not pray.tip.visible and pray.get_node("%InfoEffect").text == "", "drawing again clears the tip and band")
	pray.queue_free()
	MetaProgress.reset_progress()
	_run_card_gloss()
	await _run_pray_glow()
	await _run_closeup()


func _run_pray_glow() -> void:
	for id in ["mspd", "bless", "blast", "drill"]:
		var rarity: String = Cards.find(id).rarity
		var zoom := CardCloseup.new().setup({"id": id, "rarity": rarity, "level": 1, "new": true})
		add_child(zoom)
		zoom._intro.pause()
		zoom._intro.custom_step(CardCloseup.SLIDE_AT)
		await get_tree().process_frame
		await get_tree().process_frame
		zoom._intro.custom_step(CardCloseup.SLIDE_SECONDS / 2.0)
		var halo := zoom._halo.material as ShaderMaterial
		var shader := preload("res://scenes/main/pray_glow.gdshader")
		_check(halo != null and halo.shader == shader, rarity + " uses the pixel glow shader")
		if rarity in ["SR", "SSR"]:
			var burst := zoom._burst
			_check(is_instance_valid(burst) and burst.material is ShaderMaterial and burst.material.shader == shader, rarity + " uses the burst shader")
			_check(is_instance_valid(burst) and burst.position.is_equal_approx(zoom._holder.position + zoom._holder.pivot_offset), rarity + " burst follows the sliding card")
		else:
			_check(zoom._burst == null and halo != null and halo.get_shader_parameter("rays") == Vector4.ZERO
				and halo.get_shader_parameter("inner") == Vector4.ZERO, rarity + " has no rays")
		zoom.free()


## SR・SSR の光沢: カードの形の中に光を走らせ、大写しと図鑑で使う（#224、0145）。
func _run_card_gloss() -> void:
	var view := CardView.new().setup(Cards.find("blast"), 1)
	add_child(view)
	view.shine()
	var gloss := view._gloss
	_check(gloss.visible and gloss.texture == view.get_child(0).texture and gloss.size == CardView.SIZE
		and gloss.mouse_filter == Control.MOUSE_FILTER_IGNORE, "gloss covers the frame without taking input")
	view._shine.custom_step(0.2)
	_check(is_equal_approx(gloss.material.get_shader_parameter("progress"), 0.5), "gloss is halfway at 0.2s")
	view.shine()
	_check(is_equal_approx(gloss.material.get_shader_parameter("progress"), 0.5), "shine does not rewind")
	view._shine.custom_step(0.2)
	_check(not gloss.visible, "gloss hides at 0.4s")
	view.free()

	var book: Zukan = ZUKAN.instantiate()
	add_child(book)
	for id: String in ["mspd", "bless", "blast", "drill"]:
		var info := Cards.find(id)
		var rare := id in ["blast", "drill"]
		var tile := book._tile(info, 1)
		book.add_child(tile)
		tile.mouse_entered.emit()
		_check((tile._shine != null) == rare, "book hover checks rarity for " + id)
		if rare:
			tile._shine.custom_step(0.1)
			tile.mouse_exited.emit()
			_check(tile._gloss.visible, "gloss keeps running after leaving")
			tile._shine.custom_step(0.3)
			_check(not tile._gloss.visible, "gloss finishes after leaving")
			tile.mouse_entered.emit()
			_check(tile._gloss.visible, "hover shines again for " + id)
		var zoom := CardCloseup.new().setup({"id": id, "rarity": info.rarity, "level": 1})
		add_child(zoom)
		_check(zoom.card._shine == null, "no gloss before arrival")
		zoom._intro.custom_step(CardCloseup.ARRIVE_SECONDS)
		_check((zoom.card._shine != null) == rare, "arrival checks rarity for " + id)
		if rare:
			zoom.card._shine.custom_step(0.4)
			zoom._intro.custom_step(CardCloseup.INTRO_SECONDS)
			zoom._gloss_repeat.custom_step(1.9)
			_check(not zoom.card._gloss.visible, "READY waits for two seconds")
			zoom._gloss_repeat.custom_step(0.101)
			_check(zoom.card._gloss.visible, "READY repeats gloss")
			zoom.card._shine.custom_step(0.4)
			zoom._gloss_repeat.custom_step(2.0)
			_check(zoom.card._gloss.visible, "READY keeps repeating")
			zoom.close()
			_check(not zoom._gloss_repeat.is_valid() and zoom.card._gloss.visible, "closing stops only future passes")
		zoom.free()
	var unknown := book._tile(Cards.find("blast"), 0)
	book.add_child(unknown)
	unknown.mouse_entered.emit()
	_check(unknown._shine == null, "hidden SR stays dark")
	book.free()

	for arrived in [false, true]:
		var zoom := CardCloseup.new().setup({"id": "blast", "rarity": "SR", "level": 1})
		add_child(zoom)
		if arrived:
			zoom._intro.custom_step(CardCloseup.ARRIVE_SECONDS)
			zoom.card._shine.custom_step(0.4)
		zoom.press()
		_check(zoom.card._gloss.visible == (not arrived), "skip shines only before arrival")
		zoom.free()


## 初めてのカードは並べる途中で真ん中に2倍で出し、閉じてから続ける。飛ばしても大写しは飛ばさない（0084）。
func _run_closeup() -> void:
	var pray: Pray = PRAY.instantiate()
	add_child(pray)
	var layer: Control = pray.get_node("%ResultLayer")
	layer.show()
	var fake: Array[Dictionary] = [
		{"id": "mspd", "rarity": "N", "level": 2, "new": false},
		{"id": "blast", "rarity": "SR", "level": 1, "new": true},
		{"id": "chain", "rarity": "N", "level": 1, "new": true},
	]
	pray._show_tiles(fake)
	var tiles := pray.get_node("%Results").find_children("*", "CardView", true, false)
	await get_tree().create_timer(Pray.TILE_DELAY + Pray.POP_SECONDS + 0.1).timeout
	tiles[1].mouse_entered.emit()
	_check(tiles[1]._shine == null, "the SR in the result row stays dark")
	var closeup := pray.closeup
	tiles[0].gui_input.emit(InputEventMouseMotion.new())
	_check(not pray.tip.visible, "a close-up suppresses tips")
	_check(closeup != null and closeup.drawn.id == "blast" and closeup.state == CardCloseup.State.INTRO, "a first-time card opens a close-up after it lands")
	_check(tiles[2].modulate.a == 0.0 and tiles[1].modulate.a == 0.0, "the next card waits and the lifted card hides in its slot")
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	pray._unhandled_input(esc)
	_check(pray.closeup == closeup and layer.visible, "Esc does not close a close-up")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	pray._input(click)
	_check(closeup.state == CardCloseup.State.READY and closeup._hint.modulate.a == 1.0 and closeup.card.scale == Vector2.ONE and closeup._holder.scale == Vector2.ONE * CardCloseup.CARD_SCALE
		and closeup._holder.position.x + closeup._holder.pivot_offset.x == closeup.card_left() + CardView.SIZE.x
		and is_equal_approx(closeup._text.position.x + CardCloseup.TEXT_WIDTH + CardCloseup.TEXT_MARGIN, closeup.get_viewport_rect().size.x)
		and closeup._text.modulate.a == 1.0 and closeup.stamp.modulate.a == 1.0,
		"a click skips to the big card on the left and its text on the right")
	# 文の長さによらず、寄ったカードは同じ位置（640px の画面で左端 112px）に置く（0135）。
	for case: Array in [["dia", "R"], ["freeze", "SR"]]:
		var zoom := CardCloseup.new().setup({"id": case[0], "rarity": case[1], "level": 1})
		add_child(zoom)
		_check(zoom.card_left() == 112.0 and zoom._text.position.x == 112.0 + CardView.SIZE.x * CardCloseup.CARD_SCALE + CardCloseup.TEXT_GAP,
			"the close-up puts every card at the same place: " + case[0])
		zoom.free()
	var enter := InputEventAction.new()
	enter.action = "ui_accept"
	enter.pressed = true
	pray._input(enter)
	_check(closeup.state == CardCloseup.State.CLOSING, "Enter closes the close-up as soon as its text shows (#133)")
	await get_tree().create_timer(CardCloseup.CLOSE_SECONDS + 0.05).timeout
	_check(not is_instance_valid(closeup) and tiles[1].modulate.a == 1.0, "the card goes back to its slot")
	# 飛ばすと残りのカードはすぐ出て、次の初めてのカードの大写しは出る。
	await get_tree().process_frame
	pray.skip_presentation()
	await get_tree().process_frame
	_check(tiles.all(func(tile: CardView) -> bool: return tile.scale == Vector2.ONE)
		and pray.closeup != null and pray.closeup.drawn.id == "chain", "skipping shows every card but keeps the next close-up")
	await get_tree().create_timer(CardCloseup.INTRO_SECONDS + 0.05).timeout
	_check(pray.closeup.state == CardCloseup.State.READY and pray.closeup._hint.modulate.a == 1.0,
		"the close-up can be closed once its intro ends (#133)")
	pray.closeup.close()
	await get_tree().create_timer(CardCloseup.CLOSE_SECONDS + 0.05).timeout
	_check(pray.closeup == null and not pray.is_presenting(), "the result is done after the last close-up")
	pray.queue_free()
	await _run_result_keys()


## 結果の窓は、出し終えたら Enter で閉じ、Space でもう一度（0112）。ドラッグ中はどちらもしない（0127）。
func _run_result_keys() -> void:
	var pray: Pray = PRAY.instantiate()
	add_child(pray)
	var closed := [0]
	pray.closed.connect(func() -> void: closed[0] += 1)
	var draws: Array[Dictionary] = [{"id": "mspd", "rarity": "N", "level": 1, "new": false}]
	pray.show_results({"draws": draws})
	var enter := InputEventAction.new()
	enter.action = "ui_accept"
	enter.pressed = true
	pray._input(enter)
	_check(closed[0] == 0 and not pray.is_presenting(), "Enter while the card pops only skips")
	pray._input(enter)
	_check(closed[0] == 1 and not pray.get_node("%ResultLayer").visible, "Enter closes a shown result")
	pray.show_results({"draws": draws})
	await get_tree().create_timer(Pray.POP_SECONDS + 0.05).timeout
	_check(not pray.is_presenting(), "a plain card is shown within the pop time")
	var deck: Array[String] = ["drill", "blast", "chain", "freeze", "time"]
	var again := [0]
	pray.again_pressed.connect(func(_by_button: bool) -> void: again[0] += 1)
	var space := InputEventAction.new()
	space.action = "pray"
	space.pressed = true
	await get_tree().create_timer(Rules.pray_again_seconds + 0.05).timeout
	pray._input(space)
	_check(again[0] == 1 and closed[0] == 1, "Space asks for one more pull on a shown result")
	pray.show_deck(deck, {}, "", "", 1, 1)
	_check(pray.hold_view.deck == [""] and pray.discard_view.deck == [""] and pray.deck_view.deck == deck, "the window lays out the hold, the deck and the discard slot")
	pray.close_results()
	pray.queue_free()

	MetaProgress.reset_progress()


## 次の1枚が id になる rng の seed を探して入れる（引くカードを決めたいテスト用）。
func _seed_for(mining: Mining, id: String) -> void:
	for seed in 2000:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed
		if Gacha.pull(mining.cards.merged(mining.held), 1, rng, mining._pulls, mining._got_rare, mining._maxed()).draws[0].id == id:
			mining.rng.seed = seed
			return
	_check(false, "a seed draws " + id)


## デッキ・ホールド・捨てる枠にあるカード（なくしていないかを見る）。
func _all_ids(mining: Mining) -> Array:
	var ids := mining.deck.filter(func(id: String) -> bool: return id != "")
	ids.append_array(mining.held.keys())
	ids.append_array(mining.discard.keys())
	ids.sort()
	return ids


## 結果の窓のホールド・デッキ・捨てる枠のあいだの移動（0127）。カードの入った枠に落とすと入れ替わり、空いた枠ならそこへ動く。
## 窓を開いたときのホールドと比べて最大1回数える（0175）。
## ランに効かせるのは窓を閉じたとき。
func _run_window_moves() -> void:
	# 指摘の手順（#204）: ホールドに祝福、デッキ5枠がいっぱい、入れ替えの残り 1、残りの灰で灰の恵みを1回引く。動かしてもカードをなくさない。
	var mining := _start({"meteor": 1, "mspd": 1, "move": 1, "wood": 1, "stoneb": 1})
	var hold := mining.deck.size()
	var bin := hold + 1
	mining.held = {"bless": 1}
	mining.ash = Gacha.cost(1)
	_seed_for(mining, "ashr")
	for card in Cards.ALL:
		mining.seen[card.id] = true
	_pull(mining)
	mining.pray_window.skip_presentation()
	var window := mining.pray_window
	var expected := ["ashr", "bless", "meteor", "move", "mspd", "stoneb", "wood"]
	_check(mining.discard == {"ashr": 1} and mining.held == {"bless": 1} and _all_ids(mining) == expected and mining.swaps_left == 1,
		"with a full deck the drawn card waits in the discard slot and the hold keeps its card")
	_check(window._swap_count.text == "あと 1回", "the hold shows the opening count")
	window._hover_slot(hold)
	mining._move(bin, hold)
	_check(window.tip.visible and window.tip._name.text.begins_with(Cards.find("ashr").rarity + "　" + Cards.find("ashr").name), "the hovered hold tip follows the swap")
	_check(mining.held == {"ashr": 1} and mining.discard == {"bless": 1} and mining.swaps_left == 0 and _all_ids(mining) == expected,
		"the drawn card costs one swap")
	_check(window._swap_count.text == "あと 0回" and window._swap_count.get_theme_color("font_color") == Hud.WARNING_COLOR and not window.hold_view.dimmed,
		"zero is red but edits remain possible in this window")
	mining._move(bin, 0)
	_check(mining.deck[0] == "bless" and mining.discard == {"meteor": 1} and mining.swaps_left == 0 and _all_ids(mining) == expected,
		"moving the discard to the deck leaves the count unchanged")
	mining._move(bin, hold)
	_check(mining.held == {"meteor": 1} and mining.discard == {"ashr": 1} and _all_ids(mining) == expected, "the discard slot and the hold swap")
	mining._move(1, hold)
	_check(mining.deck[1] == "meteor" and mining.held == {"mspd": 1} and mining.swaps_left == 0 and _all_ids(mining) == expected,
		"a hold card swapped with a deck card uses this phase's swap")
	mining._move(0, hold)
	_check(mining.held.has("bless") and mining.swaps_left == 1 and window._swap_count.text == "あと 1回" and not window._swap_count.has_theme_color_override("font_color"), "restoring the opening card refunds the swap and clears the red")
	window.close_results()
	_check(mining.swaps_left == 1 and mining.discard.is_empty() and not _all_ids(mining).has("ashr"), "closing keeps the refund and discards the last card")
	mining.queue_free()
	_run_swap_limits()

	# 窓の中の変更は閉じたときに効く。延長を窓の中で往復させても秒数は増えず、開いたときと同じなら何も起きない。
	mining = _start({"time": 1, "meteor": 1})
	hold = mining.deck.size()
	mining._meteor_wait = 1.5
	mining.ash = Gacha.cost(1)
	_seed_for(mining, "mspd")
	for card in Cards.ALL:
		mining.seen[card.id] = true
	_pull(mining)
	mining.pray_window.skip_presentation()
	window = mining.pray_window
	var seconds := mining.time_left
	for i in 3:
		mining._move(mining.deck.find("time"), hold)
		mining._move(hold, mining.deck.find(""))
	mining._move(mining.deck.find("meteor"), hold)
	mining._move(hold, mining.deck.find(""))
	_check(mining.time_left == seconds and mining._meteor_wait == 1.5, "moves in the window do nothing until it closes")
	window.close_results()
	_check(is_equal_approx(mining.time_left, seconds) and mining._meteor_wait == 1.5, "a 延長 moved back and forth adds no seconds and a timed card that stayed keeps its wait")
	mining.queue_free()
	# ホールドから戻して閉じたら1回だけ足す。外して閉じたら効果が消える。
	mining = _start({"meteor": 1})
	hold = mining.deck.size()
	mining.held = {"time": 2}
	mining._meteor_wait = 1.5
	mining.ash = Gacha.cost(1)
	_seed_for(mining, "mspd")
	for card in Cards.ALL:
		mining.seen[card.id] = true
	_pull(mining)
	mining.pray_window.skip_presentation()
	window = mining.pray_window
	seconds = mining.time_left
	mining._move(hold, mining.deck.find(""))
	mining._move(mining.deck.find("time"), hold)
	mining._move(hold, mining.deck.find(""))
	mining._move(mining.deck.find("meteor"), hold + 1)
	_check(mining.time_left == seconds and mining._meteor_wait == 1.5, "nothing changes in the run while the window is open")
	window.close_results()
	_check(is_equal_approx(mining.time_left, seconds + Cards.extra_seconds({"time": 2})) and mining._meteor_wait == 0.0 and not mining.cards.has("meteor"),
		"a 延長 back from the hold adds its seconds once on close, and a card thrown away stops")
	mining.queue_free()
	# 残り0で開くとホールドは暗い。
	mining = _start({"meteor": 1})
	mining.held = {"bless": 1}
	mining.swaps_left = 0
	mining.ash = Gacha.cost(1)
	_seed_for(mining, "meteor")
	for card in Cards.ALL:
		mining.seen[card.id] = true
	_pull(mining)
	mining.pray_window.skip_presentation()
	_check(mining.cards.meteor == 2 and mining.swaps_left == 0 and mining.pray_window.hold_view.dimmed, "a level increase leaves the exhausted hold dimmed")
	mining.pray_window.close_results()
	mining.queue_free()
	# 「もう一度」は閉じないので効かせず、比べる元も初めて開いたときのまま。捨てる枠は「もう一度」でも捨てる。
	mining = _start({"meteor": 1, "mspd": 1, "move": 1, "wood": 1, "stoneb": 1})
	mining.held = {"time": 1}
	mining.ash = Gacha.cost(1) * 2
	_seed_for(mining, "ashr")
	for card in Cards.ALL:
		mining.seen[card.id] = true
	_pull(mining)
	mining.pray_window.skip_presentation()
	window = mining.pray_window
	seconds = mining.time_left
	mining._move(mining.deck.size(), 0)
	var pulls := mining._pulls
	_check(mining.discard == {"ashr": 1}, "the drawn card waits in the discard slot")
	_seed_for(mining, "mspd")
	window.get_node("%AgainButton").pressed.emit()
	_check(mining._pulls == pulls + 1 and mining.time_left == seconds and mining.deck[0] == "time" and not mining.held.has("ashr")
		and mining.discard.is_empty() and mining.cards.get("mspd", 0) == 2,
		"one more pull does not apply the window and throws away the discard slot before drawing (the next draw only levels up)")
	window.close_results()
	_check(is_equal_approx(mining.time_left, seconds + Cards.extra_seconds({"time": 1})), "the window applies once on close against the deck it first opened with")
	mining.queue_free()


func _open_swap_window(mining: Mining, id: String) -> void:
	for card in Cards.ALL:
		mining.seen[card.id] = true
	mining.ash = Gacha.cost(1) * 2
	_seed_for(mining, id)
	_pull(mining)
	mining.pray_window.skip_presentation()


func _run_swap_limits() -> void:
	var mining := _start({"meteor": 1, "move": 1})
	var hold := mining.deck.size()
	var bin := hold + 1
	mining.held = {"bless": 1}
	_open_swap_window(mining, "move")
	var window := mining.pray_window
	mining._move(0, 1)
	mining._move(1, 0)
	_check(mining.cards.move == 2 and mining.swaps_left == 1, "level and deck order changes are free")
	mining._move(hold, bin)
	mining._move(bin, 0)
	mining._move(bin, hold)
	_check(mining.held.has("meteor") and mining.swaps_left == 0, "routing through discard costs one swap")
	window.close_results()
	_open_swap_window(mining, "ashr")
	window = mining.pray_window
	_check(window.hold_view.dimmed and mining.swaps_left == 0, "reopening with a fresh card keeps the hold dimmed")
	for slot in [0, mining.deck.find("ashr")]:
		var before := mining.deck.duplicate()
		mining._move(slot, hold)
		_check(mining.deck == before and mining.held.has("meteor") and mining.swaps_left == 0
			and window.get_node("%InfoEffect").text.begins_with("ホールド：このフェーズはもう入れ替えた。"), "refuse both existing and drawn cards")
		window._swap_shake.custom_step(0.05)
		_check(window._swap_count.position.x != 0 and window._swap_count.text == "あと 0回", "the remaining count shakes")
	for slot in [mining.deck.find(""), bin]:
		window._hover_slot(hold)
		mining._move(hold, slot)
		_check(mining.held.is_empty() and not window.tip.visible and window.get_node("%InfoEffect").text.begins_with("ホールド："), "emptying the hovered hold hides its tip")
		mining._move(slot, hold)
		_check(mining.held.has("meteor") and mining.swaps_left == 0, "the original card can return even at zero")
	window.close_results()
	mining.queue_free()

	mining = _start({"meteor": 1})
	mining.held = {"bless": 1}
	_open_swap_window(mining, "ashr")
	mining._move(hold, 2)
	mining._move(0, hold)
	_check(mining.held.has("meteor") and mining.swaps_left == 0, "routing through an empty slot costs one swap")
	mining._move(2, hold)
	mining._move(hold, 2)
	mining._move(2, hold)
	mining.pray_window.close_results()
	_check(mining.held.has("bless") and mining.swaps_left == 1, "undoing a direct swap survives close")
	_open_swap_window(mining, "wood")
	mining._move(mining.deck.find("wood"), hold)
	_check(mining.swaps_left == 0, "the new card costs a swap immediately")
	_seed_for(mining, "stoneb")
	mining.pray_window.get_node("%AgainButton").pressed.emit()
	mining.pray_window.skip_presentation()
	_check(mining.cards.has("stoneb") and mining.swaps_left == 0, "drawing again preserves the count")
	mining.pray_window.close_results()
	_check(mining.swaps_left == 0, "keeping the drawn card commits the swap")
	mining.queue_free()

	var saved := Rules.hold_swaps
	Rules.hold_swaps = 2
	mining = _start({"meteor": 1, "move": 1, "wood": 1})
	mining.held = {"bless": 1}
	_open_swap_window(mining, "ashr")
	_check(mining.swaps_left == 2, "two swaps available")
	mining._move(0, hold)
	mining._move(1, hold)
	_check(mining.held.has("move") and mining.swaps_left == 1, "two replacements cost one swap in one window")
	mining.pray_window.close_results()
	_check(mining.swaps_left == 1, "one swap remains after closing")
	_open_swap_window(mining, "wood")
	mining._move(2, hold)
	_check(mining.held.has("wood") and mining.swaps_left == 0, "the next window spends the second swap")
	mining.pray_window.close_results()
	mining.queue_free()
	Rules.hold_swaps = saved


## 本物のマウスでドラッグして、ホールド・デッキ・捨てる枠のあいだでカードを動かす（0127）。
## つまんだカード全体が、押した点を保って窓より手前に出ることを確かめる（0164）。
func _run_window_drag() -> void:
	var mining := _start({"meteor": 1, "mspd": 1, "move": 1, "wood": 1, "stoneb": 1})
	for card in Cards.ALL:
		mining.seen[card.id] = true
	var hold := mining.deck.size()
	var bin := hold + 1
	mining.held = {"bless": 1}
	mining.ash = Gacha.cost(1)
	_seed_for(mining, "ashr")
	_pull(mining)
	var window := mining.pray_window
	window.skip_presentation()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not window.is_presenting() and window.closeup == null and window.deck_view.mouse_filter == Control.MOUSE_FILTER_STOP, "the slots take the mouse")
	await _mouse_move(window.slot_center(2))
	_check(window.deck_view.hovered == 2 and window.tip.visible and window.tip._name.text.begins_with(Cards.find(mining.deck[2]).rarity + "　" + Cards.find(mining.deck[2]).name), "moving the mouse over a slot outlines it and shows its card")
	await _mouse_move(window.slot_center(bin))
	_check(window.tip.visible and window.get_viewport_rect().encloses(window.tip.get_global_rect()), "the discard tip fits the screen")
	await _mouse_drag(window.slot_center(bin), window.slot_center(hold))
	_check(window.discard_view.lifted == -1, "dropping restores the source")
	_check(window.tip.visible and window.tip._name.text.begins_with(Cards.find("ashr").rarity + "　" + Cards.find("ashr").name)
		and window.get_node("%InfoEffect").text.begins_with("ホールド："), "dropping restores the new hold card's tip and the hold explanation")
	_check(mining.held == {"ashr": 1} and mining.discard == {"bless": 1}, "dragging the discard slot onto the hold swaps them")
	await _mouse_drag(window.slot_center(0), window.slot_center(bin))
	_check(mining.deck[0] == "bless" and mining.discard == {"meteor": 1}, "dragging a deck card onto the discard slot swaps them")
	await _mouse_drag(window.slot_center(hold), window.slot_center(1))
	_check(mining.deck[1] == "ashr" and mining.held == {"mspd": 1} and mining.swaps_left == 0, "dragging the drawn card from the hold onto a deck card swaps them within the same swap")
	await _mouse_drag(window.slot_center(2), window.slot_center(hold))
	_check(mining.deck[2] == "mspd" and mining.held == {"move": 1} and mining.swaps_left == 0 and mining.pray_window == window,
		"dragging a deck card onto the hold swaps them and uses the swap")
	# 隣の枠まで動いても、縁を押しても、押した点がマウスの下に残る。
	for offset: Vector2 in [Vector2(77, 132), Vector2(3, 4), Vector2.ZERO]:
		await _mouse_move(window.slot_center(2))
		var press := window.slot_center(2) - CardView.SIZE / 2 + offset
		await _mouse_button(press, true)
		await _mouse_move(window.slot_center(3), true)
		_check(window.deck_view.lifted == 2, "the pressed slot fades during the drag")
		var preview: CardView = window.drag_preview.get_child(0)
		_check(preview.position.is_equal_approx(-offset), "the pressed point stays under the mouse")
		_check(preview.size == CardView.SIZE and preview.modulate.a < 1 and window.drag_preview.z_index > window.z_index, "full translucent card above window")
		var outside := Vector2(1, 1)
		await _mouse_move(outside, true)
		await _mouse_button(outside, false)
		_check(window.deck_view.lifted == -1, "releasing outside restores the source")
	# ドラッグ中の Space・Enter は引き直さず閉じない（落とす先の中身が変わらないように）。
	var again := [false]
	window.again_pressed.connect(func(_by_button: bool) -> void: again[0] = true)
	window._again_wait = 0.0
	await _mouse_move(window.slot_center(3))
	await _mouse_button(window.slot_center(3), true)
	await _mouse_move(window.slot_center(3) + Vector2(12, 0), true)
	_check(get_viewport().gui_is_dragging(), "the drag has started")
	_check(not window.tip.visible, "starting a drag hides the tip")
	await _mouse_move(window.slot_center(bin), true)
	_check(not window.tip.visible, "the destination tip stays hidden during a drag")
	await _mouse_move(window.slot_center(3), true)
	for action: String in ["pray", "ui_accept"]:
		var key := InputEventAction.new()
		key.action = action
		key.pressed = true
		Input.parse_input_event(key)
		Input.flush_buffered_events()
		await get_tree().process_frame
	_check(not again[0] and window.get_node("%ResultLayer").visible, "Space and Enter do nothing while dragging")
	await _mouse_button(window.slot_center(3), false)
	_check(window.deck_view.lifted == -1, "releasing on the same slot restores the source")
	_check(window.tip.visible and window.tip._name.text.begins_with(Cards.find("wood").rarity + "　" + Cards.find("wood").name), "releasing over the source restores its tip")
	window.close_results()
	_open_swap_window(mining, "wood")
	window = mining.pray_window
	await get_tree().process_frame
	await get_tree().process_frame
	await _mouse_drag(window.slot_center(hold), window.slot_center(3))
	_check(mining.held.has("move") and mining.deck[3] == "wood" and mining.swaps_left == 0, "reverse drag is refused without moving either card")
	_check(window.hold_view.lifted == -1, "a refused swap restores the source")
	_check(window.tip.visible and window.tip._name.text.begins_with(Cards.find("wood").rarity + "　" + Cards.find("wood").name)
		and window.get_node("%InfoEffect").text.begins_with("ホールド：このフェーズはもう入れ替えた。"), "refusal keeps the warning beside the destination tip")
	await _mouse_move(Vector2(1, 1))
	_check(not window.tip.visible and window.get_node("%InfoEffect").text.begins_with("ホールド：このフェーズはもう入れ替えた。"), "the warning stays when the mouse leaves for the background")
	await _mouse_move(window.slot_center(2))
	_check(window.get_node("%InfoEffect").text == "カードはドラッグで動かせる", "the warning goes when the mouse reaches another slot")
	window.close_results()
	mining.queue_free()


## 本物のマウスを動かす。ドラッグの落とし先は Input のマウスの位置で決まるので、push_input でなく Input に渡す（画面の座標に直す）。
func _mouse_move(at: Vector2, held := false) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = get_viewport().get_final_transform() * at
	motion.global_position = motion.position
	motion.relative = Vector2(12, 0)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	Input.parse_input_event(motion)
	Input.flush_buffered_events()
	await get_tree().process_frame


func _mouse_button(at: Vector2, pressed: bool) -> void:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = pressed
	button.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	button.position = get_viewport().get_final_transform() * at
	button.global_position = button.position
	Input.parse_input_event(button)
	Input.flush_buffered_events()
	await get_tree().process_frame


func _mouse_drag(from: Vector2, to: Vector2) -> void:
	await _mouse_move(from)
	await _mouse_button(from, true)
	await _mouse_move(from + Vector2(12, 0), true)
	await _mouse_move(to, true)
	await _mouse_button(to, false)


## ホールド（#195）: ランに効かない、HUD・一時停止・ゲームオーバーに出す、同じカードを引けば Lv が上がる。
func _run_hold() -> void:
	var mining := _start({"meteor": 1})
	var hold := mining.deck.size()
	mining.held = {"bless": 1}
	mining._show_deck()
	_check(mining.get_node("%Hud").deck_view.held == "bless" and Cards.level(mining.cards, "bless") == 0, "the HUD shows the held card and it does not work")
	var pause: PauseMenu = mining.get_node("%PauseMenu")
	_check(pause.held_row.visible and pause.held_row.get_child(0).text == "ホールド" and pause.held_row.get_child(1).get_meta("id") == "bless"
		and not pause.get_node("%AbilityList").get_children().any(func(icon: Node) -> bool: return icon.get_meta("id", "") == "bless"),
		"the pause shows the held card apart from the abilities")
	mining.add_heat(Rules.target_heat(mining.phase))
	_check(mining.swaps_left == Rules.hold_swaps, "a new phase gives the swap back")
	mining.queue_free()

	# 同じカードを引いたら、ホールドのカードの Lv が上がる。Lv を数える所はデッキとホールドの両方を見る（0093）。
	mining = _start()
	hold = mining.deck.size()
	mining.held = {"mspd": 1}
	mining.seen["mspd"] = true
	var found := [0]
	mining.card_found.connect(func(_id: String, lv: int) -> void: found[0] = lv)
	mining.ash = Gacha.cost(1)
	_seed_for(mining, "mspd")
	_pull(mining)
	mining.pray_window.skip_presentation()
	_check(mining.held == {"mspd": 2} and not mining.deck.has("mspd") and found[0] == 2 and mining.pray_window._change.text == "Lv1→Lv2",
		"drawing the held card shows its level change and sends the level to the book")
	mining.pray_window.get_node("%AgainButton").pressed.emit()
	_check(mining.pray_window._change != null, "insufficient ash keeps the hold change")
	mining.ash = Gacha.cost(1)
	_seed_for(mining, "mspd")
	mining.pray_window.get_node("%AgainButton").pressed.emit()
	_check(not mining.pray_window._change and mining.pray_window.hold_view._glow[0] == 0
		and mining.pray_window.hold_view.bounce_scale == 1, "another pull clears the previous hold impact")
	mining.pray_window.close_results()
	_check(mining.get_node("%Hud").deck_view._glow[hold] > 0.0, "the hold slot lights up when its card levels up")
	mining.held = {"mspd": Cards.MAX_LEVEL}
	_check(mining._maxed().has("mspd"), "a held card at the cap leaves the pool")
	mining.queue_free()

	# ホールドの不死鳥では復活しない。ゲームオーバーにはデッキの左にホールドを出す。
	mining = _start()
	mining.held = {"phoenix": 2}
	mining.step(Rules.phase_seconds + 0.1, Vector2.ZERO, Mining.NO_CELL)
	_check(_result.get("cause") == Mining.Cause.COLD and _result.get("held") == {"phoenix": 2}, "a held phoenix does not revive")
	mining.queue_free()
	var over: GameOver = GAME_OVER.instantiate()
	add_child(over)
	over.show_result(_result)
	var shown: DeckView = over.find_children("*", "DeckView", true, false)[0]
	_check(shown.with_hold and shown.held == "phoenix" and shown.levels.get("phoenix") == 2, "the game over shows the held card left of the deck")
	over.queue_free()


## 発動したカードのアイコン（0066）。同じカードは「×N」にまとめ、違うカードは上へ積み、1秒で消える。
func _run_skill_popups() -> void:
	var popups := SkillPopups.new()
	add_child(popups)
	popups.popup("blast", 2)
	popups.popup("blast", 2)
	popups.popup("chain", 1)
	var blast: Node2D = popups.shown["blast"]
	var chain: Node2D = popups.shown["chain"]
	_check(popups.shown.size() == 2 and (blast.get_node("Count") as Label).text == "×2" and (blast.get_node("Level") as Label).text == "Lv2",
		"the same card counts up instead of stacking")
	_check(chain.position.y < blast.position.y, "another card stacks above")
	popups.step(SkillPopups.SECONDS * 0.8)
	popups.popup("blast", 2)
	popups.step(SkillPopups.SECONDS * 0.3)
	_check(popups.shown.keys() == ["blast"], "a card that fires again stays while the other fades")
	popups.step(SkillPopups.SECONDS)
	_check(popups.shown.is_empty(), "icons fade out after a second")
	popups.queue_free()

	var mining := _start({"rain": 1})
	mining.get_node("%Board").setup(1)
	mining.rain_diamonds()
	_check(mining.popups.shown.has("rain"), "a card that fires shows its icon above the miner")
	mining.queue_free()


## 図鑑はレア度ごとに見出しと段を分け、キーボードで段をまたいで動ける（0064）。
func _run_zukan_sections() -> void:
	MetaProgress.reset_progress()
	MetaProgress.book = {"drill": 2, "freeze": 5}
	var zukan: Zukan = ZUKAN.instantiate()
	add_child(zukan)
	await get_tree().process_frame
	await get_tree().process_frame
	var sections := zukan.get_node("%Sections").get_children()
	_check(sections.size() == 8 and sections[0] is Label and sections[0].text == "SSR　1/6" and sections[2].text == "SR　1/9",
		"each rarity has a heading with how many you found")
	_check(zukan.get_node("%CountLabel").text == "発見 2/%d" % Cards.ALL.size(), "the top says how many cards you found")
	var tiles: Dictionary = {}
	for tile: CardView in zukan.get_node("%Sections").find_children("*", "CardView", true, false):
		tiles[tile.get_meta("id")] = tile
	_check(tiles["drill"].level_label.text == "Lv.2" and tiles["freeze"].level_label.text == "MAX", "each found card shows the best level it reached")
	var ssr: Array = sections[1].get_children()
	_check(ssr.size() == 6 and ssr.all(func(card: CardView) -> bool: return Cards.find(card.get_meta("id")).rarity == "SSR"),
		"a section holds only its rarity")
	_check(ssr.all(func(card: CardView) -> bool: return card.focus_mode == Control.FOCUS_NONE) and get_viewport().gui_get_focus_owner() == null,
		"the book chooses no card with the keyboard (0083)")
	# 吹き出し（0103）: 見つけたカードに重ねると、届いた最高 Lv の名前と効果。見つけていないカードは出さない。
	tiles["drill"].mouse_entered.emit()
	var tip_text: Array = zukan.tip.get_child(0).get_children().map(func(label: Control) -> String: return label.text)
	_check(zukan.tip.visible and tip_text == ["SSR　ドリルラッシュ Lv2", Cards.describe("drill", 2)], "a found card shows its best level in a tip")
	_check(zukan.tip.get_global_rect().end.x <= zukan.get_viewport_rect().size.x and zukan.tip.get_global_rect().end.y <= zukan.get_viewport_rect().size.y,
		"the tip stays on the screen")
	tiles["drill"].mouse_exited.emit()
	_check(not zukan.tip.visible, "the tip goes away with the mouse")
	# 上の端で一部だけ見えているタイルでも、吹き出しは画面の上からはみ出さない。スクロールしたら消す。
	zukan.tip.show_card("drill", 2, Rect2(Vector2(100, -40), Vector2(80, 136)))
	_check(zukan.tip.global_position.y >= 0.0, "a tip for a tile cut off at the top stays on the screen")
	var scroll: ScrollContainer = zukan.get_node("Margin/Column/Scroll")
	scroll.get_v_scroll_bar().value = 40.0
	_check(not zukan.tip.visible, "scrolling the book hides the tip")
	var unknown: CardView = tiles["phoenix"]
	# 乗った音（0099）はつながるので、重ねて吹き出しが出ないことを見る。
	unknown.mouse_entered.emit()
	Audio.hover_at = -1000000
	_check(not zukan.tip.visible, "a card not found yet shows no tip")
	tiles["freeze"].mouse_entered.emit()
	tiles["freeze"].pressed.emit()
	_check(not zukan.tip.visible and zukan.get_node("%Detail").visible, "pressing a card still opens the levels window, without the tip")
	zukan.queue_free()
	MetaProgress.reset_progress()


## BGM（0060）。Audio の音量はテストから step で進める。
func _run_music() -> void:
	for track in Audio.MUSIC:
		var stream := load("res://assets/bgm/%s.wav" % track) as AudioStreamWAV
		# ゲームオーバーの曲だけは繰り返さないジングル（0114）。
		var loop := AudioStreamWAV.LOOP_DISABLED if track == Audio.GAME_OVER_MUSIC else AudioStreamWAV.LOOP_FORWARD
		_check(stream != null and stream.get_length() > 0.0 and stream.format == AudioStreamWAV.FORMAT_QOA
			and stream.loop_mode == loop, "the music %s is compressed and loops only if it should" % track)
	Audio.set_process(false)
	# タイトルは theme を頭から鳴らし、図鑑から戻ったときは続ける（0079）。
	var title: Title = TITLE.instantiate()
	add_child(title)
	_check(Audio.music == &"theme" and Audio.music_playing(&"theme"), "the title plays its own song")
	Audio.step(Rules.music_fade_seconds)
	_check(Audio.music_level(&"theme") == 1.0, "the title song fades in")
	title.queue_free()
	var zukan: Zukan = ZUKAN.instantiate()
	add_child(zukan)
	_check(Audio.music == &"theme", "the book opened from the title keeps the title song")
	zukan.queue_free()
	var player_theme: AudioStreamPlayer = Audio._music_players[&"theme"]
	var title_again: Title = TITLE.instantiate()
	add_child(title_again)
	_check(Audio.music == &"theme" and player_theme.playing, "coming back from the book keeps the title song going")
	title_again.queue_free()

	var mining := _start()
	_check(Audio.music == &"mining" and Audio.music_playing(&"mining"), "a run plays the mining music")
	Audio.step(Rules.music_fade_seconds)
	_check(Audio.music_level(&"mining") == 1.0 and Audio.music_level(&"theme") == 0.0 and not Audio.music_playing(&"theme"),
		"the mining music takes over from the title song")
	var pace := Rules.target_heat(1) / Rules.phase_seconds
	mining.add_heat(pace * Mining.MOMENTUM_SECONDS * Campfire.RAINBOW_MOMENTUM)
	mining.step(0.01, Vector2.ZERO, Mining.NO_CELL)
	_check(Audio.music == &"miningdopa" and Audio.music_playing(&"miningdopa"), "a rainbow fire switches to the dopa music")
	Audio.step(Rules.music_fade_seconds)
	_check(Audio.music_level(&"miningdopa") == 1.0 and Audio.music_level(&"mining") == 0.0 and Audio.music_playing(&"mining"),
		"the mining music keeps playing quietly under the dopa music")
	Audio.set_rainbow(false, Rules.rainbow_music_hold_seconds - 0.1)
	_check(Audio.music == &"miningdopa", "the dopa music holds for a while after the rainbow")
	Audio.set_rainbow(false, 0.2)
	_check(Audio.music == &"mining", "the mining music comes back after the hold")
	Audio.set_rainbow(true, 0.01)
	Audio.set_rainbow(false, 1.0)
	Audio.set_rainbow(true, 0.01)
	Audio.set_rainbow(false, 1.5)
	_check(Audio.music == &"miningdopa", "a flickering rainbow keeps the dopa music")
	var hold := Rules.rainbow_music_hold_seconds
	Rules.rainbow_music_hold_seconds = 0.0
	Audio.set_rainbow(true, 0.01)
	_check(Audio.music == &"miningdopa", "a zero hold still plays the dopa music during the rainbow")
	Audio.set_rainbow(false, 0.01)
	_check(Audio.music == &"mining", "a zero hold goes back as soon as the rainbow ends")
	Rules.rainbow_music_hold_seconds = hold
	Audio.set_rainbow(true, 0.01)
	Audio.step(Rules.music_fade_seconds)

	get_tree().paused = true
	Audio.step(Audio.PAUSE_FADE_SECONDS)
	var player: AudioStreamPlayer = Audio._music_players[&"miningdopa"]
	_check(is_equal_approx(player.volume_db, Audio.gain_db(&"miningdopa") + Rules.music_pause_db), "pausing turns the music down")
	get_tree().paused = false
	Audio.step(Audio.PAUSE_FADE_SECONDS)
	_check(is_equal_approx(player.volume_db, Audio.gain_db(&"miningdopa")), "resuming turns the music back up")
	# 数値設定で BGM 全体の大きさを上げると、曲ごとの差を保ったまま上がる。
	var lufs := Rules.music_lufs
	Rules.music_lufs += 6.0
	Audio.step(0.01)
	_check(is_equal_approx(player.volume_db, lufs + 6.0 - Audio.MUSIC[&"miningdopa"]), "the BGM loudness in Rules moves every song")
	Rules.music_lufs = lufs
	mining.queue_free()

	Audio.stop_music()
	Audio.step(Rules.music_fade_seconds)
	_check(not Audio.music_playing(&"mining") and not Audio.music_playing(&"miningdopa"), "game over stops the music")
	# ゲームオーバーの曲（0114）: ラン中の曲が消えきってから、頭からいきなり鳴らす。鳴り終えたら曲なし。効果音 game_over は鳴らさない。
	var over: GameOver = GAME_OVER.instantiate()
	add_child(over)
	var jingle: AudioStreamPlayer = Audio._music_players[Audio.GAME_OVER_MUSIC]
	_check(Audio.music == &"" and over.music_timer.get_parent() == over and not over.music_timer.is_stopped()
		and is_equal_approx(over.music_timer.wait_time, Rules.music_fade_seconds), "the game over song waits only for the run music to fade")
	over.music_timer.timeout.emit()
	_check(Audio.music == Audio.GAME_OVER_MUSIC and jingle.playing and jingle.get_playback_position() < 0.5 and Audio.music_level(Audio.GAME_OVER_MUSIC) == 1.0
		and is_equal_approx(jingle.volume_db, Audio.gain_db(Audio.GAME_OVER_MUSIC)), "the game over song starts from the top at full level")
	jingle.finished.emit()
	_check(Audio.music == &"", "the game over song plays once and leaves no music")
	Audio.play_game_over_music()
	Audio.play_title_music()
	jingle.finished.emit()
	Audio.step(Rules.music_fade_seconds)
	_check(Audio.music == &"theme" and not jingle.playing, "leaving during the song fades it out and the end does not stop the next song")
	# 離れるボタンを押したら、待ちはその場で止める（画面が消えるのはフレームの終わり）。
	over.music_timer.start()
	over.get_node("%RetryButton").pressed.emit()
	_check(over.music_timer.is_stopped(), "retry stops the wait for the game over song at once")
	over.music_timer.start()
	over.get_node("%BackButton").pressed.emit()
	_check(over.music_timer.is_stopped(), "back to the title stops the wait for the game over song at once")
	# 吹き出しは show_result で画面に入るので、ここでは自分で消す。
	over.tip.free()
	over.free()
	Audio.stop_music()
	Audio.step(Rules.music_fade_seconds)

	var chosen := {}
	for i in 20:
		Audio.stop_music()
		Audio.step(Rules.music_fade_seconds)
		Audio.rng.seed = i
		Audio.play_pray_music()
		chosen[Audio.music] = true
	_check(chosen.size() == 2 and chosen.has(&"pray") and chosen.has(&"pray2"), "the gacha picks one of the two songs at random")
	var playing := Audio.music
	Audio.play_pray_music()
	_check(Audio.music == playing, "coming back to the gacha keeps the same song")
	# 前に鳴らしたところの途中で止まっていても、タイトルに戻ったら theme は頭から。
	player_theme.play(20.0)
	Audio.play_title_music()
	_check(Audio.music == &"theme" and player_theme.playing and player_theme.get_playback_position() < 0.5, "going back to the title starts its song over")
	Audio.stop_music()
	Audio.step(Rules.music_fade_seconds)
	Audio.set_process(true)


func _run_sounds() -> void:
	for sound in Audio.SOUNDS:
		var stream := load("res://assets/sounds/%s.wav" % sound) as AudioStreamWAV
		_check(stream != null and stream.get_length() > 0.0, "the sound %s loads as a wav" % sound)
		# 圧縮すると音が変わるので、取り込みは非圧縮（16bit）のまま。
		_check(stream != null and stream.format == AudioStreamWAV.FORMAT_16_BITS, "the sound %s is imported uncompressed" % sound)
	var break_sounds := {}
	_check(Audio.BREAK_SOUNDS[Rules.Block.EMBER] == Audio.BREAK_SOUNDS[Rules.Block.STONE], "the ember reuses stone audio")
	for block: Rules.Block in Rules.heat:
		if block != Rules.Block.EMPTY:
			_check(Audio.BREAK_SOUNDS.get(block, &"") in Audio.SOUNDS, "block %d has a break sound" % block)
			break_sounds[Audio.BREAK_SOUNDS.get(block)] = true
	_check(break_sounds.size() == Rules.heat.size(), "each material breaks with its own sound")


## ボタンの押した音と乗った音（0099）: Audio が木に入ったボタンへつなぐ。
func _run_button_sounds() -> void:
	var played := func(sound: StringName, from: int) -> bool:
		return Audio._next_player == (from + 1) % Audio.POOL_SIZE and _last_player().stream == Audio._streams[sound]
	var root := Control.new()
	add_child(root)
	var button := Button.new()
	button.pressed.connect(func() -> void: pass)
	root.add_child(button)
	var at := Audio._next_player
	button.pressed.emit()
	_check(played.call(&"menu_select", at), "pressing a button plays the press sound")
	Audio.hover_at = -1000000
	at = Audio._next_player
	button.mouse_entered.emit()
	_check(played.call(&"menu_hover", at), "hovering a button plays the hover sound")
	at = Audio._next_player
	button.mouse_entered.emit()
	_check(Audio._next_player == at, "the hover sound waits a moment before playing again")
	root.remove_child(button)
	root.add_child(button)
	at = Audio._next_player
	button.pressed.emit()
	_check(played.call(&"menu_select", at), "a button put back in the tree plays once")
	button.disabled = true
	Audio.hover_at = -1000000
	at = Audio._next_player
	button.mouse_entered.emit()
	button.pressed.emit()
	_check(Audio._next_player == at, "a disabled button stays quiet")
	var idle := Button.new()
	root.add_child(idle)
	var own := Button.new()
	own.set_meta(Audio.OWN_PRESS_SOUND, true)
	own.pressed.connect(func() -> void: pass)
	root.add_child(own)
	at = Audio._next_player
	idle.pressed.emit()
	own.pressed.emit()
	_check(Audio._next_player == at, "a button that does nothing, or plays its own sound, gets no press sound")
	var card := CardView.new().setup(Cards.ALL[0], 1)
	card.pressed.connect(func() -> void: pass)
	root.add_child(card)
	at = Audio._next_player
	card.pressed.emit()
	_check(played.call(&"card_select", at), "pressing a card plays the card sound")
	Audio.hover_at = -1000000
	at = Audio._next_player
	card.mouse_entered.emit()
	_check(played.call(&"card_hover", at), "hovering a card plays the card hover sound")
	root.queue_free()


func _last_player() -> AudioStreamPlayer:
	return Audio._players[(Audio._next_player - 1 + Audio.POOL_SIZE) % Audio.POOL_SIZE]


func _run_title_reset() -> void:
	MetaProgress.best_phase = 9
	MetaProgress.best_time_attack_ms = 1000
	MetaProgress.book = {"bless": 3}
	var title: Title = TITLE.instantiate()
	add_child(title)
	title.press_name(0)
	title.press_name(1000)
	_check(title.press_name(3000) == 1, "a long gap starts the count again")
	title.press_name(3100)
	title.press_name(3200)
	_check((title.get_node("%WarningLabel") as Label).text.contains("あと2回"), "the warning starts from the third press")
	title.press_name(3300)
	_check(not title.get_node("%ResetDialog").visible, "four presses do not ask yet")
	title.press_name(3400)
	_check(title.get_node("%ResetDialog").visible, "five quick presses ask before resetting")
	title._close_reset()
	_check(MetaProgress.best_phase == 9, "cancelling keeps the data")
	for i in Title.RESET_PRESSES:
		title.press_name(5000 + i * 100)
	title._on_confirm_reset()
	_check(MetaProgress.book.is_empty() and MetaProgress.best_phase == 0 and MetaProgress.best_time_attack_ms == 0 and not MetaProgress.intro_seen,
		"confirming resets to a new save")
	_check(title.get_node("%ResetBody").text.begins_with("図鑑の記録、最高フェーズ、遊び方を見たか") and "自己ベスト" in title.get_node("%ResetBody").text, "the dialog says what the reset clears")
	MetaProgress.best_phase = 1
	MetaProgress.load_from_disk()
	_check(MetaProgress.best_phase == 0, "the reset is saved")
	_run_title_scene(title)
	_run_mouse_only(title)
	_run_tuning(title)
	title.queue_free()


## 数値設定（0059）。テストの固定値を初期値として控え、終わりに戻す。
func _run_tuning(title: Title) -> void:
	Tuning.save_path = TEST_TUNING_PATH
	Tuning.capture_defaults()
	# Rules の static var はすべて画面の行にある（Rules に足したら Tuning.ROWS にも足す）。
	var source := FileAccess.get_file_as_string("res://scripts/core/rules.gd")
	var regex := RegEx.create_from_string("(?m)^static var (\\w+)")
	var keys: Array[String] = []
	for row in Tuning.ROWS:
		keys.append(row.key.split(".")[0])
	var found_vars := regex.search_all(source)
	_check(found_vars.size() >= 14, "the test finds the Rules static vars")
	for found in found_vars:
		_check(keys.has(found.get_string(1)), "the tuning screen lists Rules.%s" % found.get_string(1))

	var phase := Rules.phase_seconds
	Tuning.set_value("phase_seconds", phase + 5.0)
	Tuning.set_value("dig_seconds.WOOD", 0.45)
	Tuning.set_value("pray_cost", 7.0)
	_check(Rules.phase_seconds == phase + 5.0 and Rules.dig_seconds[Rules.Block.WOOD] == 0.45 and Rules.pray_cost == 7,
		"tuning changes Rules at once")
	_check(Tuning.changed_keys() == ["phase_seconds", "pray_cost", "dig_seconds.WOOD"], "tuning lists the changed values")
	_check(Tuning.export_text().contains("dig_seconds.WOOD") and Tuning.export_text().contains("0.45"), "tuning exports the changed values")
	_check(Tuning.save(), "tuning saves")
	Tuning.reset_all()
	_check(Tuning.changed_keys().is_empty() and Rules.phase_seconds == phase and Tuning.export_text() == "", "reset all goes back to the defaults")
	Tuning.load_saved()
	_check(Tuning.changed_keys().size() == 3 and Rules.dig_seconds[Rules.Block.WOOD] == 0.45, "saved values come back")
	Tuning.reset("pray_cost")
	_check(Tuning.changed_keys().size() == 2, "a single row goes back")
	Tuning.reset_all()

	# 初期値が変わった行、下限より小さい値、知らない名前は読まない。
	var file := FileAccess.open(TEST_TUNING_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"phase_seconds": {"value": 99.0, "default": 12345.0},
		"player_speed": {"value": -5.0, "default": Rules.player_speed},
		"rush_rate": {"value": 3.0, "default": Rules.rush_rate},
		"music_pause_db": {"value": 5.0, "default": Rules.music_pause_db},
		"unknown": {"value": 1.0, "default": 1.0},
	}))
	file.close()
	Tuning.load_saved()
	_check(Tuning.changed_keys() == ["rush_rate"], "stale, out of range and unknown saved values are dropped")
	Tuning.reset_all()

	Tuning.set_value("freeze_thaw_ratio", Rules.freeze_start_ratio + 0.1)
	_check(Tuning.check_note("freeze_start_ratio") != "" and Tuning.check_note("rush_rate") == "", "a broken rule shows a note")
	Tuning.reset_all()

	# Shift＋ロゴで開き、初期化の回数は数えない。
	title.press_name(100000)
	_check(title.press_name(100100, true) == 1 and title.tuning.visible, "shift-clicking the logo opens tuning without counting")
	var row: Dictionary = title.tuning.rows["player_speed"]
	row.spin.value = Rules.player_speed + 50.0
	_check(Tuning.is_changed("player_speed") and not row.reset.disabled, "the screen changes Rules")
	var band: TuningBand = title._band
	band.refresh()
	_check(band.shown and title.get_node("Top").offset_top > 10.0 and title.get_node("%VersionLabel").offset_top == 10.0 + TuningBand.HEIGHT,
		"the red band shows and the title and its version move below it")
	row.reset.pressed.emit()
	band.refresh()
	_check(not Tuning.is_changed("player_speed") and not band.shown, "the row resets and the band goes away")
	_check(title.tuning._deck_box.get_child_count() == 0, "tuning opened from the title has no deck (0111)")
	title.tuning.close()
	_check(not title.tuning.visible, "tuning closes")

	# ラン中: 閉じたら移動速度を掛け直す。帯が出ると HUD の右上が下がる。
	var mining := _start({"move": 2})
	Tuning.set_value("player_speed", Rules.player_speed + 40.0)
	mining.apply_tuning()
	_check(is_equal_approx(mining.get_node("%Player").speed, Rules.player_speed * Cards.move_speed(mining.cards)), "closing tuning in a run applies the move speed")
	var top_right: Control = mining.get_node("%Hud/TopRight")
	var before := top_right.offset_top
	mining.get_node("%Hud").shift_for_band(true)
	_check(top_right.offset_top == before + TuningBand.HEIGHT, "the band pushes the HUD down")
	mining.queue_free()
	Tuning.reset_all()
	Tuning.defaults.clear()


## タイトルの場面: ロゴが出て、鉱夫が積んだブロックを掘って壊し、片が焚き火へ流れ込み、ブロックが落ちて戻る（0089）。
func _run_title_scene(title: Title) -> void:
	var logo := (title.get_node("%NameButton") as Button).icon
	_check(logo != null and logo.get_width() > 0, "the title shows the logo")
	var scene: TitleScene = title.get_node("%Scene")
	scene.set_process(false)
	var fire: Campfire = title.get_node("Scene/Campfire")
	_check(fire.lit and not title.has_node("Top/Tagline"), "the title keeps its fire and drops the tagline")
	var wood: Dictionary = scene.stacks[0]
	_check(scene.miner_x == TitleScene.MINER_X and scene.pieces.is_empty(), "the miner starts left of the wood and nothing flies yet")
	_title_steps(scene, 0.05)
	_check(scene.digging == wood and wood.strikes == 0 and scene.swing > 0.0 and scene.pieces.is_empty(), "the miner swings the pickaxe at the wood")
	_title_steps(scene, Player.SWING_SECONDS * 0.6)
	_check(wood.strikes == 1 and not wood.gone, "each strike adds a crack")
	_title_steps(scene, Player.SWING_SECONDS * 2.0)
	_check(wood.gone and scene.pieces.size() == 1 and scene.pieces[0].positions().size() == Shards.COUNT, "the third strike breaks the wood into 24 shards")
	var first: Shards = scene.pieces[0]
	_check(not first.is_processing(), "only the title moves its pieces, so they fly at the game's speed")
	fire._bump = 0.0
	_title_steps(scene, 0.1)
	_check(scene.digging.is_empty() and scene.miner_x > TitleScene.MINER_X, "the miner walks on through the broken wood")
	_title_steps(scene, Shards.FLY_SECONDS)
	_check(fire._bump > 0.0 and not fire.pop.visible, "a landing piece makes the fire jump without a number")
	_title_steps(scene, Shards.LAST_SECONDS)
	_check(not scene.pieces.has(first), "a piece disappears when it reaches the fire")
	# 木の列を通り過ぎてから待って落ちてくる。
	_title_until(scene, func() -> bool: return scene.miner_x >= wood.cell.x * Board.CELL + Board.CELL)
	_title_steps(scene, TitleScene.RETURN_WAIT + TitleScene.FALL_SECONDS)
	_check(not wood.gone, "the wood falls back after the miner has passed")
	# 右の積み: 金を壊し、同じ列はダイヤ・石の順。
	var gold: Dictionary = scene.stacks[1]
	var stone: Dictionary = scene.stacks[2]
	var diamond: Dictionary = scene.stacks[3]
	_title_until(scene, func() -> bool: return gold.gone)
	_title_until(scene, func() -> bool: return not scene.digging.is_empty())
	_check(scene.digging == diamond, "the upper block of a column is dug first")
	_title_until(scene, func() -> bool: return stone.gone)
	_check(gold.gone and gold.fall < 0.0, "the gold waits for the miner to pass its column")
	_title_until(scene, func() -> bool: return stone.fall >= 0.0)
	_check(diamond.fall < 0.0 and diamond.gone, "the diamond waits for the stone to land")
	_title_until(scene, func() -> bool: return not stone.gone)
	_title_steps(scene, 1.0 / 60.0)
	_check(diamond.fall >= 0.0, "the diamond falls once the stone has landed")
	# 右端から出て、左端から入り直す。
	_title_until(scene, func() -> bool: return scene.miner_x < 0.0)
	_check(scene.miner_x <= -scene.size.x / 2.0 - TitleScene.MINER_SIZE.x + TitleScene.WALK_SPEED / 60.0, "the miner leaves on the right and comes back from the left")
	_check(scene.stacks.all(func(stack: Dictionary) -> bool: return not stack.gone), "every block is back before the miner returns")
	# 2周目は、左端の銅から掘る（開いたときの鉱夫は銅と木の間にいる）。
	var copper: Dictionary = scene.stacks[4]
	_title_until(scene, func() -> bool: return not scene.digging.is_empty())
	_check(scene.digging == copper, "coming back, the miner digs the copper at the left end first")
	_title_until(scene, func() -> bool: return scene.digging == wood)
	_check(scene.miner_x == TitleScene.MINER_X, "the miner stops at the wood again")
	title.get_node("%SettingsButton").pressed.emit()
	title._process(0.0)
	_check(scene.muted, "the title keeps quiet while a window is open")
	title._close_settings()
	title._process(0.0)
	_check(not scene.muted, "the title sounds again once the window closes")


## タイトルの場面を 1/60 秒ずつ進める。
func _title_steps(scene: TitleScene, seconds: float) -> void:
	for i in ceili(seconds * 60.0):
		scene.step(1.0 / 60.0)


## 条件がそろうまでタイトルの場面を進める（30 秒で打ち切る）。
func _title_until(scene: TitleScene, done: Callable) -> void:
	for i in 1800:
		if done.call():
			return
		scene.step(1.0 / 60.0)
	_check(false, "the title scene got stuck")


## ボタンはテーマの枠になる（0058）。ボタン・カード・スライダーはキーボードの選択を取らず、点滅もない（0083）。
func _run_mouse_only(title: Title) -> void:
	var play: Button = title.get_node("%PlayButton")
	var theme: Theme = load("res://assets/theme.tres")
	_check(play.get_theme_stylebox("normal") == theme.get_stylebox("normal", "Button"), "buttons use the project theme")
	_check(_keys(title.get_node("HowTo")) == ["WASD", "↑←↓→", "Esc"], "title key chips")
	var normal: Image = theme.get_stylebox("normal", "Button").texture.get_image()
	var hover: Image = theme.get_stylebox("hover", "Button").texture.get_image()
	_check(normal.get_pixel(6, 0).get_luminance() > normal.get_pixel(6, 11).get_luminance()
		and normal.get_pixel(6, 6).get_luminance() < 0.3, "light upper edge, darker lower edge and dark fill")
	_check(hover.get_pixel(6, 6).get_luminance() > normal.get_pixel(6, 6).get_luminance() + 0.1, "hovering lightens the fill")
	_check(not theme.has_stylebox("focus", "Button") and not has_node("/root/FocusBlink"), "there is no focus frame and no blink")
	var buttons := title.find_children("*", "BaseButton", true, false)
	_check(buttons.size() >= 6 and buttons.all(func(button: BaseButton) -> bool: return button.focus_mode == Control.FOCUS_NONE),
		"no title button takes the keyboard focus")
	play.grab_focus()
	_check(get_viewport().gui_get_focus_owner() == null, "a button cannot be chosen even when asked")
	var made := Button.new()
	add_child(made)
	_check(made.focus_mode == Control.FOCUS_NONE, "buttons made in code take no focus either")
	made.free()
	var zukan: Control = ZUKAN.instantiate()
	add_child(zukan)
	var tile: Button = zukan.get_node("%Sections").find_children("*", "CardView", true, false)[0]
	_check(tile.has_theme_stylebox_override("normal") and tile.focus_mode == Control.FOCUS_NONE,
		"zukan tiles keep their rarity frame and take no focus")
	zukan.queue_free()


func _run_cards() -> void:
	# N の延長・軽い足取りは Lv+1 で効く（0119）。
	var mining := _start({"time": 3, "move": 5, "bless": 2})
	_check(mining.time_left == 14.0, "extension adds to the phase time")
	_check(is_equal_approx(mining.get_node("%Player").speed, Rules.player_speed * 1.6), "light steps speed up the player")
	# 一時停止は持っている能力のアイコンを R → N の順に並べ、角に Lv。重ねると吹き出しに名前と効果（0077）。
	var menu: PauseMenu = mining.get_node("%PauseMenu")
	var icons := mining.get_node("%AbilityList").get_children()
	_check(icons.map(func(icon: Node) -> String: return icon.get_meta("id")) == ["bless", "move", "time"]
		and icons[0].texture == CardView.icon_for("bless") and icons[1].get_node("Level").text == "Lv5",
		"the pause window lines up the ability icons from the rarest, with their level")
	_check(not menu.tip.visible, "no tip shows until the mouse is on an icon")
	icons[0].mouse_entered.emit()
	var tip_text: Array = menu.tip.get_child(0).get_children().map(func(label: Control) -> String: return label.text)
	_check(menu.tip.visible and tip_text == ["R　祝福 Lv2", Cards.describe("bless", 2)]
		and menu.tip.get_child(0).get_child(0).get_theme_color("font_color") == Pray.RARITY_COLORS["R"],
		"hovering an icon shows its name, level and effect in the rarity colour")
	icons[0].mouse_exited.emit()
	_check(not menu.tip.visible, "the tip goes away with the mouse")
	var window: Control = mining.get_node("%Window")
	menu.open()
	_check(window.theme_type_variation == &"Dialog" and window.custom_minimum_size == Vector2(480, 300)
		and is_equal_approx(menu.get_node("Dim").color.a, 0.5) and menu.settings.get_parent() == window and window.scale.x < 1.0,
		"the pause is a window over a half-dark board, holds the settings and swells as it opens")
	menu.hide()
	get_tree().paused = false
	mining.add_heat(Rules.target_heat(1))
	_check(mining.time_left == 14.0, "extension also applies to the next phase")
	var board: Board = mining.get_node("%Board")
	board.setup(1)
	var cell := _block_cell(board, 5)
	mining.step(0.25, Vector2.ZERO, cell)
	_check(mining.get_node("%Flying").get_child_count() == 3, "blessing sends 1 + level pieces")
	await get_tree().create_timer(Mining.FLY_SECONDS + 2 * Mining.PIECE_DELAY + 0.2).timeout
	_check(mining.heat == 3.0, "each blessed piece carries the full heat")
	mining.queue_free()

	mining = _start({"spark": 1}, func(_chance: float) -> bool: return true)
	board = mining.get_node("%Board")
	board.setup(1)
	mining.step(0.25, Vector2.ZERO, _block_cell(board, 5))
	_check(mining.get_node("%Flying").get_child_count() == 2, "a spark flies with the piece")
	var spark: Shards = mining.get_node("%Flying").get_child(1)
	_check(spark.positions().size() == 9, "the spark breaks into 9 orange shards")
	await get_tree().create_timer(Mining.FLY_SECONDS + Mining.SPARK_DELAY + 0.2).timeout
	_check(mining.heat == 1.0 + Cards.SPARK_HEAT, "a spark adds its heat")
	mining.queue_free()

	mining = _start({"range": 2, "mspd": 5})
	board = mining.get_node("%Board")
	board.setup(1)
	cell = _block_cell(board, 5)
	var beyond := cell + Vector2i(1, 0)
	var beyond_block := board.block_at(beyond)
	mining.step(0.11, Vector2.ZERO, cell - Vector2i(1, 0))
	_check(board.block_at(cell) == Rules.Block.EMPTY, "the range digs a block next to an empty cursor cell, faster with digging speed")
	_check(board.block_at(beyond) == beyond_block, "the range stops at its shape")
	mining.queue_free()

	for always in [true, false]:
		mining = _start({"chain": 1}, func(_chance: float) -> bool: return always)
		board = mining.get_node("%Board")
		board.setup(1)
		var pair := _same_pair(board)
		mining.step(0.25, Vector2.ZERO, pair[0])
		var chained := board.block_at(pair[1]) == Rules.Block.EMPTY
		_check(chained == always, "a chain breaks the same block next door only when it rolls")
		mining.queue_free()

	Rules.dig_seconds = {Rules.Block.WOOD: 100.0, Rules.Block.STONE: 100.0, Rules.Block.COPPER: 100.0, Rules.Block.GOLD: 100.0, Rules.Block.DIAMOND: 100.0, Rules.Block.HARD: 100.0}
	mining = _start({"streak": 1, "crush": 5})
	board = mining.get_node("%Board")
	_check(is_equal_approx(board.dig_seconds(Rules.Block.STONE), 28.0), "stone crusher shortens stone")
	var crushed := _start({"crushd": 5})
	var crushed_board: Board = crushed.get_node("%Board")
	_check(is_equal_approx(crushed_board.dig_seconds(Rules.Block.DIAMOND), 40.0) and is_equal_approx(crushed_board.dig_seconds(Rules.Block.STONE), 100.0),
		"a diamond crusher shortens only diamond")
	crushed.queue_free()
	board.setup(1)
	cell = _block_cell(board, 5)
	for i in 3:
		mining.step(1.0, Vector2.ZERO, cell)
	_check(is_equal_approx(mining.dig_rate(), 1.15), "streak speeds up digging while digging")
	mining.time_left = 100.0
	mining.step(16.0, Vector2.ZERO, cell)
	_check(is_equal_approx(mining.dig_rate(), 1.95), "streak is below its cap at 19 seconds")
	mining.step(1.0, Vector2.ZERO, cell)
	_check(is_equal_approx(mining.dig_rate(), 2.0), "streak reaches its cap at 20 seconds")
	mining.step(1.0, Vector2.ZERO, cell)
	_check(is_equal_approx(mining.dig_rate(), 2.0), "streak stops at its cap")
	mining.step(0.5, Vector2.ZERO, Mining.NO_CELL)
	_check(is_equal_approx(mining.dig_rate(), 1.0), "streak resets after a pause")
	mining.queue_free()
	Rules.dig_seconds = {Rules.Block.WOOD: 0.2, Rules.Block.STONE: 0.2, Rules.Block.COPPER: 0.2, Rules.Block.GOLD: 0.2, Rules.Block.DIAMOND: 0.2, Rules.Block.HARD: 0.2}

	await _run_hard()
	await _run_corridor()
	_run_slide()
	_run_push()
	_run_rush()
	_run_range_outline()
	_run_freeze()
	_run_warning()
	_run_autopause()
	await _run_pray_layout()
	await _run_pause_button()
	await _run_sr()
	await _run_ssr()

	Rules.base_scroll_speed = 100.0
	mining = _start({"wind": 5})
	mining.step(0.1, Vector2.ZERO, Mining.NO_CELL)
	_check(is_equal_approx(mining.scroll_x, 8.2), "tailwind slows the scroll")
	mining.queue_free()
	Rules.base_scroll_speed = 0.0


## カーソルの周りの採掘範囲を外周の線1本で囲む（#189）。
func _run_range_outline() -> void:
	var at := Vector2i(10, 2)
	_check(_band_matches(Effects.perimeter([at]), [at]), "one cell is framed on its four sides")
	var cross: Array[Vector2i] = []
	for offset in Cards.range_shape({"range": 2}):
		cross.append(at + offset)
	_check(_band_matches(Effects.perimeter(cross), cross), "the cross is framed only on its outer edges, corners filled, nothing drawn twice")
	var pierced: Array[Vector2i] = []
	for offset in Cards.range_shape({"range": 2, "pierce": 1}):
		pierced.append(at + offset)
	_check(_band_matches(Effects.perimeter(pierced), pierced), "pierce stretches the frame to the right")

	var mining := _start()
	var effects: Effects = mining.get_node("%Effects")
	mining.step(0.01, Vector2.ZERO, at)
	_check(effects.range_outline == Effects.perimeter([at]), "with no cards the cursor's one cell is framed")
	mining.step(0.01, Vector2.ZERO, Mining.NO_CELL)
	_check(effects.range_outline.is_empty(), "no frame while the cursor is over the HUD")
	mining.queue_free()

	mining = _start({"range": 2, "pierce": 1})
	effects = mining.get_node("%Effects")
	mining.step(0.01, Vector2.ZERO, at)
	_check(effects.range_outline == Effects.perimeter(pierced), "range and pierce widen the frame")
	# 上の端の行では、盤面の外にかかる行を切って囲む。
	var top := Vector2i(10, 0)
	var clipped: Array[Vector2i] = []
	for offset in Cards.range_shape({"range": 2, "pierce": 1}):
		if offset.y >= 0:
			clipped.append(top + offset)
	mining.step(0.01, Vector2.ZERO, top)
	_check(effects.range_outline == Effects.perimeter(clipped), "the frame is cut at the top of the board")
	var bottom := Vector2i(10, ColumnGenerator.ROWS - 1)
	clipped.clear()
	for offset in Cards.range_shape({"range": 2, "pierce": 1}):
		if offset.y <= 0:
			clipped.append(bottom + offset)
	mining.step(0.01, Vector2.ZERO, bottom)
	_check(effects.range_outline == Effects.perimeter(clipped), "the frame is cut at the bottom of the board")
	mining.queue_free()

	# ドリルラッシュ中は水色の枠と白い線の両方を出す。
	mining = _start({"drill": 1})
	effects = mining.get_node("%Effects")
	mining._drill_left = 4.0
	mining.step(0.01, Vector2.ZERO, at)
	_check(not effects.outline.is_empty() and effects.range_outline == Effects.perimeter([at]), "during a drill rush both frames show")
	mining.queue_free()


## rects が cells の形の内側の太さ RANGE_WIDTH の帯をちょうど1回ずつ塗るか（外周の辺だけで、重なりも穴もない）。
func _band_matches(rects: Array[Rect2], cells: Array[Vector2i]) -> bool:
	var width := int(Effects.RANGE_WIDTH)
	var box := Rect2i(cells[0] * Board.CELL, Vector2i.ZERO)
	for cell in cells:
		box = box.merge(Rect2i(cell * Board.CELL, Vector2i(Board.CELL, Board.CELL)))
	for x in range(box.position.x - 1, box.end.x + 1):
		for y in range(box.position.y - 1, box.end.y + 1):
			var band := false
			# 形の中の点で、width 以内の近さに形の外の点があれば帯。
			if cells.has(Vector2i((Vector2(x, y) / Board.CELL).floor())):
				for i in range(-width, width + 1):
					for j in range(-width, width + 1):
						band = band or not cells.has(Vector2i((Vector2(x + i, y + j) / Board.CELL).floor()))
			var hits := rects.filter(func(rect: Rect2) -> bool: return rect.has_point(Vector2(x, y) + Vector2(0.5, 0.5))).size()
			if hits != (1 if band else 0):
				return false
	return true


## 画面の左端がキャラを押す（0050）。盤面は始めの3列のあとを空けるか、壁を置いて確かめる。
func _run_push() -> void:
	var mining: Mining
	var player: Player
	# 24px/s は位置が float32 で丸められる速さ（前はここで押す繰り返しが終わらなかった）。
	for speed in [60.0, 24.0]:
		Rules.base_scroll_speed = speed
		mining = _start()
		_wall(mining, [])
		player = mining.get_node("%Player")
		var pinned := false
		for i in 300:
			mining.step(1.0 / 60.0, Vector2.ZERO, Mining.NO_CELL)
			pinned = pinned or player.pinned
		_check(_result.is_empty() and player.position.x - Player.SIZE.x / 2.0 >= mining.scroll_x - 0.01,
			"an open way ahead lets the scroll push the player along at %d px/s" % speed)
		_check(not pinned and player.modulate == Color.WHITE, "being pushed alone shows nothing at %d px/s" % speed)
		mining.queue_free()
	Rules.base_scroll_speed = 60.0

	mining = _start()
	_wall(mining, [])
	player = mining.get_node("%Player")
	for i in 120:
		mining.step(1.0 / 60.0, Vector2.LEFT, Mining.NO_CELL)
	_check(_result.get("cause") == Mining.Cause.CAUGHT, "walking left out of the screen is still caught")
	mining.queue_free()

	# 右を入れていても押す。スクロールをキャラより速くして、押されなければ追いつかれるようにする。
	Rules.base_scroll_speed = Rules.player_speed * 3.0
	mining = _start()
	_wall(mining, [])
	for i in 60:
		mining.step(1.0 / 60.0, Vector2.RIGHT, Mining.NO_CELL)
	_check(_result.is_empty(), "the scroll pushes a player who is walking right")
	mining.queue_free()
	Rules.base_scroll_speed = 60.0

	# 押されて壁に当たったとき、上下の入力があれば通り道への補助は効かず、入力どおり動く。
	mining = _start()
	_wall(mining, [4], 2)
	player = mining.get_node("%Player")
	player.position.y += 10.0
	# 左端を、押すと壁（x 128）に当たる所まで進める。追いつかれる前の数フレームだけ見る。
	mining.scroll_x = 4 * Board.CELL - 10.0
	var before_y := player.position.y
	for i in 6:
		mining.step(1.0 / 60.0, Vector2.DOWN, Mining.NO_CELL)
	_check(_result.is_empty() and player.position.y > before_y + 5.0, "an up or down input turns off the slide while pushed")
	mining.queue_free()

	mining = _start()
	_wall(mining, [4])
	player = mining.get_node("%Player")
	var blinked := false
	# 左端が体の左端（x 112）に届くのは約 1.87 秒、右端（x 128）を過ぎるのは約 2.13 秒。
	for i in 125:
		mining.step(1.0 / 60.0, Vector2.ZERO, Mining.NO_CELL)
		blinked = blinked or (player.pinned and player.modulate == Player.PINNED_COLOR)
	_check(blinked, "a player pinned against a wall blinks red")
	# 左を入れるとすぐ追いつかれるので、1フレームだけ入れて点滅が続くかを見る。
	var blink_time := player._pinned_time
	mining.step(1.0 / 60.0, Vector2.LEFT, Mining.NO_CELL)
	_check(_result.is_empty() and player.pinned and player._pinned_time > blink_time, "a pinned player keeps blinking while pressing left")
	_check(player.position.x + Player.SIZE.x / 2.0 <= 4 * Board.CELL and not player._blocked(player.position, mining.get_node("%Board")),
		"the push stops in front of the wall")
	for i in 60:
		mining.step(1.0 / 60.0, Vector2.ZERO, Mining.NO_CELL)
	_check(_result.get("cause") == Mining.Cause.CAUGHT, "a pinned player is caught")
	mining.queue_free()

	# 列 4 を行 2 だけ空けた壁。キャラは行 2 の真ん中から 10px 下にいる（行 2 と 3 にまたがる）。
	mining = _start()
	_wall(mining, [4], 2)
	player = mining.get_node("%Player")
	player.position.y += 10.0
	for i in 180:
		mining.step(1.0 / 60.0, Vector2.ZERO, Mining.NO_CELL)
	_check(_result.is_empty() and player.position.x > 5 * Board.CELL, "a pushed player slides into the corridor")
	_check(not player.pinned and player.modulate == Color.WHITE, "the blinking stops once the push goes through")
	mining.queue_free()
	Rules.base_scroll_speed = 0.0


## 画面に全部見えている列にブロックがなければ急スクロール（0051）。
func _run_rush() -> void:
	var mining := _start()
	_wall(mining, [5])
	var board: Board = mining.get_node("%Board")
	var columns := floori(mining.get_viewport_rect().size.x / Board.CELL)
	_check(is_equal_approx(board.visible_block_ratio(), 1.0 / columns), "the ratio counts blocks in the fully visible columns")
	board.scroll_to(16.0, mining.get_viewport_rect().size.x)
	_check(is_equal_approx(board.visible_block_ratio(), 1.0 / (columns - 1)), "a partly visible column is not counted")
	mining.queue_free()

	Rules.base_scroll_speed = 24.0
	Rules.rush_rate = 6.0
	mining = _start()
	# 全部見えている列は空。列 30 の壁が全部見えたら（左端が 31×32 − 画面の幅を過ぎたら）元に戻る。
	_wall(mining, [30])
	var enters := 31 * Board.CELL - mining.get_viewport_rect().size.x
	mining.step(1.0 / 60.0, Vector2.ZERO, Mining.NO_CELL)
	_check(mining._rush > 1.0 and mining._rush < 6.0, "the rush speeds up smoothly")
	for i in 30:
		mining.step(1.0 / 60.0, Vector2.ZERO, Mining.NO_CELL)
	_check(is_equal_approx(mining._rush, 6.0), "an empty screen scrolls six times faster")
	_check(mining.get_node("%Hud")._scroll_label.text == "×1.00", "the HUD rate leaves the rush out")
	while mining.scroll_x < enters and _result.is_empty():
		mining.step(1.0 / 60.0, Vector2.ZERO, Mining.NO_CELL)
	mining.step(1.0 / 60.0, Vector2.ZERO, Mining.NO_CELL)
	mining.step(1.0 / 60.0, Vector2.ZERO, Mining.NO_CELL)
	_check(mining._rush > 1.0 and mining._rush < 6.0, "the rush slows down smoothly once blocks come in")
	for i in 30:
		mining.step(1.0 / 60.0, Vector2.ZERO, Mining.NO_CELL)
	_check(is_equal_approx(mining._rush, 1.0) and _result.is_empty(), "the scroll is back to normal and the player was pushed along")
	mining.queue_free()

	# 氷結で止まっている間は急スクロールを上げず、明けてから上げる。
	mining = _start({"freeze": 5})
	_wall(mining, [])
	# 氷結が明けるまでに制限時間（テストでは10秒）が尽きないようにする。
	mining.time_left = 100.0
	mining.step(Cards.freeze_interval({"freeze": 5}) + 0.01, Vector2.ZERO, Mining.NO_CELL)
	var frozen_at := mining.scroll_x
	for i in 60:
		mining.step(1.0 / 60.0, Vector2.ZERO, Mining.NO_CELL)
	_check(mining.scroll_x == frozen_at and is_equal_approx(mining._rush, 1.0), "a stopped scroll does not rush")
	while mining.scroll_x == frozen_at and _result.is_empty():
		mining.step(1.0 / 60.0, Vector2.ZERO, Mining.NO_CELL)
	_check(mining._rush > 1.0 and mining._rush < 6.0, "the rush starts again after the stop")
	mining.queue_free()

	# 不死鳥の復活のあとの停止の間も上げない。
	mining = _start({"phoenix": 1})
	_wall(mining, [])
	mining._revive_caught()
	frozen_at = mining.scroll_x
	for i in 60:
		mining.step(1.0 / 60.0, Vector2.ZERO, Mining.NO_CELL)
	_check(mining.scroll_x == frozen_at and is_equal_approx(mining._rush, 1.0), "the stop after a revive does not rush")
	mining.queue_free()
	Rules.rush_rate = 1.0
	Rules.base_scroll_speed = 0.0


## 氷結は画面のブロックが一定割合あるときだけ止め、減ったらすぐ解く（0052）。
func _run_freeze() -> void:
	Rules.base_scroll_speed = 1.0
	Rules.freeze_start_ratio = 0.5
	Rules.freeze_thaw_ratio = 0.2
	var cards := {"freeze": 5}
	var mining := _start(cards)
	mining.time_left = 100.0
	# 列 5 だけの壁は 1/20 ほどで、起動のボーダーより少ない。
	_wall(mining, [5])
	mining.step(Cards.freeze_interval(cards) + 0.01, Vector2.ZERO, Mining.NO_CELL)
	mining.step(0.5, Vector2.ZERO, Mining.NO_CELL)
	_check(mining._freeze_left <= 0.0, "a freeze waits while few blocks are on screen")
	var full := []
	for x in range(4, 40):
		full.append(x)
	_wall(mining, full)
	mining._streak = 3.0
	mining._idle = 0.0
	mining.step(1.0 / 60.0, Vector2.ZERO, Mining.NO_CELL)
	_check(mining._streak == 0.0, "freeze resets streak")
	var frozen_at := mining.scroll_x
	_check(mining._freeze_left > 0.0, "a waiting freeze starts as soon as the blocks reach the border")
	_check(is_equal_approx(mining._freeze_wait, Cards.freeze_interval(cards)), "the next freeze is counted from when it started")
	for i in 3:
		mining.step(0.01, Vector2.ZERO, Vector2i(5, 1))
	_check(mining._streak > 0.025, "digging builds streak during freeze")
	mining.step(0.5, Vector2.ZERO, Mining.NO_CELL)
	_check(mining.scroll_x == frozen_at, "the freeze stops the scroll")
	# 解くボーダー（20%）と起動のボーダー（50%）のあいだ（6列 / 20列 = 30%）では解けない。
	_wall(mining, [4, 5, 6, 7, 8, 9])
	mining.step(1.0 / 60.0, Vector2.ZERO, Mining.NO_CELL)
	mining.step(0.1, Vector2.ZERO, Mining.NO_CELL)
	_check(mining._freeze_left > 0.0 and mining.scroll_x == frozen_at, "a freeze holds while the blocks stay between the borders")
	# 掘って画面のブロックが解くボーダーより減った。
	_wall(mining, [5])
	mining.step(1.0 / 60.0, Vector2.ZERO, Mining.NO_CELL)
	mining.step(0.1, Vector2.ZERO, Mining.NO_CELL)
	_check(mining._freeze_left <= 0.0 and mining.scroll_x > frozen_at, "a freeze thaws at once when the blocks fall below the border")
	mining.queue_free()

	# 復活のあとの停止は割合で解けない。氷結と並んで数え、解けるのは氷結だけ。
	mining = _start(cards)
	mining.time_left = 100.0
	_wall(mining, full)
	mining.step(Cards.freeze_interval(cards) + 0.01, Vector2.ZERO, Mining.NO_CELL)
	mining._streak = 3.0
	mining._revive_caught()
	_check(mining._streak == 0.0, "revival stop resets streak")
	for i in 3:
		mining.step(0.01, Vector2.ZERO, Vector2i(12, 1))
	_check(mining._streak > 0.025, "digging builds streak during revival stop")
	_wall(mining, [])
	mining.step(1.0 / 60.0, Vector2.ZERO, Mining.NO_CELL)
	frozen_at = mining.scroll_x
	mining.step(0.5, Vector2.ZERO, Mining.NO_CELL)
	_check(mining._freeze_left <= 0.0 and mining.scroll_x == frozen_at, "the revive stop does not thaw with the blocks")
	mining.step(Mining.REVIVE_FREEZE_SECONDS, Vector2.ZERO, Mining.NO_CELL)
	mining.step(0.1, Vector2.ZERO, Mining.NO_CELL)
	_check(mining.scroll_x > frozen_at, "the scroll comes back after the revive stop")
	mining.queue_free()
	Rules.freeze_start_ratio = 0.0
	Rules.freeze_thaw_ratio = 0.0
	Rules.base_scroll_speed = 0.0


## PRAY はデッキ2段分の下に置き、もらった灰は灰の数の真上に浮かべる（0130）。
func _run_pray_layout() -> void:
	var mining := _start()
	var hud: Hud = mining.get_node("%Hud")
	var deck := hud.deck_view
	var button := hud.pray_button
	var plus := hud.pray_plus_button
	hud.pray_ash.show_value(9999)
	plus.show()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(button.size == Vector2(100, 44) and plus.size == button.size and plus.position == button.position + Vector2(104, 0),
		"PRAY and PRAY+ sit four pixels apart")
	for b: Button in [button, plus]:
		var column: VBoxContainer = b.get_child(0)
		_check(column.get_combined_minimum_size().x <= b.size.x, "PRAY rows fit with four digits and the guarantee label (%s)" % column.get_combined_minimum_size())
	var slots: Array[String] = [""]
	hud.show_deck(slots, {})
	var origin := button.position
	_check(origin.x == deck.position.x + deck.slot_rect(slots.size()).position.x and origin.y == 108.0,
		"PRAY aligns with hold and leaves room for two rows")
	slots.resize(10)
	hud.show_deck(slots, {})
	_check(button.position == origin and button.position.y == deck.get_rect().end.y + 4.0,
		"ten slots leave four pixels above PRAY without moving it")
	hud.shift_for_band(true)
	_check(button.size.y == 40 and plus.size == button.size and plus.get_rect().end.y == 168, "both buttons shrink above the board")
	_check(button.position.y == origin.y + 20.0 and button.get_rect().end.y <= Mining.BOARD_TOP,
		"the tuning band shifts PRAY down above the board")
	hud.shift_for_band(false)
	for heat in [57, 1234]:
		hud.show_state(heat, 2000 if heat > 1000 else 100, 30, 30, 1, 1.0)
		hud._count_heat(1.0)
		var text_rect := hud._heat_label.get_rect().merge(hud._goal_label.get_rect()).merge(hud._heat_fx.bar_rect.grow(2))
		_check(text_rect.end.y <= Mining.BOARD_TOP, "the resting heat display clears the board")
		hud.float_ash(12)
		var gain: AshCount = hud.get_child(-1)
		_check(gain.get_rect().end.y == button.position.y - 4.0
			and gain.get_global_rect().get_center().x == hud.pray_ash.get_global_rect().get_center().x
			and Rect2(Vector2.ZERO, hud.size).encloses(gain.get_rect())
			and not gain.get_rect().intersects(text_rect),
			"ash %s floats above the ash count in PRAY %s on screen %s clear of heat %s" % [gain.get_rect(), button.get_rect(), hud.size, text_rect])
	slots.resize(13)
	hud.show_deck(slots, {})
	_check(button.position.y > origin.y and button.position.y == deck.get_rect().end.y + 4.0,
		"PRAY moves below the third row for thirteen slots")
	mining.queue_free()


## 右上の「II」を押すと一時停止を開く。ふだんは薄く、重ねると濃くなる。ゲームオーバーのあとは開かない（0085）。
func _run_pause_button() -> void:
	var mining := _start()
	var menu: PauseMenu = mining.get_node("%PauseMenu")
	var hud: Hud = mining.get_node("%Hud")
	var button := hud.pause_button
	var time_label: Label = mining.get_node("%TimeLabel")
	await get_tree().process_frame
	var top_right: Control = hud.get_node("TopRight")
	var rect := button.get_global_rect()
	var time_rect := time_label.get_global_rect()
	_check(rect.end.x == get_viewport().get_visible_rect().size.x - 8 and rect.position.y == 8,
		"the pause button sits 8px from the top-right corner")
	_check(top_right.offset_top == 44
		and absf(time_rect.position.y - (rect.end.y + Hud.PAUSE_BELOW_GAP)) <= 1 and absf(time_rect.end.x - rect.end.x) <= 1,
		"the time column starts 4px below the pause button and aligns with its right edge")
	_check(button.focus_mode == Control.FOCUS_NONE and is_equal_approx(button.modulate.a, Hud.PAUSE_ALPHA), "the pause button is faint and takes no focus")
	button.mouse_entered.emit()
	_check(button.modulate.a == 1.0, "hovering the pause button makes it solid")
	button.mouse_exited.emit()
	var top := button.offset_top
	hud.shift_for_band(true)
	_check(button.offset_top == top + TuningBand.HEIGHT, "the pause button moves down with the tuning band")
	_check(top_right.offset_top == 44 + TuningBand.HEIGHT, "the time column moves down with the tuning band")
	hud.shift_for_band(false)
	_check(button.offset_top == 8 and top_right.offset_top == 44, "the pause button and time column return when the band hides")
	var at := button.get_global_transform_with_canvas() * (button.size / 2.0)
	for pressed in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		click.position = at
		click.global_position = at
		get_viewport().push_input(click, true)
		await get_tree().process_frame
	_check(menu.visible and get_tree().paused, "clicking the pause button opens the pause menu")
	menu.hide()
	get_tree().paused = false
	mining._over = true
	button.pressed.emit()
	_check(not menu.visible and not get_tree().paused, "the pause button does nothing after the run is over")
	mining.queue_free()


## ゲームから離れたら一時停止し、フレームが跳んでも進めすぎない（0057）。
func _run_autopause() -> void:
	var mining := _start()
	var menu: PauseMenu = mining.get_node("%PauseMenu")
	mining.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(menu.visible and get_tree().paused, "leaving the game opens the pause menu")
	# close() は音を鳴らし、テストの終わりに鳴りかけの音が残るので、音なしで閉じる。
	menu.hide()
	get_tree().paused = false
	mining.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	_check(menu.visible and get_tree().paused, "leaving the window opens the pause menu")
	menu.hide()
	get_tree().paused = false
	mining._over = true
	mining.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not menu.visible and not get_tree().paused, "leaving after the run is over does not pause")
	get_tree().paused = false
	mining.queue_free()

	mining = _start()
	var before := mining.time_left
	mining._process(1.0)
	_check(is_equal_approx(before - mining.time_left, Rules.max_frame_seconds), "a long frame advances the run by the frame cap only")
	mining.queue_free()


func _run_warning() -> void:
	# テストのフェーズは 10秒なので、警告は 5秒・縁は 2.5秒にして、フェーズが進めば消えることを確かめる。
	Rules.warning_seconds = 5.0
	Rules.warning_edge_seconds = 2.5
	var mining := _start()
	var hud: Hud = mining.get_node("%Hud")
	var heat_label: Label = mining.get_node("%HeatLabel")
	var edge: WarningEdge = mining.get_node("%WarningEdge")
	var gauge: ProgressBar = mining.get_node("%TimeGauge")
	var origin := heat_label.position
	var normal := heat_label.get_theme_color("font_color")
	var border := hud._heat_fx.border
	mining.step(4.9, Vector2.ZERO, Mining.NO_CELL)
	_check(mining.warning_level() == 0 and mining._ticks == 0, "no warning while more than the warning seconds are left")
	# 残り秒数のゲージ（0113）: フェーズの始めの制限時間でいっぱい、減っていき、警告の間は赤い。
	_check(gauge.max_value == Rules.phase_seconds and is_equal_approx(gauge.value, mining.time_left)
		and hud._gauge_fill.bg_color != Hud.WARNING_COLOR, "the time gauge empties from the phase time and is not red before the warning")
	mining.step(0.2, Vector2.ZERO, Mining.NO_CELL)
	_check(mining.warning_level() == 1 and mining._ticks == 1, "the warning ticks as soon as it starts")
	_check(heat_label.get_theme_color("font_color").is_equal_approx(Hud.WARNING_COLOR) and hud._heat_fx.fill.is_equal_approx(Hud.WARNING_COLOR) and hud._heat_fx.border.is_equal_approx(Hud.WARNING_COLOR) and not edge.visible, "the first stage reddens the text without the edge")
	_check(hud._gauge_fill.bg_color == Hud.WARNING_COLOR, "the time gauge turns red during the warning")
	while mining.time_left > 0.05:
		mining.step(1.0 / 60.0, Vector2.ZERO, Mining.NO_CELL)
	# 間隔は 1秒から 0.25秒へ詰まる: 1 + ∫ dt / (0.25 + 0.15t) ≒ 10回。
	_check(mining._ticks >= 9 and mining._ticks <= 11, "the ticks speed up toward the end (%d)" % mining._ticks)
	_check(mining.warning_level() == 2 and edge.visible, "the edge shows in the last seconds")
	hud.tick()
	var pulsed := edge.strength
	hud._process(Hud.PULSE_SECONDS)
	_check(edge.strength < pulsed, "the edge pulses with the tick and fades")
	mining.add_heat(Rules.target_heat(1))
	_check(mining.warning_level() == 0, "the warning stops when the phase moves on")
	_check(heat_label.get_theme_color("font_color") == normal and hud._heat_fx.fill == normal and hud._heat_fx.border == border and heat_label.position == origin and not edge.visible,
		"the text and the edge go back at once")
	_check(gauge.value == gauge.max_value and hud._gauge_fill.bg_color != Hud.WARNING_COLOR, "the time gauge fills again at the next phase")
	var ticks: int = mining._ticks
	mining.step(0.5, Vector2.ZERO, Mining.NO_CELL)
	_check(mining._ticks == ticks, "no ticks after the warning stops")
	# 時の砂や不死鳥で残りが警告の秒数を超えたら止まる。
	mining.time_left = 3.0
	mining.step(0.01, Vector2.ZERO, Mining.NO_CELL)
	_check(mining._ticks == ticks + 1, "the warning ticks at once when it starts again")
	mining.time_left = Rules.warning_seconds + 1.0
	mining.step(0.01, Vector2.ZERO, Mining.NO_CELL)
	_check(mining.warning_level() == 0 and heat_label.get_theme_color("font_color") == normal and hud._heat_fx.fill == normal and hud._heat_fx.border == border, "the warning stops when time is added")
	mining.time_left = mining.time_full + 5.0
	mining.step(0.01, Vector2.ZERO, Mining.NO_CELL)
	_check(gauge.max_value == mining.time_full and gauge.value == gauge.max_value, "time above the phase time keeps the gauge full")
	mining.queue_free()
	# 延長はフェーズの始めの制限時間に入る。
	mining = _start({"time": 1})
	mining._refresh()
	gauge = mining.get_node("%TimeGauge")
	_check(gauge.max_value == Rules.phase_seconds + Cards.extra_seconds({"time": 1}) and gauge.value == gauge.max_value,
		"the time gauge is full with the extension at the run start")
	mining.queue_free()
	# フェーズの途中で入った延長は、次のフェーズのいっぱいに入る。
	mining = _start({})
	mining.cards["time"] = 1
	mining.add_heat(Rules.target_heat(1))
	mining._refresh()
	_check(mining.get_node("%TimeGauge").max_value == Rules.phase_seconds + Cards.extra_seconds({"time": 1}),
		"the time gauge counts an extension from mid-phase at the next phase")
	mining.queue_free()
	Rules.warning_seconds = 0.0
	Rules.warning_edge_seconds = 5.0


## 盤面を固定し、始めの列のあとを空けて、columns の列を壁にする（open_row の行だけ空ける）。
func _wall(mining: Mining, columns: Array, open_row := -1) -> void:
	var board: Board = mining.get_node("%Board")
	board.setup(1)
	for x in 40:
		board.block_at(Vector2i(x, 0))
		for row in ColumnGenerator.ROWS:
			var solid := x in columns and row != open_row
			board._columns[x][row] = Rules.Block.STONE if solid else Rules.Block.EMPTY


## 遠くまでスクロールしても、壁に接したキャラが下へ跳ばず、壁沿いに動ける（#191）。
func _run_scroll_teleport() -> void:
	var mining := _start()
	var board: Board = mining.get_node("%Board")
	var player: Player = mining.get_node("%Player")
	board.setup(1)
	board.block_at(Vector2i(18752, 0))
	for x in range(18745, 18751):
		for row in ColumnGenerator.ROWS:
			board._columns[x][row] = Rules.Block.STONE if x == 18750 else Rules.Block.EMPTY
	var delta := 1.0 / 60.0
	player.position = Vector2(599992, 80)
	for direction: Vector2 in [Vector2.RIGHT, Vector2.ZERO, Vector2.UP, Vector2.DOWN]:
		var start_y := player.position.y
		for frame in 30:
			var before_y := player.position.y
			player.move(direction, delta, board, 599000, 600640)
			_check(not player._blocked(player.position, board), "touching a distant wall does not overlap it")
			_check(player.position.y >= 15 and player.position.y <= 177, "the entire player stays inside the board")
			_check(absf(player.position.y - before_y) <= player.speed * delta + 0.5, "the player never jumps along the wall")
			if direction.y == 0:
				_check(player.position == Vector2(599992, 80), "pushing right or resting keeps the player against the wall")
		if direction.y != 0:
			_check((player.position.y - start_y) * direction.y >= 40, "the player walks along the wall in the requested direction")

	# わざと壁に重ねても、縦に動かないときは上下の縁へ寄せない。
	_wall(mining, [5])
	for direction: Vector2 in [Vector2.RIGHT, Vector2.ZERO]:
		player.position = Vector2(154, 80)
		player.move(direction, delta, board, 0, 640)
		_check(player.position.y == 80, "an overlap never snaps the player vertically without vertical motion")
	mining.queue_free()


## 列 5 を行 3 だけ空けた壁にして、通り道へ入る補助を確かめる。
func _run_corridor() -> void:
	var cases := [
		[102.0, Vector2.RIGHT, true, "a player 10px off the lane slides into the corridor"],
		[96.0, Vector2.RIGHT, false, "a player half a cell off does not slide"],
		# ほぼ横でもわずかに上向きなら斜めの入力。補助が効けば下の通り道へ滑り込んでしまう。
		[102.0, Vector2(1, -0.05).normalized(), false, "a diagonal input does not slide"],
	]
	for case: Array in cases:
		var mining := _start()
		var board: Board = mining.get_node("%Board")
		board.setup(1)
		for row in ColumnGenerator.ROWS:
			board.block_at(Vector2i(6, row))
			board._columns[5][row] = Rules.Block.EMPTY if row == 3 else Rules.Block.STONE
			board._columns[6][row] = Rules.Block.EMPTY if row == 3 else Rules.Block.STONE
		var player: Player = mining.get_node("%Player")
		player.position = Vector2(140.0, case[0])
		for i in 40:
			mining.step(0.025, case[1], Mining.NO_CELL)
		var entered := player.position.x > 5 * Board.CELL
		_check(entered == case[2] and not player._blocked(player.position, board), case[3])
		if case[2]:
			_check(player.position.y == 3.5 * Board.CELL, "the slide lines the player up with the lane")
		mining.queue_free()


## 通り道の補助の端（0047）。盤面を空にして、ブロックを置いたところだけを壁にする。
func _run_slide() -> void:
	var mining := _start()
	var board: Board = mining.get_node("%Board")
	var player: Player = mining.get_node("%Player")
	_check(player.position == Vector2(2.5, 2.5) * Board.CELL, "the player starts in the middle of a cell in the open columns")
	board.setup(1)
	for x in 40:
		board.block_at(Vector2i(x, 0))
		for row in ColumnGenerator.ROWS:
			board._columns[x][row] = Rules.Block.STONE if x == 5 and row != 3 else Rules.Block.EMPTY
	# 壁まで 1.2px（1フレームで進む 1.67px より短い）。前が壁の行なので、寄せたあとの位置では補助が効かない。
	player.position = Vector2(5 * Board.CELL - Player.SIZE.x / 2.0 - 1.2, 70.0)
	mining.step(1.0 / 60.0, Vector2.RIGHT, Mining.NO_CELL)
	_check(player.position.y == 70.0, "a wall ahead in the lane does not pull the player even before touching it")
	# 上へ進んで、横の壁の切れ目（列 3）の真ん中へ滑る。
	for x in 40:
		for row in ColumnGenerator.ROWS:
			board._columns[x][row] = Rules.Block.STONE if row == 1 and x != 3 else Rules.Block.EMPTY
	player.position = Vector2(3.5 * Board.CELL + 10.0, 100.0)
	for i in 40:
		mining.step(0.025, Vector2.UP, Mining.NO_CELL)
	# 体の幅は 16px なので、真ん中まで寄りきる前に通れる位置で上へ進む。
	var inside := player.position.x - Player.SIZE.x / 2.0 >= 3 * Board.CELL and player.position.x + Player.SIZE.x / 2.0 <= 4 * Board.CELL
	_check(inside and player.position.y < Board.CELL, "moving up slides into the gap above")
	# 画面の右端は壁ではないので、押しつけても補助は効かない。
	for x in 40:
		for row in ColumnGenerator.ROWS:
			board._columns[x][row] = Rules.Block.EMPTY
	player.position = Vector2(mining.scroll_x + mining._view_width() - Player.SIZE.x / 2.0, 70.0)
	for i in 10:
		mining.step(0.025, Vector2.RIGHT, Mining.NO_CELL)
	_check(player.position.y == 70.0, "the right edge of the screen is not a wall for the slide")
	mining.queue_free()


func _run_sr() -> void:
	var always := func(_chance: float) -> bool: return true
	var mining := _start({"blast": 1}, always)
	var board: Board = mining.get_node("%Board")
	board.setup(1)
	var cell := Vector2i(8, 2)
	board.set_block(cell, Rules.Block.STONE)
	_check(board.block_at(cell) != Rules.Block.EMPTY, "the blast test starts on a block")
	mining.step(0.25, Vector2.ZERO, cell)
	var cleared := true
	for x in range(-1, 2):
		for y in range(-1, 2):
			cleared = cleared and board.block_at(cell + Vector2i(x, y)) == Rules.Block.EMPTY
	_check(cleared, "a blast breaks the 3x3 around the dug block")
	mining.queue_free()

	mining = _start({"goldw": 1})
	board = mining.get_node("%Board")
	board.setup(1)
	cell = _block_cell(board, 5)
	board.set_block(cell, Rules.Block.GOLD)
	_check(board.dig_seconds(Rules.Block.GOLD) == Rules.dig_seconds[Rules.Block.GOLD], "gold digs at its own speed")
	mining.step(0.25, Vector2.ZERO, cell)
	await get_tree().create_timer(Mining.FLY_SECONDS + 0.2).timeout
	_check(mining.heat == Rules.heat[Rules.Block.GOLD], "gold is worth its own heat")
	mining.queue_free()

	Rules.heat = {Rules.Block.WOOD: 1.0, Rules.Block.STONE: 5.0, Rules.Block.COPPER: 7.0, Rules.Block.GOLD: 8.0, Rules.Block.DIAMOND: 10.0, Rules.Block.HARD: 10.0}
	# 錬金術は 木→石→銅→金→ダイヤ→15 と1段ずつ上げる。
	var upgrades := {Rules.Block.WOOD: 5.0, Rules.Block.STONE: 7.0, Rules.Block.COPPER: 8.0, Rules.Block.GOLD: 10.0, Rules.Block.DIAMOND: 15.0}
	for block: Rules.Block in upgrades:
		mining = _start({"alch": 1}, always)
		board = mining.get_node("%Board")
		board.setup(1)
		cell = _block_cell(board, 5)
		board.set_block(cell, block)
		mining.step(0.25, Vector2.ZERO, cell)
		await get_tree().create_timer(Mining.FLY_SECONDS + 0.2).timeout
		_check(mining.heat == upgrades[block], "alchemy raises %s by one step" % Rules.Block.find_key(block))
		mining.queue_free()
	for golden in [false, true]:
		mining = _start({"wood": 5, "alch": 1}, always)
		if golden:
			mining._golden_left = 5.0
		board = mining.get_node("%Board")
		board.setup(1)
		cell = _block_cell(board, 5)
		board.set_block(cell, Rules.Block.WOOD)
		mining.step(0.25, Vector2.ZERO, cell)
		await get_tree().create_timer(Mining.FLY_SECONDS + 0.2).timeout
		_check(mining.heat == (14.0 if golden else 11.0), "alchemy adds four heat to wood with level five eye (golden age: %s)" % golden)
		mining.queue_free()
	for block in [Rules.Block.GOLD, Rules.Block.COPPER]:
		mining = _start({"goldb": 1} if block == Rules.Block.GOLD else {"goldb": 1, "alch": 1}, always)
		board = mining.get_node("%Board")
		board.setup(1)
		cell = _block_cell(board, 5)
		board.set_block(cell, block)
		mining.step(0.25, Vector2.ZERO, cell)
		await get_tree().create_timer(Mining.FLY_SECONDS + 0.2).timeout
		_check(mining.heat == 10.0, "gold eye gives 10 heat from %s" % Rules.Block.find_key(block))
		mining.queue_free()
	Rules.heat = {Rules.Block.WOOD: 1.0, Rules.Block.STONE: 1.0, Rules.Block.COPPER: 1.0, Rules.Block.GOLD: 1.0, Rules.Block.DIAMOND: 1.0, Rules.Block.HARD: 1.0}

	mining = _start({"combo": 5})
	board = mining.get_node("%Board")
	board.setup(1)
	var first := _block_cell(board, 5)
	var second := _block_cell(board, 6)
	mining.step(0.25, Vector2.ZERO, first)
	mining.step(0.25, Vector2.ZERO, second)
	await get_tree().create_timer(Mining.FLY_SECONDS + 0.2).timeout
	_check(is_equal_approx(mining.heat, 1.3 + 1.5), "combos raise the heat of each break")
	mining.queue_free()

	# 時の砂（0098）: 残りが警告の秒数以下のときだけ足し、警告の秒数とフェーズの上限で止める。step は時間を減らしてから掘る。
	Rules.warning_seconds = 10.0
	mining = _start({"sand": 5})
	board = mining.get_node("%Board")
	board.setup(1)
	mining.time_left = 20.25
	mining.step(0.25, Vector2.ZERO, _block_cell(board, 5))
	_check(is_equal_approx(mining.time_left, 20.0) and not mining.popups.shown.has("sand"), "the sand of time does nothing above the warning")
	mining.time_left = 5.25
	mining.step(0.25, Vector2.ZERO, _block_cell(board, 6))
	_check(is_equal_approx(mining.time_left, 5.5) and mining.popups.shown.has("sand"), "the sand of time adds 0.1 x Lv per break near the end and shows its icon")
	mining.time_left = 10.0
	mining.step(0.25, Vector2.ZERO, _block_cell(board, 7))
	_check(is_equal_approx(mining.time_left, 10.0), "the sand of time stops at the warning seconds")
	mining._sand_added = Cards.sand_budget(mining.cards) - 0.1
	mining.time_left = 5.25
	mining.step(0.25, Vector2.ZERO, _block_cell(board, 8))
	var spent := mining.time_left
	var shown: int = mining.popups.shown["sand"].get_meta("count")
	mining.step(0.25, Vector2.ZERO, _block_cell(board, 9))
	_check(is_equal_approx(spent, 5.1) and is_equal_approx(mining.time_left, 4.85)
		and mining.popups.shown["sand"].get_meta("count") == shown, "the sand of time stops at 3 x Lv seconds a phase and shows no icon after")
	mining.add_heat(Rules.target_heat(mining.phase))
	_check(mining._sand_added == 0.0, "a new phase gives the sand of time its seconds back")
	mining.queue_free()
	Rules.warning_seconds = 0.0

	mining = _start({"rain": 1})
	board = mining.get_node("%Board")
	board.setup(1)
	mining.rng.seed = 7
	var before := _count_diamonds(board)
	mining.rain_diamonds()
	_check(_count_diamonds(board) == before + 3, "diamond rain turns three blocks into diamonds")
	mining.queue_free()

	Rules.base_scroll_speed = 1.0
	mining = _start({"freeze": 5})
	mining.step(5.9, Vector2.ZERO, Mining.NO_CELL)
	mining.step(0.2, Vector2.ZERO, Mining.NO_CELL)
	var frozen_at := mining.scroll_x
	mining.step(1.0, Vector2.ZERO, Mining.NO_CELL)
	_check(mining.scroll_x == frozen_at, "freeze stops the scroll")
	mining.step(3.0, Vector2.ZERO, Mining.NO_CELL)
	_check(mining.scroll_x > frozen_at, "the scroll comes back after the freeze")
	mining.queue_free()
	Rules.base_scroll_speed = 0.0


func _run_ssr() -> void:
	var mining := _start({"meteor": 5})
	var board: Board = mining.get_node("%Board")
	board.setup(1)
	mining.rng.seed = 11
	var blocks_before := _count_blocks(board)
	mining.step(6.0, Vector2.ZERO, Mining.NO_CELL)
	await get_tree().create_timer(Mining.METEOR_SECONDS + 8 * Mining.METEOR_STAGGER + 0.2).timeout
	_check(_count_blocks(board) < blocks_before, "meteors break blocks where they land")
	mining.queue_free()
	# 隕石の見た目（0106）: ドット絵の頭、3px の格子の尾、着弾で 3px の点が飛び散る。
	var effects := Effects.new()
	var hits := [0]
	effects.meteor(Vector2(200, 100), 0.0, 0.5, func() -> void: hits[0] += 1)
	effects._process(0.6)
	_check(hits[0] == 1 and effects.bursts.size() == 1 and effects.bursts[0].center == Vector2(200, 100), "a meteor that lands starts a burst of dots")
	var trail := Effects.trail_dots(Vector2(100, 100))
	var burst := Effects.burst_dots(Vector2(100, 100), 0.5)
	var on_grid := func(p: Vector2) -> bool: return fmod(p.x, Effects.DOT) == 0.0 and fmod(p.y, Effects.DOT) == 0.0
	_check(trail.size() == Effects.TRAIL_COLORS.size() and trail.all(on_grid) and trail[0].x > 100.0 and trail[0].y < 100.0
		and burst.size() == Effects.BURST_DOTS and burst.all(on_grid), "the trail and the burst are dots on the 3px grid, the trail behind the head")
	_check(Effects.bracket_center(Vector2(70, 50)) == Vector2(80, 48) and Effects.bracket_center(Vector2(95, 63)) == Vector2(80, 48),
		"the warning brackets sit on the cell the meteor breaks around, wherever in the cell it lands")
	_check(trail[0].distance_to(Vector2(100, 100)) > Effects.METEOR.get_size().x * Effects.METEOR_SCALE / 2.0 - Effects.DOT,
		"the first trail dot is not fully hidden under the sprite")
	effects._process(Effects.BURST_SECONDS)
	_check(effects.bursts.is_empty() and Effects.METEOR.get_size() == Vector2(12, 12), "the burst goes away and the meteor is a 12x12 pixel sprite")
	effects.free()

	mining = _start({"drill": 5})
	board = mining.get_node("%Board")
	board.setup(1)
	for x in range(5, 40):
		for y in ColumnGenerator.ROWS:
			if not mining.is_drilling():
				board.break_block(Vector2i(x, y))
	_check(mining.is_drilling(), "drill rush starts after enough breaks")
	board.setup(2)
	mining.step(0.01, Vector2.ZERO, Vector2i(6, 0))
	mining.step(0.01, Vector2.ZERO, Vector2i(14, 0))
	var drilled := true
	for x in range(6, 15):
		drilled = drilled and board.block_at(Vector2i(x, 0)) == Rules.Block.EMPTY
	_check(drilled, "drill rush digs the whole path of the cursor at once")
	mining.queue_free()

	# 貫通掘りはふつうの採掘だけを広げる（0163）。
	mining = _start({"drill": 1, "pierce": 1})
	board = mining.get_node("%Board")
	board.setup(1)
	for x in range(5, 40):
		for y in ColumnGenerator.ROWS:
			if not mining.is_drilling():
				board.break_block(Vector2i(x, y))
	_check(mining.is_drilling(), "drill rush starts with piercing too")
	board.setup(2)
	# 道の隣の段は、はじめからあったブロックの数が変わらないことを確かめる（空きマスは 3% ある）。
	var beside_before := 0
	for x in range(6, 15):
		for y in [1, 3]:
			if board.block_at(Vector2i(x, y)) != Rules.Block.EMPTY:
				beside_before += 1
	mining.step(0.01, Vector2.ZERO, Vector2i(6, 2))
	mining.step(0.01, Vector2.ZERO, Vector2i(14, 2))
	var path_dug := true
	var beside_after := 0
	for x in range(6, 15):
		path_dug = path_dug and board.block_at(Vector2i(x, 2)) == Rules.Block.EMPTY
		for y in [1, 3]:
			if board.block_at(Vector2i(x, y)) != Rules.Block.EMPTY:
				beside_after += 1
	_check(path_dug, "drill rush still digs the path with piercing")
	_check(beside_before > 0 and beside_after == beside_before, "piercing does not widen the drill path")
	_check(board.block_at(Vector2i(15, 2)) != Rules.Block.EMPTY and board.block_at(Vector2i(16, 2)) != Rules.Block.EMPTY,
		"piercing does not widen the drill path")
	# ドリル中も、カーソルの位置はふだんどおり採掘範囲の形で掘る。
	board.setup(2)
	# 先にカーソルを (10, 2) に置き、ドリルの道を (10, 2) の1マスだけにする（右隣はふつうの採掘でしか掘れない）。
	mining._last_hovered = Vector2i(10, 2)
	mining.step(0.0, Vector2.ZERO, Vector2i(10, 2))
	_check(board.block_at(Vector2i(11, 2)) != Rules.Block.EMPTY, "the drill alone does not dig the pierced cells")
	mining.step(1.0, Vector2.ZERO, Vector2i(10, 2))
	_check(mining.is_drilling() and board.block_at(Vector2i(11, 2)) == Rules.Block.EMPTY and board.block_at(Vector2i(12, 2)) == Rules.Block.EMPTY,
		"normal digging goes on during drill rush")
	mining.queue_free()

	# 採掘範囲がなければドリル Lv5 でも道の上下の段は残る。
	mining = _start({"drill": 5})
	board = mining.get_node("%Board")
	board.setup(1)
	for x in range(5, 40):
		for y in ColumnGenerator.ROWS:
			if not mining.is_drilling():
				board.break_block(Vector2i(x, y))
	board.setup(2)
	var adjacent := {}
	for x in range(6, 15):
		for y in [1, 3]:
			var neighbor := Vector2i(x, y)
			adjacent[neighbor] = board.block_at(neighbor)
	mining.step(0.01, Vector2.ZERO, Vector2i(6, 2))
	mining.step(0.01, Vector2.ZERO, Vector2i(14, 2))
	for x in range(6, 15):
		_check(board.block_at(Vector2i(x, 2)) == Rules.Block.EMPTY, "drill Lv5 digs the path")
	for neighbor in adjacent:
		_check(board.block_at(neighbor) == adjacent[neighbor], "drill Lv5 leaves adjacent rows unchanged")
	mining.queue_free()

	mining = _start({"range": 5})
	board = mining.get_node("%Board")
	board.setup(2)
	mining.step(5.0, Vector2.ZERO, Vector2i(10, 2))
	var area_dug := true
	for x in range(8, 13):
		for y in range(0, 5):
			if x in [8, 12] and y in [0, 4]:
				_check(board.block_at(Vector2i(x, y)) != Rules.Block.EMPTY, "range Lv5 leaves each corner intact")
			else:
				area_dug = area_dug and board.block_at(Vector2i(x, y)) == Rules.Block.EMPTY
	_check(area_dug, "range Lv5 digs the other 21 cells")
	mining.queue_free()

	mining = _start()
	var pace := Rules.target_heat(1) / Rules.phase_seconds
	mining.add_heat(pace * Mining.MOMENTUM_SECONDS * 2.0)
	_check(is_equal_approx(mining.momentum(), 2.0), "twice the steady pace is momentum 2")
	mining.step(Mining.MOMENTUM_SECONDS + 0.1, Vector2.ZERO, Mining.NO_CELL)
	_check(mining.momentum() == 0.0, "momentum fades when no heat comes in")
	mining.queue_free()

	mining = _start({"erupt": 2})
	mining.add_heat(Rules.target_heat(1) + 7.0)
	_check(mining.phase == 2 and mining.heat == 7.0, "eruption carries the heat over the target")
	mining.queue_free()

	Rules.phase_seconds = 30.0
	mining = _start({"golden": 5})
	board = mining.get_node("%Board")
	board.setup(1)
	mining.step(Cards.golden_interval({"golden": 5}), Vector2.ZERO, Mining.NO_CELL)
	_check(board.golden, "the golden age begins on time")
	mining.step(0.25, Vector2.ZERO, _block_cell(board, 5))
	await get_tree().create_timer(Mining.FLY_SECONDS + 0.2).timeout
	_check(mining.heat == Mining.GOLDEN_HEAT, "every block is worth 10 in the golden age")
	mining.queue_free()
	Rules.phase_seconds = 10.0

	mining = _start({"magnet": 5})
	board = mining.get_node("%Board")
	board.setup(1)
	mining.step(Cards.magnet_interval({"magnet": 5}), Vector2.ZERO, Mining.NO_CELL)
	_check(mining.get_node("%Flying").get_child_count() == 1, "the magnet sends one block to the fire")
	mining.queue_free()

	Rules.base_scroll_speed = 1000.0
	mining = _start({"phoenix": 1})
	# 復活で消える列（キャラの周り）の外にも壁を置き、2回目も挟まれるようにする。
	_wall(mining, [3, 8])
	mining.step(0.2, Vector2.ZERO, Mining.NO_CELL)
	_check(_result.is_empty(), "the phoenix saves the player from the scroll")
	mining.step(4.0, Vector2.ZERO, Mining.NO_CELL)
	_check(_result.get("cause") == Mining.Cause.CAUGHT, "the phoenix saves only as many times as its count")
	mining.queue_free()
	Rules.base_scroll_speed = 0.0
	_run_phoenix_count()

	mining = _start({"phoenix": 1})
	mining.step(10.1, Vector2.ZERO, Mining.NO_CELL)
	_check(_result.is_empty() and mining.time_left == Mining.REVIVE_SECONDS, "the phoenix gives 15 seconds when the heat falls short")
	mining.queue_free()



## 不死鳥は Lv でなく残りの回数（0120）: 復活で1つ減り、0 でデッキから外れて枠が空く。入れ替えで外すと回数も消える。どこでも「×N」で出す。
func _run_phoenix_count() -> void:
	var mining := _start({"phoenix": 2, "mspd": 1})
	var slot := mining.deck.find("phoenix")
	mining._revive_cold()
	_check(Cards.revives(mining.cards) == 1 and mining.deck[slot] == "phoenix", "a revive uses one of the phoenix's count")
	var deck_view: DeckView = mining.get_node("%Hud").deck_view
	_check(deck_view.levels.get("phoenix") == 1, "the deck slot shows the count left")
	mining._revive_cold()
	_check(not mining.cards.has("phoenix") and mining.deck[slot] == "" and not deck_view.deck.has("phoenix")
		and mining.cards.has("mspd"), "the last revive takes the phoenix out of the deck and frees its slot")
	_check(mining.get_node("%PauseMenu").get_node("%AbilityList").get_children().all(
		func(icon: Node) -> bool: return icon.get_meta("id", "") != "phoenix"), "the pause no longer lists a used-up phoenix")
	mining.time_left = 0.0
	mining.step(0.01, Vector2.ZERO, Mining.NO_CELL)
	_check(_result.get("cause") == Mining.Cause.COLD, "with the count used up the run ends")
	mining.queue_free()
	# 入れ替えで外したら、残りの回数も消える。
	mining = _start({"phoenix": 3})
	mining.ash = Gacha.cost(1)
	_pull(mining)
	mining._move(mining.deck.find("phoenix"), mining.deck.size() + 1)
	mining.pray_window.close_results()
	_check(Cards.revives(mining.cards) == 0 and not mining.deck.has("phoenix"), "a phoenix left in the discard slot loses its count")
	mining.queue_free()
	# 5 なら抽選から抜け、使って 4 になったらまた出る（0093）。
	mining = _start({"phoenix": 5})
	_check(mining._maxed() == ["phoenix"], "a phoenix at 5 leaves the pool")
	mining._revive_cold()
	_check(mining._maxed().is_empty(), "a used phoenix comes back into the pool")
	var icons := mining.get_node("%PauseMenu").get_node("%AbilityList").get_children()
	_check(icons[0].get_node("Level").text == "×4", "the pause shows the phoenix's count as ×N")
	mining.queue_free()
	# 絵・PRAY の札・吹き出し・発動のアイコン。
	var art := CardView.new().setup(Cards.find("phoenix"), 5)
	_check(art.level_label.text == "×5", "the card art shows ×5, not MAX")
	art.free()
	var pray: Pray = PRAY.instantiate()
	add_child(pray)
	var tile := pray._tile({"id": "phoenix", "rarity": "SSR", "level": 2, "new": false})
	_check(tile.level_label.text == "×2", "a second phoenix shows its count")
	pray.add_child(tile)
	tile.gui_input.emit(InputEventMouseMotion.new())
	_check(pray.tip.visible and pray.tip._name.text == "SSR　不死鳥 ×2", "the result tip shows the phoenix's count")
	tile.free()
	var draws: Array[Dictionary] = [{"id": "phoenix", "rarity": "SSR", "level": 3, "new": false}]
	pray.show_run_results({"draws": draws}, 5, 0, 0, 2)
	pray.show_deck(["phoenix"], {"phoenix": 3}, "", "", 1, 1)
	pray.skip_presentation()
	_check(pray._change.text == "×2→×3", "a phoenix shows the change in remaining uses")
	pray.queue_free()
	var tip := CardTip.new()
	add_child(tip)
	tip.show_card("phoenix", 3, Rect2(0, 0, 10, 10))
	_check(tip.get_child(0).get_child(0).text == "SSR　不死鳥 ×3", "the tip shows the phoenix's count")
	tip.queue_free()
	var popups := SkillPopups.new()
	add_child(popups)
	popups.popup("phoenix", 2)
	_check((popups.shown["phoenix"].get_node("Level") as Label).text == "", "the phoenix's popup icon shows no count")
	popups.queue_free()

## 硬いブロック（0138）: 手で掘ると10秒（採掘速度で短くなり、砕きは効かない）、すぐ壊すカードでは壊れ、掘りきると10℃。
func _run_hard() -> void:
	Rules.dig_seconds[Rules.Block.HARD] = 10.0
	Rules.heat[Rules.Block.HARD] = 10.0
	var mining := _start()
	var board: Board = mining.get_node("%Board")
	board.setup(1)
	mining.time_left = 100.0
	var cell := _block_cell(board, 5)
	board.set_block(cell, Rules.Block.HARD)
	for i in 99:
		mining.step(0.1, Vector2.ZERO, cell)
	_check(board.block_at(cell) == Rules.Block.HARD, "a hard block holds for just under ten seconds of digging")
	mining.step(0.11, Vector2.ZERO, cell)
	_check(board.block_at(cell) == Rules.Block.EMPTY, "a hard block breaks after ten seconds of digging")
	await get_tree().create_timer(Mining.FLY_SECONDS + 0.2).timeout
	_check(mining.heat == 10.0, "a hard block gives its ten heat")
	# 途中で離すと、ほかのブロックと同じく 0.5秒おいて1秒で1秒分戻る（0082）。
	cell = _block_cell(board, 6)
	board.set_block(cell, Rules.Block.HARD)
	for i in 50:
		mining.step(0.1, Vector2.ZERO, cell)
	for i in 15:
		mining.step(0.1, Vector2.ZERO, Mining.NO_CELL)
	_check(board.block_at(cell) == Rules.Block.HARD and is_equal_approx(board.progress_at(cell), 4.0), "a half-dug hard block closes back like any block")
	# 画面のブロックの割合（パーフェクト・氷結）では、硬いブロックもふつうのブロックと数える。
	board.scroll_to(0.0, 640.0)
	var ratio := board.visible_block_ratio()
	for x in range(0, 40):
		for y in ColumnGenerator.ROWS:
			board.set_block(Vector2i(x, y), Rules.Block.HARD)
	_check(ratio > 0.0 and board.visible_block_ratio() == ratio, "hard blocks count as blocks on screen")
	mining.queue_free()

	mining = _start({"mspd": 5})
	board = mining.get_node("%Board")
	board.setup(1)
	mining.time_left = 100.0
	cell = _block_cell(board, 5)
	board.set_block(cell, Rules.Block.HARD)
	for i in 45:
		mining.step(0.1, Vector2.ZERO, cell)
	var held := board.block_at(cell) == Rules.Block.HARD
	mining.step(0.1, Vector2.ZERO, cell)
	_check(held and board.block_at(cell) == Rules.Block.EMPTY, "digging speed shortens a hard block like any block")
	mining.queue_free()

	mining = _start({"crushw": 5, "crush": 5, "crushc": 5, "crushg": 5, "crushd": 5})
	board = mining.get_node("%Board")
	_check(board.dig_seconds(Rules.Block.HARD) == 10.0, "no crusher shortens a hard block")
	mining.queue_free()

	var always := func(_chance: float) -> bool: return true
	Rules.heat[Rules.Block.DIAMOND] = 10.0
	mining = _start({"alch": 1}, always)
	board = mining.get_node("%Board")
	board.setup(1)
	cell = _block_cell(board, 5)
	board.set_block(cell, Rules.Block.HARD)
	board.break_block(cell)
	await get_tree().create_timer(Mining.FLY_SECONDS + 0.2).timeout
	_check(mining.heat == 10.0 and not mining.popups.shown.has("alch"), "alchemy leaves a hard block at ten heat and shows no icon")
	mining.queue_free()
	Rules.heat[Rules.Block.DIAMOND] = 1.0

	mining = _start({"chain": 1}, always)
	board = mining.get_node("%Board")
	board.setup(1)
	var pair := _same_pair(board)
	board.set_block(pair[0], Rules.Block.HARD)
	board.set_block(pair[1], Rules.Block.HARD)
	board.break_block(pair[0])
	_check(board.block_at(pair[1]) == Rules.Block.EMPTY, "a chain breaks the hard block next door at once")
	mining.queue_free()

	mining = _start({"blast": 1}, always)
	board = mining.get_node("%Board")
	board.setup(1)
	cell = _block_cell(board, 6)
	var next := cell + Vector2i.RIGHT
	board.set_block(next, Rules.Block.HARD)
	var was_block := board.block_at(next) == Rules.Block.HARD
	board.break_block(cell)
	_check(was_block and board.block_at(next) == Rules.Block.EMPTY, "a blast breaks a hard block at once")
	mining.queue_free()

	mining = _start({"rain": 1})
	board = mining.get_node("%Board")
	board.setup(1)
	for x in range(0, 40):
		for y in ColumnGenerator.ROWS:
			board.set_block(Vector2i(x, y), Rules.Block.HARD)
	mining.rain_diamonds()
	_check(_count_diamonds(board) == 0, "diamond rain does not turn hard blocks into diamonds")
	mining.queue_free()
	Rules.dig_seconds[Rules.Block.HARD] = 0.2
	Rules.heat[Rules.Block.HARD] = 1.0


func _count_blocks(board: Board) -> int:
	var count := 0
	for x in range(0, 30):
		for y in ColumnGenerator.ROWS:
			count += 1 if board.block_at(Vector2i(x, y)) != Rules.Block.EMPTY else 0
	return count


func _count_diamonds(board: Board) -> int:
	var count := 0
	for x in range(0, 30):
		for y in ColumnGenerator.ROWS:
			count += 1 if board.block_at(Vector2i(x, y)) == Rules.Block.DIAMOND else 0
	return count


func _block_cell(board: Board, column: int) -> Vector2i:
	var cell := Vector2i(column, 0)
	while board.block_at(cell) == Rules.Block.EMPTY:
		cell.y += 1
	return cell


## 縦に並んだ同じ素材の2マス。
func _same_pair(board: Board) -> Array[Vector2i]:
	for x in range(ColumnGenerator.OPEN_COLUMNS, 40):
		for y in ColumnGenerator.ROWS - 1:
			var block := board.block_at(Vector2i(x, y))
			if block != Rules.Block.EMPTY and board.block_at(Vector2i(x, y + 1)) == block:
				return [Vector2i(x, y), Vector2i(x, y + 1)]
	return []


func _start(cards := {}, roll := Callable()) -> Mining:
	_result = {}
	var mining: Mining = MINING.instantiate()
	mining.cards = cards
	if roll.is_valid():
		mining.roll = roll
	add_child(mining)
	mining.set_process(false)
	_skip_ember(mining)
	mining.finished.connect(func(result: Dictionary) -> void: _result = result)
	return mining


## 閉じてすぐの待ち（#133）を飛ばして PRAY を引く。テストは時間を進めないので。
func _pull(mining: Mining) -> void:
	mining._pray_lock = 0.0
	mining.pray()


## 本物のキーを押して離す（入力の割り当てを確かめる）。
func _press_key(keycode: Key) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = keycode
		key.physical_keycode = keycode
		key.pressed = pressed
		Input.parse_input_event(key)
		await get_tree().process_frame
	await get_tree().process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: " + message)


func _keys(node: Node) -> Array:
	var keys := []
	for child in node.get_children():
		if child is KeyChip:
			keys.append(child.get_child(0).text)
		else:
			keys.append_array(_keys(child))
	return keys


func _read_labels(node: Node) -> String:
	if node is Label:
		return node.text
	var text := ""
	for child in node.get_children():
		text += _read_labels(child)
	return text


func _chip_button_matches(button: Button, title: String, key: String) -> bool:
	return button.get_child(0).get_child(0).text == title and _keys(button) == [key]
