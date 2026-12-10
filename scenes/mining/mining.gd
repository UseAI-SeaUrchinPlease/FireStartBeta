class_name Mining
extends Node2D
## ランの状態（フェーズ・温度・残り時間・スクロール）を持ち、ゲームオーバーで finished を出す。

signal finished(result: Dictionary)
## 遊び方の1枚を閉じた（main.gd が「見た」を残す）。
signal intro_closed

enum Cause { COLD, CAUGHT, GAVE_UP }

## 素材が焚き火に着く音の高さ（0076）。高い素材ほど高い。
const FEED_PITCH: Dictionary[Rules.Block, float] = {
	Rules.Block.WOOD: 0.8, Rules.Block.STONE: 0.9, Rules.Block.COPPER: 1.0, Rules.Block.GOLD: 1.15, Rules.Block.DIAMOND: 1.3,
}
## 着く音を続けて鳴らさない間（秒）。
const FEED_SOUND_GAP := 0.05
## 炎が金・虹に入った瞬間（0076）: 段をはっきり下りるまで（金 1.5・虹 2.5 を下回るまで）もう一度は出さない。
const GOLD_REARM := 1.5
const RAINBOW_REARM := 2.5
const GOLD_SHAKE := 2.0
const RAINBOW_SHAKE := 4.0
const BOARD_TOP := 168.0
const FLY_SECONDS := 0.5
## 祝福で2個目からずらして飛ばす秒数と、火の粉を遅らせる秒数（試作）。
const PIECE_DELAY := 0.07
const SPARK_DELAY := 0.1
## 連続採掘はこれより長く掘らないと切れる。
const STREAK_RESET_SECONDS := 0.4
## 連鎖が続く深さの上限（試作）。
const CHAIN_DEPTH := 12
## この秒数のうちに次を壊すとコンボが続く（試作）。
const COMBO_SECONDS := 1.6
const SAND_LIMIT := 99.0
## ダイヤの雨を置く列（画面の左端の列からの数。試作の +1〜14 列を 20 列に写した）と、置き場を探す回数。
const RAIN_COLUMNS := Vector2i(1, 19)
const RAIN_TRIES := 200
## 焚き火へ飛ぶ素材の絵の大きさ（px）。
const PIECE_SIZE := 12.0
const BLAST_COLOR := Color("ffb347")
const FREEZE_COLOR := Color("9fe8ff")
const RAIN_COLOR := Color("6ff3ff")
const SHAKE_DECAY := 30.0
const METEOR_SECONDS := 0.5
const METEOR_STAGGER := 0.12
const ERUPT_COLOR := Color("ff7a1a")
const REVIVE_COLOR := Color("ffb347")
## 黄金時代のあいだ、どの素材もこの温度より低くならない。
const GOLDEN_HEAT := 10.0
## 錬金術でダイヤが上がる先の温度。
const ALCHEMY_TOP_HEAT := 15.0
## 不死鳥で温度不足から戻ったときの残り時間（試作）。
const REVIVE_SECONDS := 15.0
const REVIVE_FREEZE_SECONDS := 2.5
## 磁石が探す列の数（画面の幅）。
const MAGNET_COLUMNS := 20
## ドリル中にカーソルの通り道を区切る細かさ（マス）。
const DRILL_STEP := 0.5
## 炎の勢いを測る秒数（直近この秒数に入った温度を見る）。
const MOMENTUM_SECONDS := 2.0
const CLEAR_COLOR := Color("fffaeb")
const NO_CELL := Vector2i(-1, -1)
## 左の空き列の行の真ん中（マス単位）。通り道の補助が効くように行の境目にしない。
const START_CELL := Vector2(2.5, 2.5)

var phase := 1
var heat := 0.0
var total_heat := 0.0
var time_left := Rules.phase_seconds
var elapsed := 0.0
var scroll_x := 0.0
## 持っているカード {id: レベル}。add_child の前に入れる（main.gd・テスト）。
var cards: Dictionary = {}
## 初めてのランなら、始めに「遊び方」の1枚を出す（0081）。main.gd が決めて渡す。出している間はランを止める。
var show_intro := false
var intro: IntroSheet
## 確率の判定。テストは常に当たり・常に外れに差し替える。
var roll: Callable = func(chance: float) -> bool: return randf() < chance
## 位置や個数のばらつき（ダイヤの雨など）。テストは seed を決める。
var rng := RandomNumberGenerator.new()

