class_name Mining
extends Node2D
## ランの状態（フェーズ・温度・残り時間・スクロール・ランの灰）を持ち、ゲームオーバーで finished を出す。
## ラン中の PRAY（#149）: Space か HUD のボタンで灰を払って1回引き、結果の窓を閉じるまでゲームを止める。
## 効くのはデッキの枠に入れたカードだけ（#150）。引いたカードは空き枠へ左から入れ、いっぱいなら窓の捨てる枠に置く（0127）。
## デッキの外にカードを1枚ホールドできる（効かない。#195）。窓ではホールド・デッキ・捨てる枠のあいだをドラッグで動かす。
## 窓の中の変更がランに効くのは、窓を閉じたとき（0127）。

signal finished(result: Dictionary)
## チュートリアルを終えたか飛ばした（main.gd が「見た」を残す）。
signal intro_closed
## PRAY でカードを引いた。level は引いて届いた Lv（入れなかったカードは 1）。main.gd が図鑑に残す（#153）。
signal card_found(id: String, level: int)

enum Cause { COLD, CAUGHT, GAVE_UP, GOAL }

const PRAY := preload("res://scenes/main/Pray.tscn")

## 素材が焚き火に着く音の高さ（0076）。高い素材ほど高い。
const FEED_PITCH: Dictionary[Rules.Block, float] = {
	Rules.Block.WOOD: 0.8, Rules.Block.STONE: 0.9, Rules.Block.COPPER: 1.0, Rules.Block.GOLD: 1.15, Rules.Block.DIAMOND: 1.3,
	Rules.Block.HARD: 1.3,
}
## 着く音を続けて鳴らさない間（秒）。
const FEED_SOUND_GAP := 0.05
## 炎が金・虹に入った瞬間（0076）: 段をはっきり下りるまで（金 1.5・虹 2.5 を下回るまで）もう一度は出さない。
const GOLD_REARM := 1.5
const RAINBOW_REARM := 2.5
const GOLD_SHAKE := 2.0
const RAINBOW_SHAKE := 4.0
const BOARD_TOP := 168.0
## 素材が壊れてから焚き火に着くまで（最初の片が着くとき）。
const FLY_SECONDS := Shards.FLY_SECONDS
## 祝福で2個目からずらして飛ばす秒数と、火の粉を遅らせる秒数（試作）。
const PIECE_DELAY := 0.07
const SPARK_DELAY := 0.1
## 連続採掘はこれより長く掘らないと切れる。
const STREAK_RESET_SECONDS := 0.4
## 連鎖が続く深さの上限（試作）。
const CHAIN_DEPTH := 12
## この秒数のうちに次を壊すとコンボが続く（試作）。
const COMBO_SECONDS := 1.6
## ダイヤの雨は左端の列を避ける（試作の +1 列目から）。置き場を探す回数。
const RAIN_SKIP_COLUMNS := 1
const RAIN_TRIES := 200
## カード「火の粉」の粒の一辺（px）。3px の片が 3×3 並ぶ。
const SPARK_SIDE := 9.0
const BLAST_COLOR := Color("ffb347")
const FREEZE_COLOR := Color("9fe8ff")
const RAIN_COLOR := Color("6ff3ff")
const SHAKE_DECAY := 30.0
const FIRST_DELAY := 0.5
const METEOR_SECONDS := 0.5
const METEOR_STAGGER := 0.12
const ERUPT_COLOR := Color("ff7a1a")
const REVIVE_COLOR := Color("ffb347")
## 黄金時代のあいだ、どの素材もこの温度より低くならない。
const GOLDEN_HEAT := 10.0
## 錬金術でダイヤとの差を求める基準の温度。
const ALCHEMY_TOP_HEAT := 15.0
## 不死鳥で温度不足から戻ったときの残り時間（試作）。
const REVIVE_SECONDS := 15.0
const REVIVE_FREEZE_SECONDS := 2.5
## PRAY の結果の窓を閉じてから次を引けるまで（Space の連打で引き直さないように。#133）。
const PRAY_AGAIN_SECONDS := 0.3
## ドリル中にカーソルの通り道を区切る細かさ（マス）。
const DRILL_STEP := 0.5
## 炎の勢いを測る秒数（直近この秒数に入った温度を見る）。
const MOMENTUM_SECONDS := 2.0
const CLEAR_COLOR := Color("fffaeb")
const NO_CELL := Vector2i(-1, -1)
## パーフェクト（0101）の金の輪の色・半径・秒数と、画面の揺れ。
const PERFECT_COLOR := Color("ffe27a")
const PERFECT_RING := 180.0
const PERFECT_RING_SECONDS := 0.7
const PERFECT_SHAKE := 6.0
## 左の空き列の行の真ん中（マス単位）。通り道の補助が効くように行の境目にしない。
const START_CELL := Vector2(2.5, 2.5)
const EMBER_CELL := Vector2i(START_CELL) + Rules.EMBER_OFFSET