var _over := false
var _dig_shape: Array[Vector2i] = []
## ドリルラッシュが通り道の1点ごとに壊す形（0056）。
var _drill_shape: Array[Vector2i] = []
var _streak := 0.0
var _idle := 0.0
var _chain_depth := 0
var _combo := 0
var _combo_left := 0.0
var _freeze_wait := 0.0
var _freeze_left := 0.0
## 不死鳥の復活のあとの停止。氷結と違い、画面のブロックの割合では解けない。
var _hold_left := 0.0
## 今の急スクロールの倍率（1 から Rules.rush_rate のあいだをなめらかに動く）。
var _rush := 1.0
var _shake := 0.0
var _feed_sound_at := -1.0
var _gold_armed := true
var _rainbow_armed := true
var _meteor_wait := 0.0
var _golden_wait := 0.0
var _golden_left := 0.0
var _magnet_wait := 0.0
var _drill_count := 0
var _drill_left := 0.0
var _last_hovered := NO_CELL
var _revives := 0
## 時間切れの警告のカチカチ。次に鳴らすまでの秒数と、鳴らした回数（テストで数える）。
var _tick_wait := 0.0
var _ticks := 0
## 焚き火に入った温度の記録 [経過秒, 温度]（炎の勢い）。フェーズが変わったら空にする。
var _inflow: Array[Vector2] = []
var tuning := TuningPanel.new()

@onready var _board: Board = %Board
@onready var _player: Player = %Player
@onready var _campfire: Campfire = %Campfire
@onready var _flying: Node2D = %Flying
@onready var _hud: Hud = %Hud
@onready var _pause_menu: PauseMenu = %PauseMenu
@onready var _effects: Effects = %Effects
## 発動したカードのアイコンを頭の上に出す（0066）。
var popups := SkillPopups.new()


func _ready() -> void:
	Audio.start_run_music()
	_board.position.y = BOARD_TOP
	rng.randomize()
	_board.setup(randi(), Cards.diamond_bonus(cards), Cards.gold_chance(cards))
	for block: Rules.Block in Cards.CRUSH_IDS:
		_board.dig_time_rates[block] = Cards.dig_time_rate(cards, block)
	_board.block_broken.connect(_on_block_broken)
	_board.add_child(popups)
	_player.position = START_CELL * Board.CELL
	_player.speed = Rules.player_speed * Cards.move_speed(cards)
	_dig_shape = Cards.range_shape(cards)
	_drill_shape = Cards.drill_shape(cards)
	time_left = _phase_seconds()
	_pause_menu.show_abilities(Cards.abilities(cards))
	_pause_menu.gave_up.connect(_end.bind(Cause.GAVE_UP))
	_hud.pause_pressed.connect(_on_pause_pressed)
	# 数値設定（0059）: 一時停止から開き、閉じたら移動速度とカードの一覧を今の数値に合わせる。赤い帯は HUD の右上を下げる。
	var band := TuningBand.new()
	band.toggled.connect(_hud.shift_for_band)
	add_child(band)
	add_child(tuning)
	_pause_menu.tuning_requested.connect(tuning.open)
	tuning.closed.connect(apply_tuning)
	_board.scroll_to(scroll_x, _view_width())
	_freeze_wait = Cards.freeze_interval(cards)
	_meteor_wait = Cards.meteor_interval(cards)
	_golden_wait = Cards.golden_interval(cards)
	_magnet_wait = Cards.magnet_interval(cards)
	_revives = Cards.revives(cards)
	rain_diamonds()
	_refresh()
	if show_intro:
		intro = IntroSheet.new()
		intro.closed.connect(intro_closed.emit)
		$Ui.add_child(intro)


## 数値設定で直した値のうち、ランの始めに一度だけ読むものを入れ直す。
func apply_tuning() -> void:
	_player.speed = Rules.player_speed * Cards.move_speed(cards)
	_pause_menu.show_abilities(Cards.abilities(cards))