## ランごとに盤面の seed を決める。テストは add_child の前に差し替えられる。
var board_seed := randi()
var time_attack := false
## 数値設定を変えた状態で始めたか、ラン中に数値設定を開いたら記録の対象外。
var time_attack_ranked := true
var phase := 1
var heat := 0.0
var total_heat := 0.0
var time_left := Rules.phase_seconds
## 残り秒数のゲージのいっぱい: フェーズの始めの制限時間（延長を含む）。途中で増えても変えない（0113）。
var time_full := Rules.phase_seconds
var elapsed := 0.0
var scroll_x := 0.0
## デッキに入っているカード {id: レベル}。効くのはこれだけ。ラン中の PRAY で増える。
## add_child の前に入れたカード（テスト）は、始めから枠に入れておく。
var cards: Dictionary = {}
## デッキの枠ごとのカードの id。空きは ""。
var deck: Array[String] = []
## ホールドしているカード {id: レベル}（1枚まで。#195）。ランには効かないが、同じカードを引けば Lv が上がる。
var held: Dictionary = {}
## このフェーズで、あと何回ホールドのカードとデッキのカードを入れ替えられるか（#195、0127）。フェーズの始めに Rules.hold_swaps に戻る。
var swaps_left := 0
## 結果の窓の捨てる枠のカード {id: レベル}（1枚まで。0127）。窓を閉じるか「もう一度」で捨てる。
var discard: Dictionary = {}
## 見つけたことのあるカード（main.gd が図鑑の記録を入れる）。ここにないカードを引くと「NEW」と大写しになる。
var seen: Dictionary = {}
## ランの灰（#149）。始めは Rules.run_start_ash、フェーズクリアでもらい、PRAY で払う。
var ash := 0
var _pray_plus_shown := false
## そのランで手に入れた灰の合計（始めの灰を含む）。ゲームオーバーの「獲得灰」（#153）。
var ash_earned := 0
## ラン中の PRAY の結果の窓。開いている間はゲームを止める。
var pray_window: Pray
## 窓を閉じてから次を引けるまでの残り秒数（ゲームの時間）。
var _pray_lock := 0.0
## PLAY と「もう一度」のどちらでも案内を出す（0230）。
var show_intro := false
var intro: Tutorial
## チュートリアルの間に進んだ elapsed。結果の「時間」から引く。
var _intro_seconds := 0.0
## 確率の判定。テストは常に当たり・常に外れに差し替える。
var roll: Callable = func(chance: float) -> bool: return randf() < chance
## 位置や個数のばらつき（ダイヤの雨など）。テストは seed を決める。
var rng := RandomNumberGenerator.new()

var _over := false
var _dig_shape: Array[Vector2i] = []
## ドリルラッシュが通り道の1点ごとに壊す形。採掘範囲カードがなければ1マス（0163）。
var _drill_shape: Array[Vector2i] = []
var _streak := 0.0
var _idle := 0.0
var _chain_depth := 0
var _combo := 0
var _combo_left := 0.0
## このフェーズで時の砂が足した秒数（0098）。
var _sand_added := 0.0
var _freeze_wait := 0.0
var _freeze_left := 0.0
## 不死鳥の復活のあとの停止。氷結と違い、画面のブロックの割合では解けない。
var _hold_left := 0.0
## 今の急スクロールの倍率（1 から Rules.rush_rate のあいだをなめらかに動く）。
var _rush := 1.0
## パーフェクト（0101）: このフェーズでもう出したか、前のフレームの画面のブロックの割合。
var _perfect_done := false
var _last_ratio := 0.0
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
var _ember_time := 0.0
@onready var _ember: Node2D = $Ui/Ember
@onready var _dark: ColorRect = $Ui/Dark
## ランで引いた枚数と、今の10枚のうちに R 以上が出たか（R 以上の保証をランの中で数える）。
var _pulls := 0
var _got_rare := false
## 窓を閉じたら光らせる枠（窓を開いている間にカードが入った・Lv が上がった枠。0112）。
var _glow_slots: Array[int] = []
## 窓を開いたときのホールドの id と残り回数。「もう一度」でも変えない（0175）。
var _opening_hold := ""
var _opening_swaps := 0
## 結果の窓を初めて開いたときのデッキのカード。窓を閉じたとき、これと比べて効果を当て直す（0127）。
var _window_cards: Dictionary = {}
## 時間切れの警告のカチカチ。次に鳴らすまでの秒数と、鳴らした回数（テストで数える）。
var _tick_wait := 0.0
var _ticks := 0
## ランの始めの枠の数と、今のフェーズの長さ（延長を除く）。ラン中に数値設定で変えても、次のラン・次のフェーズから効くように控える（#175）。
var _first_slots := 0
var _phase_base := 0.0
## 焚き火に入った温度の記録 [経過秒, 温度]（炎の勢い）。フェーズが変わったら空にする。
var _inflow: Array[Vector2] = []
var tuning := TuningPanel.new()
## 数値設定でデッキを直したラン（0111）。直した時点から、引いたカードと最高フェーズを記録しない。
var picked := false
var _band := TuningBand.new()

@onready var _board: Board = %Board
## 上の領域と盤面の後ろの坑道の景色（#128、#264）。盤面より奥に描く。
var _backdrop := Backdrop.new()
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
	Shards.prepare()
	add_child(_backdrop)
	move_child(_backdrop, 0)
	_board.position.y = BOARD_TOP
	rng.randomize()
	_board.setup(board_seed)
	_board.block_broken.connect(_on_block_broken)
	_board.add_child(popups)
	_player.position = START_CELL * Board.CELL
	# 延長の秒数は _apply_cards が足す。
	_first_slots = Rules.deck_slots
	_phase_base = Rules.phase_seconds
	time_left = _phase_base
	_apply_cards({})
	time_full = time_left
	for id: String in cards:
		deck.append(id)
		seen[id] = true
	while deck.size() < _first_slots:
		deck.append("")
	swaps_left = Rules.hold_swaps
	_show_deck()
	ash = Rules.run_start_ash
	ash_earned = ash
	_show_ash()
	_hud.pray_button.modulate.a = 1.0
	_pause_menu.gave_up.connect(_end.bind(Cause.GAVE_UP))
	_hud.pause_pressed.connect(_on_pause_pressed)
	_hud.pray_pressed.connect(pray.bind(true))
	_hud.pray_plus_pressed.connect(pray_plus)
	# 数値設定（0059）: 一時停止から開き、閉じたら移動速度とカードの一覧を今の数値に合わせる。赤い帯は HUD の右上・デッキ・PRAY のボタンを下げる。
	_band.toggled.connect(_hud.shift_for_band)
	add_child(_band)
	add_child(tuning)
	# ラン中はデッキの欄も出す（0111）。
	_pause_menu.tuning_requested.connect(_open_tuning)
	tuning.deck_changed.connect(_set_slot)
	tuning.closed.connect(apply_tuning)
	_board.scroll_to(scroll_x, _view_width())
	_effects.origin = _board.position
	_backdrop.scroll_to(scroll_x, _view_width())
	_campfire.lit = false
	for x in range(int(START_CELL.x) + 1, EMBER_CELL.x):
		_board.clear_block(Vector2i(x, EMBER_CELL.y))
	_board.place_ember(EMBER_CELL)
	_ember.position = _board.position + Vector2(EMBER_CELL) * Board.CELL
	_ember.draw.connect(_draw_ember)
	rain_diamonds()
	_refresh()
	if show_intro:
		_dark.hide()
		$Ui/Ember/Hint.hide()
		intro = Tutorial.new(self)
		$Ui.add_child(intro)
		intro.finished.connect(_finish_tutorial)