func _process(delta: float) -> void:
	if is_instance_valid(intro):
		return
	# フレームが跳んでも、スクロールと残り時間を一度に進めすぎない（0057）。
	step(minf(delta, Rules.max_frame_seconds), Input.get_vector("move_left", "move_right", "move_up", "move_down"), _hovered_cell())


## ゲームから離れたら一時停止を開く。戻っても自分で再開する（0057）。Web でどちらが届くか分からないので両方を受ける。
func _notification(what: int) -> void:
	# 遊び方を出している間はもう止まっているので、一時停止は重ねない。
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT] and not _over and not _pause_menu.visible and not is_instance_valid(intro):
		_pause_menu.open()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not _over:
		get_viewport().set_input_as_handled()
		_on_pause_pressed()


## Esc と右上の「II」（0078、0085）で、音を鳴らして一時停止を開く。ゲームオーバーのあとと一時停止中は開かない。
func _on_pause_pressed() -> void:
	if _over or _pause_menu.visible:
		return
	Audio.play(&"menu_select")
	_pause_menu.open()


## 1フレーム分進める。テストは _process を止めてこれを直接呼ぶ。
func step(delta: float, direction: Vector2, hovered: Vector2i) -> void:
	elapsed += delta
	time_left -= delta
	# 画面のブロックは前のフレームの視界で1回だけ数える。
	var ratio := _board.visible_block_ratio()
	_step_timers(delta, ratio)
	# 止まっている間は急スクロールを上げず、明けてから上げる。
	var rush_target := Rules.rush_rate if ratio == 0.0 and _scroll_speed() > 0.0 else 1.0
	_rush = move_toward(_rush, rush_target, absf(Rules.rush_rate - 1.0) / maxf(Rules.rush_ramp_seconds, 0.001) * delta)
	scroll_x += _scroll_speed() * _rush * delta
	_board.scroll_to(scroll_x, _view_width())
	_player.move(direction, delta, _board, scroll_x, scroll_x + _view_width())
	popups.position = (_player.position + Vector2(0, -Player.SIZE.y / 2.0 - SkillPopups.SIZE / 2.0 - 6.0)).round()
	popups.step(delta)
	var dug := false
	_effects.outline.clear()
	# ドリル中も、カーソルの位置はふだんどおり採掘範囲の形で掘る（0056）。
	if hovered != NO_CELL and _drill_left > 0.0:
		dug = _drill(hovered)
	if hovered != NO_CELL:
		var amount := delta * dig_rate()
		# 範囲の各マスがそれぞれ1マス分の速さで進む。カーソルが空きマスでも範囲のブロックは掘る。
		for offset in _dig_shape:
			dug = _board.dig(hovered + offset, amount) or dug
	_last_hovered = hovered
	_player.swing(dug, delta)
	if dug:
		_streak += delta
		_idle = 0.0
	else:
		_idle += delta
		if _idle > STREAK_RESET_SECONDS:
			_streak = 0.0
	if _player.right_edge() < scroll_x:
		if _revives > 0:
			_revive_caught()
		else:
			_end(Cause.CAUGHT)
	elif time_left <= 0.0:
		if _revives > 0:
			_revive_cold()
		else:
			_end(Cause.COLD)
	if not _over:
		_step_warning(delta)
		# 炎が虹の間は BGM を盛り上がる曲にする（0060）。
		Audio.set_rainbow(momentum() >= Campfire.RAINBOW_MOMENTUM, delta)
		_refresh()


func add_heat(amount: float) -> void:
	if _over:
		return
	heat += amount
	total_heat += amount
	_inflow.append(Vector2(elapsed, amount))
	if heat >= Rules.target_heat(phase):
		_inflow.clear()
		_effects.ring(_campfire.position, 120.0, CLEAR_COLOR, 0.6)
		var over := heat - Rules.target_heat(phase)
		phase += 1
		heat = over * Cards.erupt_rate(cards)
		if Cards.erupt_rate(cards) > 0.0:
			_erupt()
		time_left = _phase_seconds()
		Audio.play(&"phase_clear")
		_hud.show_phase(phase)
		rain_diamonds()
	_refresh()


## 直近 MOMENTUM_SECONDS 秒に入った温度が、一定のペース（目標温度 ÷ フェーズの秒数）の何倍か。
func momentum() -> float:
	_inflow.assign(_inflow.filter(func(entry: Vector2) -> bool: return entry.x > elapsed - MOMENTUM_SECONDS))
	var recent := 0.0
	for entry in _inflow:
		recent += entry.y
	return recent / (Rules.target_heat(phase) / _phase_seconds() * MOMENTUM_SECONDS)


## 採掘速度の倍率（採掘速度と連続採掘のカード）。
func dig_rate() -> float:
	return Cards.dig_speed(cards) * (1.0 + minf(Cards.streak_cap(cards), 0.1 * _streak))


## 見えている列のどこかのブロックをダイヤに変える（カード「ダイヤの雨」）。
func rain_diamonds() -> void:
	var left := floori(scroll_x / Board.CELL)
	var count := Cards.rain_count(cards)
	var tries := 0
	while count > 0 and tries < RAIN_TRIES:
		tries += 1
		var cell := Vector2i(left + rng.randi_range(RAIN_COLUMNS.x, RAIN_COLUMNS.y), rng.randi_range(0, ColumnGenerator.ROWS - 1))
		var block := _board.block_at(cell)
		if block == Rules.Block.EMPTY or block == Rules.Block.DIAMOND:
			continue
		_board.set_block(cell, Rules.Block.DIAMOND)
		if count == Cards.rain_count(cards):
			_announce("rain")
		_effects.ring(_board.position + (Vector2(cell) + Vector2(0.5, 0.5)) * Board.CELL, Board.CELL, RAIN_COLOR, 0.4)
		count -= 1


## ドリル中か（カード「ドリルラッシュ」）。
func is_drilling() -> bool:
	return _drill_left > 0.0


## 炎が金・虹に入った瞬間に一度だけ、揺れ・光・音を出す。段をはっきり下りたらまた出せる。
func _check_blaze(pace: float) -> void:
	if pace < GOLD_REARM:
		_gold_armed = true
	if pace < RAINBOW_REARM:
		_rainbow_armed = true
	if _rainbow_armed and pace >= Campfire.RAINBOW_MOMENTUM:
		_rainbow_armed = false
		_gold_armed = false
		shake(RAINBOW_SHAKE)
		_campfire.flash(Color.WHITE, 0.4)
		_effects.ring(_campfire.position + Vector2(0, -18), 60.0, Color.WHITE, 0.5)
		Audio.play(&"blaze", 1.3)
	elif _gold_armed and pace >= Campfire.GOLD_MOMENTUM:
		_gold_armed = false
		shake(GOLD_SHAKE)
		_campfire.flash(Campfire.GOLD_COLOR, 0.25)
		Audio.play(&"blaze")


## 画面を揺らす。強さはピクセル。
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## カードが発動した瞬間を知らせる（0066）。壊すたび・一定の間隔で起きるもの（時の砂・祝福・コンボ炎・磁石）は呼ばない。
func _announce(id: String) -> void:
	popups.popup(id, Cards.level(cards, id))