func _finish_tutorial() -> void:
	intro.restore_row()
	intro.hide()
	intro.queue_free()
	intro = null
	if not _campfire.lit:
		_dark.show()
		$Ui/Ember/Hint.show()
		_ember.queue_redraw()
	intro_closed.emit()


## カードが変わったら、毎フレームは読まない効果を当て直す。old は変わる前のカード。
## 延長は今のフェーズの残りにも足す。時間で発動するカードは、新しく入ったときと Lv が上がったときに最初の待ちを短くする。
## 盤面の素材の率はこれから作る列から効く。
func _apply_cards(old: Dictionary) -> void:
	_board.set_card_rates(Cards.diamond_bonus(cards), Cards.gold_chance(cards))
	for block: Rules.Block in Cards.CRUSH_IDS:
		_board.dig_time_rates[block] = Cards.dig_time_rate(cards, block)
	_player.speed = Rules.player_speed * Cards.move_speed(cards)
	_dig_shape = Cards.range_shape(cards)
	_drill_shape = Cards.drill_shape(cards)
	_pause_menu.show_abilities(Cards.abilities(cards))
	time_left += maxf(0.0, Cards.extra_seconds(cards) - Cards.extra_seconds(old))
	# 入れ替えで外れたら待ちを 0 にして、もう発動させない。
	_freeze_wait = _new_wait(_freeze_wait, Cards.freeze_interval(old), Cards.freeze_interval(cards))
	_meteor_wait = _new_wait(_meteor_wait, Cards.meteor_interval(old), Cards.meteor_interval(cards))
	_golden_wait = _new_wait(_golden_wait, Cards.golden_interval(old), Cards.golden_interval(cards))
	_magnet_wait = _new_wait(_magnet_wait, Cards.magnet_interval(old), Cards.magnet_interval(cards))
	# 流れる文字は2段。3枚目が出るまでに1段目を空けるため、表示時間の半分ずつずらす。
	var delay := FIRST_DELAY
	if Cards.level(cards, "freeze") > Cards.level(old, "freeze"):
		_freeze_wait = minf(minf(_freeze_wait, delay), Cards.freeze_interval(cards))
		delay += Hud.CARD_SECONDS / 2.0
	if Cards.level(cards, "meteor") > Cards.level(old, "meteor"):
		_meteor_wait = minf(minf(_meteor_wait, delay), Cards.meteor_interval(cards))
		delay += Hud.CARD_SECONDS / 2.0
	if Cards.level(cards, "golden") > Cards.level(old, "golden"):
		_golden_wait = minf(minf(_golden_wait, delay), Cards.golden_interval(cards))
	if Cards.level(cards, "magnet") > Cards.level(old, "magnet"):
		_magnet_wait = minf(minf(_magnet_wait, FIRST_DELAY), Cards.magnet_interval(cards))
	# 入れ替えで外れたら、発動中の効果もその場で消す（#172）。もう落ちている隕石はそのまま落とす。
	if Cards.level(cards, "golden") == 0:
		_golden_left = 0.0
	if Cards.level(cards, "freeze") == 0:
		_freeze_left = 0.0
	if Cards.level(cards, "drill") == 0:
		_drill_left = 0.0
		_drill_count = 0


## 最初の待ちを短くする前の値。入ったら間隔を返し、外れたら 0、入ったままなら今の待ちを続ける。
func _new_wait(wait: float, old_interval: float, interval: float) -> float:
	if interval <= 0.0:
		return 0.0
	return interval if old_interval <= 0.0 else wait


## 灰を払って1回引き、結果の窓を出してゲームを止める。灰が足りなければボタンを揺らして断る。
## 一時停止・結果の窓を出している間と、ゲームオーバーのあとは引けない。
## by_button は HUD の PRAY ボタンで押したとき。引けたらボタンの押した音を鳴らす（Space では鳴らさない。0099）。
func pray(by_button := false) -> void:
	_open_pray(by_button, false)


func pray_plus(by_button := true) -> void:
	_open_pray(by_button, true)


func _show_ash() -> void:
	_hud.show_ash(ash)
	if not _pray_plus_shown and ash >= Rules.pray_plus_cost:
		_pray_plus_shown = true
		_hud.reveal_pray_plus()


func _pray_blocked() -> bool:
	return _over or is_instance_valid(pray_window) or get_tree().paused or _pray_lock > 0.0


func _update_pray_hint() -> void:
	var left := _player.position.x - Player.SIZE.x / 2.0 - scroll_x
	_hud.set_pray_hint(left <= 3 * Board.CELL and _campfire.lit and not _pray_blocked() and not _cannot_pray(false))


func _open_pray(by_button: bool, plus: bool) -> void:
	if _pray_blocked() or (intro and (intro.stage != 6 or plus)):
		return
	if not _campfire.lit or _cannot_pray(plus):
		_hud.deny_pray(plus)
		Audio.play(&"menu_select", 0.7)
		return
	if by_button:
		Audio.play(&"menu_select")
	_glow_slots.clear()
	_streak = 0.0
	_hud.set_pray_hint(false)
	pray_window = PRAY.instantiate()
	pray_window.pray_plus = plus
	pray_window.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	# 止まって途中で残った PHASE の大きな文字（z_index 1）より手前に出す。
	pray_window.z_index = 2
	pray_window.closing.connect(Audio.resume_run_music)
	pray_window.closed.connect(_on_pray_closed)
	pray_window.again_pressed.connect(_pray_again)
	pray_window.moved.connect(_move)
	$Ui.add_child(pray_window)
	if intro:
		$Ui.move_child(intro, -1)
		intro.advance()
	pray_window.open()
	_window_cards = cards.duplicate()
	_opening_hold = _id_at(deck.size())
	_opening_swaps = swaps_left
	_draw_card()
	get_tree().paused = true
	Audio.play_run_pray_music()


## 結果の窓の「もう一度」（0112）。閉じずに次の1枚を引き、同じ窓で出し直す。引けなければ窓のボタンを揺らして断る。
func _pray_again(by_button: bool) -> void:
	if _cannot_pray(pray_window.pray_plus):
		pray_window.deny_again()
		Audio.play(&"menu_select", 0.7)
		return
	if by_button:
		Audio.play(&"menu_select")
	# 捨てる枠に残したカードは、次を引く前に捨てる（0127）。効果を当て直すのは窓を閉じたとき。
	discard.clear()
	_draw_card(true)


## 灰が足りないか、デッキで全部のカードが上限で引けるカードがない（#175）。
func _cannot_pray(plus: bool) -> bool:
	return ash < _pray_cost(plus) or not Gacha.can_pull(_maxed(), "SR" if plus else "N")


func _pray_cost(plus: bool) -> int:
	return Rules.pray_plus_cost if plus else Gacha.cost(1)


## デッキとホールドで上限のカード。抽選から抜く（#151、#195）。
func _maxed() -> Array[String]:
	var maxed: Array[String] = []
	var all := cards.merged(held)
	for id: String in all:
		if all[id] >= Cards.MAX_LEVEL:
			maxed.append(id)
	if time_attack:
		for id in ["time", "sand"]:
			if id not in maxed:
				maxed.append(id)
	return maxed


## 灰を払って1枚引き、結果の窓に出す。デッキかホールドにあれば Lv が上がる。なければ空き枠の左から入れ、いっぱいなら捨てる枠に置く。
## ランに効かせるのは窓を閉じたとき（0127）。
func _draw_card(again := false) -> void:
	var ash_before := ash
	var result := Gacha.pull(cards.merged(held), 1, rng, _pulls, _got_rare, _maxed(), "SR" if pray_window.pray_plus else "N")
	_pulls += 1
	_got_rare = result.got_rare
	ash -= _pray_cost(pray_window.pray_plus)
	var draw: Dictionary = result.draws[0]
	draw.new = not seen.has(draw.id)
	seen[draw.id] = true
	if not picked:
		card_found.emit(draw.id, draw.level)
	var from_level := int(held.get(draw.id, cards.get(draw.id, 0)))
	var slot := deck.size() if held.has(draw.id) else deck.find(draw.id)
	if slot < 0:
		slot = deck.find("")
		if slot >= 0:
			deck[slot] = draw.id
	if slot < 0:
		discard = {draw.id: draw.level}
	elif slot == deck.size():
		held[draw.id] = draw.level
		_glow_slots.append(slot)
	else:
		cards = cards.merged({draw.id: draw.level}, true)
		_glow_slots.append(slot)
	_show_ash()
	pray_window.show_run_results(result, ash_before, ash, slot if slot >= 0 else deck.size() + 1, from_level, again)
	pray_window.dim_again(ash < _pray_cost(pray_window.pray_plus))
	_show_deck()


## HUD・一時停止と、開いていれば結果の窓のデッキとホールドの枠を出し直す。
func _show_deck() -> void:
	var levels := cards.merged(held)
	_hud.show_deck(deck, levels, _id_at(deck.size()))
	_pause_menu.show_held(held)
	if is_instance_valid(pray_window):
		levels.merge(discard)
		pray_window.show_deck(deck, levels, _id_at(deck.size()), _id_at(deck.size() + 1), swaps_left, _opening_swaps)


## その枠のカードの id。ホールドの枠は deck.size()、捨てる枠は deck.size() + 1。空きは ""。
func _id_at(slot: int) -> String:
	if slot >= deck.size():
		var box := held if slot == deck.size() else discard
		return "" if box.is_empty() else box.keys()[0]
	return deck[slot]


func _on_pray_closed() -> void:
	pray_window.queue_free()
	pray_window = null
	_opening_hold = ""
	_opening_swaps = 0
	# 捨てる枠に残ったカードを捨て、窓を開いたときのデッキと比べて効果を当て直す（0127）。
	discard.clear()
	_apply_cards(_window_cards)
	_pray_lock = PRAY_AGAIN_SECONDS
	get_tree().paused = false
	Audio.end_run_pray_music()
	# 同じ枠に何度入っても1回だけ光らせる。あとで外した・動かした枠は光らせない。
	for slot in deck.size() + 1:
		if _glow_slots.has(slot) and _id_at(slot) != "":
			_hud.deck_view.glow(slot)


## フェーズが進んで枠が増えるなら、右に空き枠を足して光らせる（#152）。
func _grow_deck() -> void:
	var grown := deck.size()
	while deck.size() < Rules.deck_slots_at(phase, _first_slots):
		deck.append("")
	if deck.size() > grown:
		_show_deck()
		for slot in range(grown, deck.size()):
			_hud.deck_view.glow(slot)