## ratio は画面に全部見えている列のブロックの割合（氷結の起動と解除に使う）。
func _step_timers(delta: float, ratio: float) -> void:
	_combo_left -= delta
	if _combo_left <= 0.0:
		_combo = 0
	_hold_left -= delta
	_freeze_left -= delta
	if _freeze_left > 0.0 and ratio < Rules.freeze_thaw_ratio:
		_freeze_left = 0.0
	if Cards.freeze_interval(cards) > 0.0:
		_freeze_wait -= delta
		# 周期が来てもブロックが少なければ保留し、割合が上がった時点で止める。次の周期は止めた時刻から。
		if _freeze_wait <= 0.0 and ratio >= Rules.freeze_start_ratio:
			_freeze_wait = Cards.freeze_interval(cards)
			_freeze_left = Cards.freeze_seconds(cards)
			_hud.show_banner("FREEZE", "スクロール停止")
			_announce("freeze")
			_effects.ring(Vector2(_view_width() / 2.0, BOARD_TOP + 96.0), 150.0, FREEZE_COLOR, 0.5)
	_drill_left -= delta
	_golden_left -= delta
	if _golden_wait > 0.0:
		_golden_wait -= delta
		if _golden_wait <= 0.0:
			# 試作は効いている間に待ちを数えないが、説明どおり「周期ごとに始まる」にする。
			_golden_wait = Cards.golden_interval(cards)
			_golden_left = Cards.golden_seconds(cards)
			_hud.show_banner("GOLDEN AGE", "全ブロックが10℃に！")
			_announce("golden")
			Audio.play(&"power")
	_board.golden = _golden_left > 0.0
	if _meteor_wait > 0.0:
		_meteor_wait -= delta
		if _meteor_wait <= 0.0:
			_meteor_wait = Cards.meteor_interval(cards)
			_meteor_shower()
	if _magnet_wait > 0.0:
		_magnet_wait -= delta
		if _magnet_wait <= 0.0:
			_magnet_wait = Cards.magnet_interval(cards)
			_magnet()
	_shake = move_toward(_shake, 0.0, SHAKE_DECAY * delta)
	position = Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * _shake
	_effects.origin = _board.position


## 画面内のランダムな地点（左3マスと右1マスを避ける）に隕石を落とし、3×3 を壊す。
func _meteor_shower() -> void:
	_hud.show_banner("METEOR SHOWER")
	_announce("meteor")
	for i in Cards.meteor_count(cards):
		var target := Vector2(
			scroll_x + rng.randf_range(Board.CELL * 3.0, _view_width() - Board.CELL),
			rng.randf_range(Board.CELL * 0.6, Board.CELL * (ColumnGenerator.ROWS - 0.6)))
		var cell := _board.cell_of(target)
		_effects.meteor(target, i * METEOR_STAGGER, METEOR_SECONDS, func() -> void:
			_effects.ring(_board.position + target, Board.CELL * 2.2, BLAST_COLOR, 0.4)
			shake(6.0)
			Audio.play(&"boom")
			for x in range(-1, 2):
				for y in range(-1, 2):
					_board.break_block(cell + Vector2i(x, y), Board.By.METEOR))


## 画面内でキャラにいちばん近いブロックを1つ焚き火へ送る。
func _magnet() -> void:
	var left := floori(scroll_x / Board.CELL)
	var best := NO_CELL
	var best_distance := INF
	for x in range(left, left + MAGNET_COLUMNS + 1):
		for y in ColumnGenerator.ROWS:
			var cell := Vector2i(x, y)
			if _board.block_at(cell) == Rules.Block.EMPTY:
				continue
			var distance := ((Vector2(cell) + Vector2(0.5, 0.5)) * Board.CELL).distance_squared_to(_player.position)
			if distance < best_distance:
				best_distance = distance
				best = cell
	if best != NO_CELL:
		_board.break_block(best, Board.By.MAGNET)


## 前のフレームのカーソルから今のカーソルまでの通り道を、ドリルの Lv の形で即座に壊す。採掘範囲と貫通掘りでは広げない（0056）。
func _drill(hovered: Vector2i) -> bool:
	var from := hovered if _last_hovered == NO_CELL else _last_hovered
	var steps := maxi(1, ceili(Vector2(hovered - from).length() / DRILL_STEP))
	var dug := false
	for i in steps + 1:
		var center := Vector2i(Vector2(from).lerp(Vector2(hovered), float(i) / steps).round())
		for offset in _drill_shape:
			var cell := center + offset
			if cell.y < 0 or cell.y >= ColumnGenerator.ROWS:
				continue
			_effects.outline.append(Rect2(Vector2(cell) * Board.CELL, Vector2(Board.CELL, Board.CELL)))
			if _board.block_at(cell) != Rules.Block.EMPTY:
				_board.break_block(cell)
				dug = true
	return dug


func _erupt() -> void:
	_announce("erupt")
	var center := _campfire.position
	for i in 3:
		_effects.ring(center, 220.0 + i * 120.0, ERUPT_COLOR, 0.6 + i * 0.15)
	shake(10.0 + 5.0 * Cards.level(cards, "erupt"))
	Audio.play(&"boom")