## 結果の窓で from の枠のカードを to の枠に落とした（0127）。カードの入った枠なら入れ替わり、空いた枠ならそこへ動く。
## 窓を開いたときと違うカードがホールドに残るなら、引いたばかりでも1回使う（0175）。
## 使い切っていたら動かさず、窓の帯で知らせる。ランに効かせるのは窓を閉じたとき。
func _move(from: int, to: int) -> void:
	var a := _id_at(from)
	var b := _id_at(to)
	if from == to or a == "":
		return
	var hold := deck.size()
	var next_hold := a if to == hold else (b if from == hold else _id_at(hold))
	var counted := next_hold != "" and next_hold != _opening_hold
	if counted and _opening_swaps <= 0:
		if is_instance_valid(pray_window):
			pray_window.refuse_swap()
		return
	var card := _take(from)
	var other := _take(to)
	_put(to, card)
	_put(from, other)
	swaps_left = _opening_swaps - int(counted)
	_glow_slots.append_array([from, to])
	_show_deck()


## その枠のカードを取り出して枠を空ける。[id, Lv]（空きは ["", 0]）。
func _take(slot: int) -> Array:
	var id := _id_at(slot)
	var level: int = cards.merged(held).merged(discard).get(id, 0)
	if slot == deck.size():
		held.clear()
	elif slot > deck.size():
		discard.clear()
	else:
		cards.erase(id)
		deck[slot] = ""
	return [id, level]


func _put(slot: int, card: Array) -> void:
	if card[0] == "":
		return
	if slot == deck.size():
		held = {card[0]: card[1]}
	elif slot > deck.size():
		discard = {card[0]: card[1]}
	else:
		deck[slot] = card[0]
		cards[card[0]] = card[1]


## 数値設定のデッキの欄で枠を直した（0111）。id が空なら空き枠にする。すぐ効かせ、このランは記録しない印を付ける。
func _set_slot(slot: int, id: String, level: int) -> void:
	var before := cards.duplicate()
	cards.erase(deck[slot])
	deck[slot] = id
	if id != "":
		cards[id] = level
	picked = true
	_band.picked = true
	_apply_cards(before)
	_show_deck()


func _open_tuning() -> void:
	if time_attack:
		time_attack_ranked = false
	tuning.open(deck, cards)


## 数値設定で直した値のうち、ランの始めに一度だけ読むものを入れ直す。
func apply_tuning() -> void:
	_player.speed = Rules.player_speed * Cards.move_speed(cards)
	_pause_menu.show_abilities(Cards.abilities(cards))
	_show_ash()
	if not _campfire.lit:
		_hud.pray_button.modulate.a = 1.0
		_refresh()


func _process(delta: float) -> void:
	# フレームが跳んでも、スクロールと残り時間を一度に進めすぎない（0057）。
	step(minf(delta, Rules.max_frame_seconds), Input.get_vector("move_left", "move_right", "move_up", "move_down"), _hovered_cell())
	_update_pray_hint()


## ゲームから離れたら一時停止を開く。戻っても自分で再開する（0057）。Web でどちらが届くか分からないので両方を受ける。
func _notification(what: int) -> void:
	if intro and what in [NOTIFICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		intro._held_moves.clear()
	if what == NOTIFICATION_PAUSED and is_node_ready():
		_hud.set_pray_hint(false)
	# PRAY の結果の窓を出している間はもう止まっているので、一時停止は重ねない。
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT] and not _over and not _pause_menu.visible \
			and not is_instance_valid(pray_window):
		_pause_menu.open()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not _over:
		get_viewport().set_input_as_handled()
		_on_pause_pressed()
	elif event.is_action_pressed("pray") and not event.is_echo():
		# 開いた窓が同じ Space を「飛ばす」と受けないよう、先に受けたことにする。
		get_viewport().set_input_as_handled()
		pray()


## Esc と右上の「II」（0078、0085）で、音を鳴らして一時停止を開く。ゲームオーバーのあとと一時停止中は開かない。
func _on_pause_pressed() -> void:
	if _over or _pause_menu.visible:
		return
	Audio.play(&"menu_select")
	_pause_menu.open()


## 着火してから、チュートリアルを除いて進んだ秒数。結果の「時間」とタイムアタックのタイムに使う。
func play_seconds() -> float:
	return elapsed - _intro_seconds


## 1フレーム分進める。テストは _process を止めてこれを直接呼ぶ。
func step(delta: float, direction: Vector2, hovered: Vector2i) -> void:
	if _over:
		return
	# 焚き火は画面の横の真ん中（0102）。ウィンドウが横に広いときも真ん中に置く。
	_campfire.position.x = _view_width() / 2.0
	if intro:
		if intro.stage != 4:
			direction = Vector2.ZERO
		elif not intro._held_moves.is_empty():
			for action in intro._held_moves.duplicate():
				if not Input.is_action_pressed(action):
					intro._held_moves.erase(action)
			if (&"move_left" in intro._held_moves and direction.x < 0) or (&"move_right" in intro._held_moves and direction.x > 0):
				direction.x = 0
			if (&"move_up" in intro._held_moves and direction.y < 0) or (&"move_down" in intro._held_moves and direction.y > 0):
				direction.y = 0
		if intro.stage != 1 and intro._free_move_left <= 0.0:
			hovered = NO_CELL
	if not _campfire.lit:
		_step_ember(delta, direction, hovered)
		return
	elapsed += delta
	if intro:
		_intro_seconds += delta
	else:
		time_left -= delta
	_pray_lock = maxf(_pray_lock - delta, 0.0)
	# 画面のブロックは前のフレームの視界で1回だけ数える。
	var ratio := _board.visible_block_ratio()
	# 残っていた画面のブロックが全部なくなった瞬間だけ数える（空のまま次のフェーズに入っても出さない）。
	if ratio == 0.0 and _last_ratio > 0.0 and not _perfect_done:
		_perfect()
	_last_ratio = ratio
	_step_timers(delta, ratio)
	# 止まっている間は急スクロールを上げず、明けてから上げる。
	var rush_target := Rules.rush_rate if ratio == 0.0 and _scroll_speed() > 0.0 else 1.0
	_rush = move_toward(_rush, rush_target, absf(Rules.rush_rate - 1.0) / maxf(Rules.rush_ramp_seconds, 0.001) * delta)
	scroll_x += _scroll_speed() * _rush * delta
	_board.scroll_to(scroll_x, _view_width())
	_effects.origin = _board.position
	_backdrop.scroll_to(scroll_x, _view_width())
	var before := _player.position
	_player.move(direction, delta, _board, scroll_x, scroll_x + _view_width())
	popups.position = (_player.position + Vector2(0, -Player.SIZE.y / 2.0 - SkillPopups.SIZE / 2.0 - 6.0)).round()
	popups.step(delta)
	var dug := false
	_effects.outline.clear()
	# ドリル中も、カーソルの位置はふだんどおり採掘範囲の形で掘る（0056）。
	if hovered != NO_CELL and _drill_left > 0.0:
		dug = _drill(hovered)
	# 採掘範囲の線（#189）は盤面の上下の外を切った形で囲む。HUD の上（NO_CELL）では出さない。
	var range_cells: Array[Vector2i] = []
	if hovered != NO_CELL:
		var amount := delta * dig_rate()
		# 範囲の各マスがそれぞれ1マス分の速さで進む。カーソルが空きマスでも範囲のブロックは掘る。
		for offset in _dig_shape:
			dug = _board.dig(hovered + offset, amount) or dug
			if hovered.y + offset.y >= 0 and hovered.y + offset.y < ColumnGenerator.ROWS:
				range_cells.append(hovered + offset)
	_effects.range_outline = Effects.perimeter(range_cells)
	_last_hovered = hovered
	# 掘ったあとに戻すので、このフレームに掘ったマスは戻らない（0082、#175）。
	_board.restore(delta)
	if intro and intro.stage == 4:
		if intro._free_move_left > 0.0:
			intro._free_move_left -= delta
			if intro._free_move_left <= 0.0:
				intro.advance()
		elif before != _player.position:
			intro._free_move_left = 2.0
	_player.swing(dug, delta)
	if dug:
		_streak += delta
		_idle = 0.0
	else:
		_idle += delta
		if _idle > STREAK_RESET_SECONDS:
			_streak = 0.0
	if _player.right_edge() < scroll_x:
		if Cards.revives(cards) > 0:
			_revive_caught()
		else:
			_end(Cause.CAUGHT)
	elif not time_attack and time_left <= 0.0:
		if Cards.revives(cards) > 0:
			_revive_cold()
		else:
			_end(Cause.COLD)
	if not _over:
		_step_warning(delta)
		# 炎が虹の間は BGM を盛り上がる曲にする（0060）。
		Audio.set_rainbow(momentum() >= Campfire.RAINBOW_MOMENTUM, delta)
		_refresh()


## 着火前は移動と火種1マスの採掘だけを進める。飛んでいる間もゲームの時間は止める。
func _step_ember(delta: float, direction: Vector2, hovered: Vector2i) -> void:
	_player.move(direction, delta, _board, scroll_x, scroll_x + _view_width())
	var dug := hovered == EMBER_CELL and _board.dig(EMBER_CELL, delta)
	_last_hovered = EMBER_CELL if dug else NO_CELL
	_board.restore(delta)
	_player.swing(dug, delta)
	_ember_time += delta
	_ember.queue_redraw()


## HUD を覆う幕の手前に、火種とヒビ、枠、案内を描く。
func _draw_ember() -> void:
	var rect := Rect2(Vector2.ZERO, Vector2.ONE * Board.CELL)
	var light := 1.0 + 0.2 * sin(TAU * _ember_time)
	var block := Rules.Block.EMBER
	_ember.draw_texture_rect_region(Board.TEXTURES[block], rect, Board.TEXTURE_REGIONS[block], Color(light, light, light))
	var progress := _board.progress_at(EMBER_CELL) / Rules.EMBER_DIG_SECONDS
	if progress > 0.0:
		_ember.draw_rect(rect, Board.DIGGING_TINT)
		Board.draw_cracks(_ember, rect, progress, Board.crack_variant(EMBER_CELL), block)
	if _last_hovered == EMBER_CELL:
		for edge in Effects.perimeter([Vector2i.ZERO]):
			_ember.draw_rect(edge, Effects.RANGE_COLOR)
	if not intro:
		_ember.draw_colored_polygon(PackedVector2Array([Vector2(10, -9), Vector2(22, -9), Vector2(16, -2)]), Color.WHITE)


func _ignite() -> void:
	if _over or _campfire.lit:
		return
	_campfire.lit = true
	_show_ash()
	_hud.show_phase(1)
	# 数値設定でフェーズが長く、火種だけで金・虹に届いても着火の演出だけを出す。
	var pace := Rules.EMBER_HEAT / (Rules.target_heat(phase) / _phase_seconds() * MOMENTUM_SECONDS)
	_gold_armed = pace < Campfire.GOLD_MOMENTUM
	_rainbow_armed = pace < Campfire.RAINBOW_MOMENTUM
	add_heat(Rules.EMBER_HEAT)
	_on_fed(Rules.EMBER_HEAT, FEED_PITCH[Rules.Block.STONE])
	_campfire.blaze()
	_effects.ring(_campfire.position + Vector2(0, -18), 60.0, Color.WHITE, 0.5)
	Audio.play(&"blaze", 1.3)
	var fade := create_tween()
	fade.tween_property(_dark, "color:a", 0.0, 0.5)
	fade.tween_callback(_dark.hide)