## 追いつかれから戻る: 画面を戻してキャラを左から3マス目にし、周りの列の足場を消し、少しスクロールを止める。
func _revive_caught() -> void:
	scroll_x = maxf(0.0, _player.position.x - Board.CELL * 3.0)
	var column := floori(_player.position.x / Board.CELL)
	for x in range(column - 1, column + 4):
		for y in ColumnGenerator.ROWS:
			_board.clear_block(Vector2i(x, y))
	_hold_left = REVIVE_FREEZE_SECONDS
	_board.scroll_to(scroll_x, _view_width())
	_revived()


func _revive_cold() -> void:
	time_left = REVIVE_SECONDS
	_revived()


func _revived() -> void:
	_revives -= 1
	for i in 3:
		_effects.ring(_player.position + _board.position, 80.0 + i * 60.0, REVIVE_COLOR, 0.5 + i * 0.15)
	shake(10.0)
	Audio.play(&"revive")
	_hud.show_banner("不死鳥の炎", "復活！")
	_announce("phoenix")


func _hovered_cell() -> Vector2i:
	var mouse := get_viewport().get_mouse_position()
	if mouse.y < BOARD_TOP:
		return NO_CELL
	return _board.cell_of(_board.to_local(mouse))


func _on_block_broken(block: Rules.Block, from: Vector2, cell: Vector2i, by: Board.By) -> void:
	Audio.play(Audio.BREAK_SOUNDS[block])
	var amount := _block_heat(block)
	if _golden_left > 0.0:
		amount = maxf(amount, GOLDEN_HEAT)
	if _rolls(Cards.alchemy_chance(cards)):
		amount = _alchemy_heat(block)
		_announce("alch")
	_combo += 1
	_combo_left = COMBO_SECONDS
	amount = roundf(amount * Cards.combo_rate(cards, _combo) * 10.0) / 10.0
	for i in Cards.pieces(cards):
		_fly(_block_piece(block), amount, from, i * PIECE_DELAY, FEED_PITCH[block])
	if _rolls(Cards.spark_chance(cards)):
		_fly(_spark_piece(), Cards.SPARK_HEAT, from, SPARK_DELAY)
		_announce("spark")
	if Cards.sand_seconds(cards) > 0.0:
		time_left = minf(SAND_LIMIT, time_left + Cards.sand_seconds(cards))
	# 試作どおり、連鎖は掘ったときと連鎖したときだけ、爆裂は掘ったときだけ起きる。
	if by == Board.By.DIG or by == Board.By.CHAIN:
		_chain_from(block, cell)
	if by == Board.By.DIG and _rolls(Cards.blast_chance(cards)):
		_blast(cell, to_local(from))
	if Cards.drill_need(cards) > 0 and _drill_left <= 0.0:
		_drill_count += 1
		if _drill_count >= Cards.drill_need(cards):
			_drill_count = 0
			_drill_left = Cards.drill_seconds(cards)
			_hud.show_banner("DRILL RUSH!", "カーソルでなぞって掘りまくれ")
			_announce("drill")
			Audio.play(&"power")


## 素材の温度（目利きを含む）。
func _block_heat(block: Rules.Block) -> float:
	return Rules.heat[block] + Cards.heat_bonus(cards, block)


## 錬金術で上がった温度。木→石→銅→金→ダイヤ→15。
func _alchemy_heat(block: Rules.Block) -> float:
	match block:
		Rules.Block.WOOD:
			return _block_heat(Rules.Block.STONE)
		Rules.Block.STONE:
			return _block_heat(Rules.Block.COPPER)
		Rules.Block.COPPER:
			return _block_heat(Rules.Block.GOLD)
		Rules.Block.GOLD:
			return _block_heat(Rules.Block.DIAMOND)
	return ALCHEMY_TOP_HEAT


func _blast(cell: Vector2i, center: Vector2) -> void:
	_announce("blast")
	_effects.ring(center, Board.CELL * 2.0, BLAST_COLOR, 0.4)
	shake(7.0)
	Audio.play(&"boom")
	for x in range(-1, 2):
		for y in range(-1, 2):
			if x != 0 or y != 0:
				_board.break_block(cell + Vector2i(x, y), Board.By.BLAST)