func add_heat(amount: float) -> void:
	if _over:
		return
	heat += amount
	total_heat += amount
	_inflow.append(Vector2(elapsed, amount))
	if heat >= Rules.target_heat(phase):
		# クリアしたときの残り秒数とフェーズで、ランの灰をもらう（#149）。
		var gain := Rules.clear_ash(maxf(time_left, 0.0), phase, Cards.ash_multiplier(cards))
		ash += gain
		ash_earned += gain
		_show_ash()
		_hud.float_ash(gain)
		_inflow.clear()
		_effects.ring(_campfire.position, 120.0, CLEAR_COLOR, 0.6)
		var over := heat - Rules.target_heat(phase)
		phase += 1
		if time_attack and phase >= Rules.TIME_ATTACK_GOAL:
			Audio.play(&"phase_clear")
			_end(Cause.GOAL)
			return
		heat = over * Cards.erupt_rate(cards)
		if Cards.erupt_rate(cards) > 0.0:
			_erupt()
		_phase_base = Rules.phase_seconds
		time_left = _phase_seconds()
		time_full = time_left
		_perfect_done = false
		_sand_added = 0.0
		swaps_left = Rules.hold_swaps
		Audio.play(&"phase_clear")
		_hud.show_phase(phase)
		_grow_deck()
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
	return Cards.dig_speed(cards) * (1.0 + Cards.streak_cap(cards) * minf(1.0, _streak / 20.0))


## 見えている列のどこかのブロックをダイヤに変える（カード「ダイヤの雨」）。
func rain_diamonds() -> void:
	# 左端の列を避け、全部見えている右端の列まで（#174）。
	var left := floori(scroll_x / Board.CELL) + RAIN_SKIP_COLUMNS
	var right := floori((scroll_x + _view_width()) / Board.CELL) - 1
	var count := Cards.rain_count(cards)
	var tries := 0
	while count > 0 and tries < RAIN_TRIES and right >= left:
		tries += 1
		var cell := Vector2i(rng.randi_range(left, right), rng.randi_range(0, ColumnGenerator.ROWS - 1))
		var block := _board.block_at(cell)
		# 硬いブロックはダイヤに変えない（0138）。
		if block in [Rules.Block.EMPTY, Rules.Block.DIAMOND, Rules.Block.EMBER, Rules.Block.HARD]:
			continue
		_board.set_block(cell, Rules.Block.DIAMOND)
		if count == Cards.rain_count(cards):
			_announce("rain")
		_effects.ring(_board.position + (Vector2(cell) + Vector2(0.5, 0.5)) * Board.CELL, Board.CELL, RAIN_COLOR, 0.4)
		count -= 1


## ドリル中か（カード「ドリルラッシュ」）。
func is_drilling() -> bool:
	return _drill_left > 0.0


## 炎が金・虹に入った瞬間に一度だけ、揺れ・火が一瞬大きくなる・音（虹は白い輪も）を出す。段をはっきり下りたらまた出せる。
func _check_blaze(pace: float) -> void:
	if pace < GOLD_REARM:
		_gold_armed = true
	if pace < RAINBOW_REARM:
		_rainbow_armed = true
	if _rainbow_armed and pace >= Campfire.RAINBOW_MOMENTUM:
		_rainbow_armed = false
		_gold_armed = false
		shake(RAINBOW_SHAKE)
		_campfire.blaze()
		_effects.ring(_campfire.position + Vector2(0, -18), 60.0, Color.WHITE, 0.5)
		Audio.play(&"blaze", 1.3)
	elif _gold_armed and pace >= Campfire.GOLD_MOMENTUM:
		_gold_armed = false
		shake(GOLD_SHAKE)
		_campfire.blaze()
		Audio.play(&"blaze")


## 画面に見えているブロックを全部掘りきった（0101）。演出だけで、ご褒美はない。
func _perfect() -> void:
	_perfect_done = true
	_hud.show_perfect()
	_hud.flash()
	_effects.ring(Vector2(_view_width() / 2.0, BOARD_TOP + 96.0), PERFECT_RING, PERFECT_COLOR, PERFECT_RING_SECONDS)
	Audio.play(&"perfect")
	shake(PERFECT_SHAKE)


## 画面を揺らす。強さはピクセル。
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## カードが発動した瞬間を知らせる（0066）。壊すたび・一定の間隔で起きるもの（祝福・コンボ炎・磁石）は呼ばない。時の砂は足したときに呼ぶ（0098）。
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
			_streak = 0.0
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
		# 着弾の点の飛び散りは Effects が出す（0106）。
		_effects.meteor(target, i * METEOR_STAGGER, METEOR_SECONDS, func() -> void:
			shake(6.0)
			Audio.play(&"boom")
			for x in range(-1, 2):
				for y in range(-1, 2):
					_board.break_block(cell + Vector2i(x, y), Board.By.METEOR))


## 画面内（少しでも見えている列。#174）でキャラにいちばん近いブロックを1つ焚き火へ送る。
func _magnet() -> void:
	var left := floori(scroll_x / Board.CELL)
	var right := ceili((scroll_x + _view_width()) / Board.CELL) - 1
	var best := NO_CELL
	var best_distance := INF
	for x in range(left, right + 1):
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


## 前のフレームのカーソルから今のカーソルまでを、採掘範囲カードの形で即座に壊す。貫通掘りでは広げない（0163）。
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
	_streak = 0.0
	_hold_left = REVIVE_FREEZE_SECONDS
	_board.scroll_to(scroll_x, _view_width())
	_effects.origin = _board.position
	_backdrop.scroll_to(scroll_x, _view_width())
	_revived()


func _revive_cold() -> void:
	time_left = REVIVE_SECONDS
	_revived()


## 不死鳥の残りの回数を1つ使う。0 になったらデッキから外して枠を空ける（0120）。
func _revived() -> void:
	var before := cards.duplicate()
	var left := Cards.revives(cards) - 1
	if left > 0:
		cards["phoenix"] = left
	else:
		cards.erase("phoenix")
		var slot := deck.find("phoenix")
		if slot >= 0:
			deck[slot] = ""
	_apply_cards(before)
	_show_deck()
	for i in 3:
		_effects.ring(_player.position + _board.position, 80.0 + i * 60.0, REVIVE_COLOR, 0.5 + i * 0.15)
	shake(10.0)
	Audio.play(&"revive")
	_hud.show_banner("不死鳥の炎", "復活！")
	_announce("phoenix")


func _hovered_cell() -> Vector2i:
	var mouse := get_viewport().get_mouse_position()
	if mouse.y < BOARD_TOP or (intro and intro.skip.get_global_rect().has_point(mouse)):
		return NO_CELL
	return _board.cell_of(_board.to_local(mouse))


func _block_shards(block: Rules.Block, from: Vector2) -> Shards:
	var piece := Shards.of_block(block, from)
	if intro and not _over:
		piece._flight_seconds *= 2.0
	return piece


func _on_block_broken(block: Rules.Block, from: Vector2, cell: Vector2i, by: Board.By) -> void:
	_effects.break_fx(cell, block)
	Audio.play(Audio.BREAK_SOUNDS[block])
	if block == Rules.Block.EMBER:
		_ember.hide()
		var piece := _block_shards(block, from)
		piece.target = _campfire.position
		piece.landed.connect(_ignite, CONNECT_ONE_SHOT)
		if intro:
			piece.z_index = intro.z_index + 1
			intro.advance()
		$Ui/EmberShards.add_child(piece)
		return
	var amount := _block_heat(block)
	if _golden_left > 0.0:
		amount = maxf(amount, GOLDEN_HEAT)
	# 硬いブロックは錬金術でも上がらない。乱数は今どおり引く（0138）。
	if _rolls(Cards.alchemy_chance(cards)) and block != Rules.Block.HARD:
		amount += _alchemy_heat(block) - Rules.heat[block]
		_announce("alch")
	_combo += 1
	_combo_left = COMBO_SECONDS
	amount = roundf(amount * Cards.combo_rate(cards, _combo) * 10.0) / 10.0
	for i in Cards.pieces(cards):
		_fly(_block_shards(block, from), amount, i * PIECE_DELAY, FEED_PITCH[block])
	if _rolls(Cards.spark_chance(cards)):
		_fly(Shards.of_square(Cards.SPARK_COLOR, from, SPARK_SIDE), Cards.SPARK_HEAT, SPARK_DELAY)
		_announce("spark")
	# 時の砂（0098）: 残りが警告の秒数以下のときだけ足す。警告の秒数とフェーズの上限は超えない。
	if time_left <= Rules.warning_seconds:
		var add := minf(Cards.sand_seconds(cards), minf(Cards.sand_budget(cards) - _sand_added, Rules.warning_seconds - time_left))
		# 足し続けた誤差で残ったわずかな秒数では、足さずアイコンも出さない。
		if add >= 0.001:
			time_left += add
			_sand_added += add
			_announce("sand")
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


## 錬金術で差を求める上位素材の温度（目利きを含む）。木→石→銅→金→ダイヤ→15。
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


## 粒を焚き火へ流し込む。最初の片が着いたときに温度が上がる（0014・0088）。
func _fly(piece: Shards, amount: float, delay: float, pitch := 1.0) -> void:
	piece.target = _campfire.position
	piece.elapsed = -delay
	piece.landed.connect(func() -> void:
		add_heat(amount)
		_on_fed(amount, pitch))
	_flying.add_child(piece)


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
	_hud.set_pray_hint(false)
	set_process(false)
	for piece in _flying.get_children():
		piece.queue_free()
	finished.emit({
		"cause": cause,
		"phase": phase,
		"total_heat": total_heat,
		"seconds": play_seconds(),
		"seed": board_seed,
		"deck": deck.duplicate(),
		"cards": cards.duplicate(),
		"held": held.duplicate(),
		"ash_earned": ash_earned,
		"picked": picked,
		"time_attack": time_attack,
		"time_attack_ranked": time_attack_ranked,
		"time_attack_ms": roundi(play_seconds() * 1000.0),
	})


## 時間切れの警告の段。0 なし、1 文字と音、2 画面の縁も（0053）。
func warning_level() -> int:
	if time_attack or not _campfire.lit or time_left > Rules.warning_seconds:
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
	_campfire.target = Rules.target_heat(phase)
	_campfire.ratio = heat / _campfire.target
	_campfire.tier = 2 if _campfire.rainbow > 0.5 else (1 if _campfire.gold > 0.5 else 0)
	_campfire.momentum = momentum()
	_check_blaze(_campfire.momentum)
	_hud.show_state(heat, _campfire.target, time_left, time_full, phase, _scroll_speed() / Rules.base_scroll_speed if Rules.base_scroll_speed > 0.0 else 0.0, warning_level(), _campfire.tier)
	if time_attack:
		_hud.show_time_attack(phase, play_seconds())
	_campfire.pop_ratio = _hud._heat_fx.ratio


func _phase_seconds() -> float:
	return _phase_base + Cards.extra_seconds(cards)


func _scroll_speed() -> float:
	if intro or not _campfire.lit or _freeze_left > 0.0 or _hold_left > 0.0:
		return 0.0
	return Rules.scroll_speed(phase) * Cards.scroll_rate(cards)


func _view_width() -> float:
	return get_viewport_rect().size.x