## 上下左右の同じ素材を連鎖で壊す。壊れたブロックからさらに連鎖する。
func _chain_from(block: Rules.Block, cell: Vector2i) -> void:
	var chance := Cards.chain_chance(cards)
	if chance <= 0.0 or _chain_depth >= CHAIN_DEPTH:
		return
	_chain_depth += 1
	for direction: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
		var next := cell + direction
		if _board.block_at(next) == block and _rolls(chance):
			_announce("chain")
			_board.break_block(next, Board.By.CHAIN)
	_chain_depth -= 1


## 壊したブロックの小さな絵。
func _block_piece(block: Rules.Block) -> Node2D:
	var piece := Sprite2D.new()
	piece.texture = Board.TEXTURES[block]
	piece.region_enabled = true
	piece.region_rect = Board.TEXTURE_REGIONS[block]
	piece.scale = Vector2(PIECE_SIZE, PIECE_SIZE) / piece.region_rect.size
	return piece


## カード「火の粉」の粒（オレンジの四角）。
func _spark_piece() -> Node2D:
	var piece := Polygon2D.new()
	piece.polygon = PackedVector2Array([Vector2(-4, -4), Vector2(4, -4), Vector2(4, 4), Vector2(-4, 4)])
	piece.color = Cards.SPARK_COLOR
	return piece


func _fly(piece: Node2D, amount: float, from: Vector2, delay: float, pitch := 1.0) -> void:
	piece.position = from
	_flying.add_child(piece)
	var tween := piece.create_tween()
	tween.tween_interval(delay)
	tween.tween_property(piece, "position", _campfire.position, FLY_SECONDS) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(piece, "scale", piece.scale * 0.4, FLY_SECONDS)
	tween.tween_callback(func() -> void:
		piece.queue_free()
		add_heat(amount)
		_on_fed(amount, pitch))


## 素材が着いた手応え（0076）: 炎のはね・火花・数字と、小さな音（続けて鳴りすぎないよう間を空ける）。
func _on_fed(amount: float, pitch: float) -> void:
	if _over:
		return
	_campfire.feed(amount)
	if _feed_sound_at < 0.0 or elapsed - _feed_sound_at >= FEED_SOUND_GAP:
		_feed_sound_at = elapsed
		Audio.play(&"feed", pitch)


func _rolls(chance: float) -> bool:
	return chance > 0.0 and roll.call(chance)


func _end(cause: Cause) -> void:
	if _over:
		return
	_over = true
	set_process(false)
	for piece in _flying.get_children():
		piece.queue_free()
	Audio.play(&"game_over")
	finished.emit({
		"cause": cause,
		"phase": phase,
		"total_heat": total_heat,
		"seconds": elapsed,
	})


## 時間切れの警告の段。0 なし、1 文字と音、2 画面の縁も（0053）。
func warning_level() -> int:
	if time_left > Rules.warning_seconds:
		return 0
	return 2 if time_left <= Rules.warning_edge_seconds else 1


## 警告の間はカチカチを鳴らし、残りが減るほど間隔を詰める。警告に入ったフレームですぐ1回鳴らす。
func _step_warning(delta: float) -> void:
	if warning_level() == 0:
		_tick_wait = 0.0
		return
	_tick_wait -= delta
	if _tick_wait <= 0.0:
		_tick_wait += Rules.warning_tick_interval(time_left)
		_ticks += 1
		Audio.play(&"tick")
		_hud.tick()


func _refresh() -> void:
	_campfire.ratio = heat / Rules.target_heat(phase)
	_campfire.momentum = momentum()
	_check_blaze(_campfire.momentum)
	_hud.show_state(heat, Rules.target_heat(phase), time_left, phase, _scroll_speed() / Rules.base_scroll_speed, warning_level())


func _phase_seconds() -> float:
	return Rules.phase_seconds + Cards.extra_seconds(cards)


func _scroll_speed() -> float:
	if _freeze_left > 0.0 or _hold_left > 0.0:
		return 0.0
	return Rules.scroll_speed(phase) * Cards.scroll_rate(cards)


func _view_width() -> float:
	return get_viewport_rect().size.x
