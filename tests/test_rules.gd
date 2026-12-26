extends SceneTree

var _failures := 0


func _init() -> void:
	# ほかのテストが Rules を書き換える前に、数値の初期値で表と比べる。
	_check(Rules.format_time_attack(0) == "未記録" and Rules.format_time_attack(62345) == "1:02.345", "タイムの表示は分・秒・ミリ秒")
	_run_card_table()
	_run_ui_skin()
	_run_card_sheet()
	_run_backdrop()
	_check(Rules.EMBER_HEAT == 10.0 and Rules.EMBER_DIG_SECONDS == 2.0, "the ember gives ten heat in two seconds")
	_check(Rules.dig_seconds[Rules.Block.HARD] == 10.0 and Rules.heat[Rules.Block.HARD] == 10.0, "a hard block takes ten seconds and gives ten heat")
	var ember_board := Board.new()
	ember_board.setup(1)
	ember_board.clear_block(Vector2i(5, 2))
	ember_board.place_ember(Vector2i(5, 2))
	_check(ember_board.block_at(Vector2i(5, 2)) == Rules.Block.EMBER, "the ember can occupy an empty cell")
	ember_board.free()
	# 序盤の補正だけを固定し、フェーズ5以降は元の式に戻ることを確かめる。
	Rules.early_heat_relief = 10.0
	Rules.early_scroll_relief = 0.075
	_check(Rules.target_heat(1) == 60.0, "フェーズ1の目標は60")
	_check(Rules.target_heat(2) == 95.0, "フェーズ2の目標は95")
	_check(Rules.target_heat(3) == 132.0, "フェーズ3の目標は132")
	_check(Rules.target_heat(4) == 171.0 and Rules.target_heat(5) == 212.0 and Rules.target_heat(10) == 397.0,
		"フェーズ5から元の目標に戻る")

	Rules.base_scroll_speed = 10.0
	_check(is_equal_approx(Rules.scroll_speed(1), 7.0), "フェーズ1は基準の70%")
	_check(is_equal_approx(Rules.scroll_speed(2), 8.95) and is_equal_approx(Rules.scroll_speed(3), 10.9), "序盤は徐々に速くなる")
	_check(is_equal_approx(Rules.scroll_speed(4), 12.85) and is_equal_approx(Rules.scroll_speed(5), 14.8)
		and is_equal_approx(Rules.scroll_speed(10), 20.8), "フェーズ5から元の速さに戻る")
	Rules.warning_seconds = 10.0
	Rules.warning_tick_slow = 1.0
	Rules.warning_tick_fast = 0.25
	_check(is_equal_approx(Rules.warning_tick_interval(10.0), 1.0), "the warning ticks every second at first")
	_check(is_equal_approx(Rules.warning_tick_interval(5.0), 0.625), "the tick interval shrinks in proportion")
	_check(is_equal_approx(Rules.warning_tick_interval(0.0), 0.25), "the warning ticks fastest at zero")
	_check(Rules.warning_tick_interval(20.0) == 1.0 and Rules.warning_tick_interval(-1.0) == 0.25, "the interval stays between slow and fast")

	var a := ColumnGenerator.new(42)
	var b := ColumnGenerator.new(42)
	var same := true
	var open := true
	var valid := true
	for i in 40:
		var column_a := a.column(i)
		same = same and column_a == b.column(i)
		valid = valid and column_a.size() == ColumnGenerator.ROWS
		if i < ColumnGenerator.OPEN_COLUMNS:
			open = open and column_a.all(func(block: Rules.Block) -> bool: return block == Rules.Block.EMPTY)
	_check(same, "the same seed gives the same columns")
	_check(open, "the first five columns are empty")
	_check(valid, "every column has six rows")
	var other := ColumnGenerator.new(7)
	var differs := false
	for i in 40:
		differs = differs or other.column(i) != ColumnGenerator.new(42).column(i)
	_check(differs, "another seed gives another board")
	var plain := ColumnGenerator.new(42)
	var shiny := ColumnGenerator.new(42, 0.15)
	var plain_diamonds := 0
	var shiny_diamonds := 0
	for i in 40:
		plain_diamonds += plain.column(i).count(Rules.Block.DIAMOND)
		shiny_diamonds += shiny.column(i).count(Rules.Block.DIAMOND)
	_check(shiny_diamonds > plain_diamonds, "the diamond bonus gives more diamonds")
	# 銅・硬いブロック・金は石の分から取り、乱数は増やさない（0043・0138・0140）: 足す前の引き方で、空き・ダイヤ・木の位置が同じになる。
	var before := RandomNumberGenerator.new()
	before.seed = 42
	var generated := ColumnGenerator.new(42)
	var kept := true
	for i in range(ColumnGenerator.OPEN_COLUMNS, 60):
		var d := i - ColumnGenerator.OPEN_COLUMNS
		var diamond_rate := minf(0.26, 0.015 + 0.0018 * d)
		var wood_rate := maxf(0.12, 0.72 - 0.012 * d)
		var cells := generated.column(i)
		for row in ColumnGenerator.ROWS:
			var expected := Rules.Block.STONE
			if before.randf() < ColumnGenerator.EMPTY_CHANCE:
				expected = Rules.Block.EMPTY
			else:
				var roll := before.randf()
				if roll < diamond_rate:
					expected = Rules.Block.DIAMOND
				elif roll < diamond_rate + wood_rate:
					expected = Rules.Block.WOOD
			kept = kept and (cells[row] == expected or expected == Rules.Block.STONE and cells[row] in [Rules.Block.COPPER, Rules.Block.HARD, Rules.Block.GOLD])
	_check(kept, "copper, hard blocks and gold only replace stone, so empty, diamond and wood cells stay where they were")
	_run_hard_columns()
	_run_gold_columns()

	var sizes: Array[int] = []
	var inside := true
	for lv in Cards.MAX_LEVEL + 1:
		var shape := Cards.range_shape({"range": lv})
		sizes.append(shape.size())
		var unique := {}
		for offset in shape:
			unique[offset] = true
			inside = inside and absi(offset.x) <= 2 and absi(offset.y) <= 2
		_check(unique.size() == shape.size(), "the range shape has no repeated cells at Lv%d" % lv)
	_check(sizes == [1, 3, 5, 9, 13, 21], "the range grows 1, 3, 5, 9, 13, 21")
	_check(Cards.range_shape({}) == [Vector2i.ZERO], "without cards only the center is dug")
	var vertical := Cards.range_shape({"range": 1})
	_check(vertical.has(Vector2i.UP) and vertical.has(Vector2i.ZERO) and vertical.has(Vector2i.DOWN), "range Lv1 is vertical")
	_check(inside, "the range stays inside 5x5")
	_check(Cards.ALL.size() == 35, "the 35 cards are all defined")
	var described := true
	for card in Cards.ALL:
		for lv in range(1, Cards.MAX_LEVEL + 1):
			described = described and Cards.describe(card.id, lv) != ""
	_check(described, "every card describes every level")
	# N の11枚は Lv1 で前の Lv2 の値、Lv5 で前の Lv6 の値。持っていなければ効かない（0119）。
	_check(is_equal_approx(Cards.dig_speed({"mspd": 1}), 1.4) and is_equal_approx(Cards.dig_speed({"mspd": 5}), 2.2) and Cards.dig_speed({}) == 1.0,
		"dig speed Lv1 is the old Lv2 and Lv5 the old Lv6")
	_check(is_equal_approx(Cards.dig_time_rate({"crush": 5}, Rules.Block.STONE), 0.28), "stone crusher Lv5 cuts 72%")
	_check(Cards.dig_time_rate({"crush": 5}, Rules.Block.COPPER) == 1.0, "stone crusher leaves copper alone")
	var crushers := {"crushw": Rules.Block.WOOD, "crush": Rules.Block.STONE, "crushc": Rules.Block.COPPER,
		"crushg": Rules.Block.GOLD, "crushd": Rules.Block.DIAMOND}
	var crushers_ok := true
	for id: String in crushers:
		# 金砕き（R）・ダイヤ砕き（SR）は前の式のまま。
		var rate := 0.76 if id in ["crushg", "crushd"] else 0.64
		crushers_ok = crushers_ok and is_equal_approx(Cards.dig_time_rate({id: 2}, crushers[id]), rate)
	_check(crushers_ok, "every material has its own crusher, and only the N ones got stronger")
	_check([Cards.find("crushw").rarity, Cards.find("crushc").rarity, Cards.find("crushg").rarity, Cards.find("crushd").rarity] == ["N", "N", "R", "SR"],
		"harder materials have rarer crushers")
	_check(Cards.find("range").rarity == "SR" and Cards.find("pierce").rarity == "R" and Cards.find("chain").rarity == "N",
		"range is SR, pierce is R and chain is N")
	_check(Gacha._cards_of("N").size() == 12 and Gacha._cards_of("R").size() == 8 and Gacha._cards_of("SR").size() == 9,
		"the rarity swap keeps 12 N, 8 R and 9 SR cards")
	_check(is_equal_approx(Cards.scroll_rate({"wind": 5}), 0.82), "tailwind Lv5 slows the scroll by 18%")
	_check(Cards.heat_bonus({"wood": 2, "stoneb": 3}, Rules.Block.WOOD) == 3.0, "wood eye adds to wood")
	_check(Cards.heat_bonus({"wood": 2, "stoneb": 3}, Rules.Block.STONE) == 4.0, "stone eye adds to stone")
	_check(Cards.heat_bonus({"wood": 2, "stoneb": 3}, Rules.Block.DIAMOND) == 0.0, "diamonds get no eye bonus")
	_check(is_equal_approx(Cards.ash_multiplier({"ash": 1, "ashr": 1}), 1.45), "both ash cards add up, and only the N one got stronger")
	_check(Cards.abilities({}).is_empty(), "no cards, no abilities")
	var held := Cards.abilities({"bless": 2, "mspd": 1, "drill": 1})
	_check(held.map(func(ability: Dictionary) -> String: return ability.id) == ["drill", "bless", "mspd"]
		and held[1].level == 2 and held[1].effect == "ブロックを壊した時、温度が3倍上がる",
		"abilities go from SSR down, with their level and effect")
	_check(Cards.sanitize({"mspd": 2.0, "range": 9, "move": 0, "wood": "x", "zzz": 3, "time": -1}) == {"mspd": 2, "range": 5},
		"loading keeps known cards and clamps levels to 1-5")
	_check(Cards.sanitize(null) == {}, "an old save has no cards")
	# 不死鳥は Lv の代わりに残りの回数を「×N」で出す（0120）。
	_check(Cards.level_text("phoenix", 3) == "×3" and Cards.level_text("mspd", 3) == "Lv3"
		and Cards.art_level_text("phoenix", 5) == "×5" and Cards.art_level_text("mspd", 5) == "MAX" and Cards.art_level_text("mspd", 2) == "Lv.2",
		"the phoenix shows its count as xN where other cards show a level")
	var phoenix_lines := Cards.book_lines(Cards.find("phoenix"), 2)
	_check(phoenix_lines[0] == "不死鳥　SSR　×2" and phoenix_lines[2].begins_with("▶×2") and phoenix_lines[5].begins_with("　×5"),
		"the book lists the phoenix by count")

	var pierced := Cards.range_shape({"pierce": 1})
	_check(pierced.size() == 3 and pierced.has(Vector2i(2, 0)), "piercing adds cells to the right")
	_check(Cards.range_shape({"range": 1, "pierce": 1}).size() == 5, "piercing adds two cells to vertical range")
	_check(Cards.range_shape({"range": 2, "pierce": 1}).size() == 6, "piercing does not repeat range cells")
	for lv in range(1, Cards.MAX_LEVEL + 1):
		_check(Cards.drill_shape({"drill": lv}) == [Vector2i.ZERO], "drill Lv%d alone digs one cell" % lv)
		_check(Cards.drill_shape({"drill": lv, "pierce": 1}) == [Vector2i.ZERO], "piercing does not widen the drill")
		_check(Cards.drill_shape({"drill": 1, "range": lv}) == Cards.range_shape({"range": lv}), "drill follows range Lv%d" % lv)
		_check(not Cards.describe("drill", lv).contains("範囲"), "drill Lv%d omits the area" % lv)
	var golden := ColumnGenerator.new(42, 0.0, 1.0)
	var gold_only := true
	var converted := 0
	for i in 40:
		var cells := golden.column(i)
		gold_only = gold_only and not cells.has(Rules.Block.WOOD)
		if i <= ColumnGenerator.OPEN_COLUMNS + 20:
			converted += cells.count(Rules.Block.GOLD)
	_check(converted > 0, "golden wood produces gold before natural gold starts")
	_check(gold_only, "golden wood turns every wood into gold at 100%")
	var ore := ColumnGenerator.new(42)
	var early_copper := 0
	var late_copper := 0
	for i in 200:
		var count := ore.column(i).count(Rules.Block.COPPER)
		if i < 40:
			early_copper += count
		elif i >= 160:
			late_copper += count
	_check(late_copper > early_copper, "copper grows deeper in")
	_check(Cards.heat_bonus({"copperb": 3}, Rules.Block.COPPER) == 4.0, "copper eye adds to copper")
	_check(Cards.find("goldb") in Gacha._cards_of("R"), "gold eye is in the R pool")
	_check(Rules.heat[Rules.Block.GOLD] + Cards.heat_bonus({"goldb": 1}, Rules.Block.GOLD) == 10.0, "gold eye Lv1 gives 10 heat")
	_check(Rules.heat[Rules.Block.GOLD] + Cards.heat_bonus({"goldb": 5}, Rules.Block.GOLD) == 14.0, "gold eye Lv5 gives 14 heat")
	for material in [Rules.Block.WOOD, Rules.Block.STONE, Rules.Block.COPPER]:
		_check(Cards.heat_bonus({"goldb": 5}, material) == 0.0, "gold eye does not heat wood, stone or copper")
	for lv in range(1, Cards.MAX_LEVEL + 1):
		_check(is_equal_approx(Cards.streak_cap({"streak": lv}), float(lv)), "streak caps at +100% per level")
		_check(Cards.describe("streak", lv) == "掘り続けるほど採掘速度UP（20秒で最大+%d%%）" % (100 * lv), "streak shows its cap")
	_check(Cards.describe("goldb", 1) == "金の温度 10℃", "gold eye shows total heat")
	_check(is_equal_approx(Cards.combo_rate({"combo": 5}, 2), 1.5) and Cards.combo_rate({"combo": 5}, 100) == 3.0, "combo heat stops at x3")
	_check(Cards.freeze_interval({}) == 0.0 and Cards.freeze_interval({"freeze": 5}) == 6.0, "freeze comes every 11 - level seconds")

	var bless := Cards.find("bless")
	_check(Cards.book_lines(bless, 0) == PackedStringArray(["R　？？？　未発見"]), "a card you have not found stays hidden")
	var shown := Cards.book_lines(bless, 2)
	_check(shown.size() == 1 + Cards.MAX_LEVEL and shown[2].contains("温度が3倍") and shown[3].ends_with("？？？"),
		"the book shows effects up to your level and hides the rest")

	_check(Gacha.cost(1) == 5 and Gacha.cost(10) == 50, "a pull costs 5 ash")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var owned := {"mspd": 2}
	var pulled := Gacha.pull(owned, 1000, rng)
	var draws: Array[Dictionary] = pulled.draws
	_check(owned == {"mspd": 2}, "pulling does not change the cards it was given")
	_check(draws.size() == 1000, "1000 pulls give 1000 cards")
	var rarities_match := true
	var guaranteed := true
	for block in 100:
		var rare := false
		for i in range(block * 10, block * 10 + 10):
			rare = rare or draws[i].rarity != "N"
			rarities_match = rarities_match and Cards.find(draws[i].id).rarity == draws[i].rarity
		guaranteed = guaranteed and rare
	_check(rarities_match, "each card comes from its own rarity")
	_check(guaranteed, "every 10 pulls hold an R or better")
	var capped := true
	for id in pulled.cards:
		capped = capped and pulled.cards[id] >= 1 and pulled.cards[id] <= Cards.MAX_LEVEL
	_check(capped, "levels stay between 1 and the cap")
	var full := {}
	for card in Cards.ALL:
		full[card.id] = Cards.MAX_LEVEL
	_check(Gacha.pull(full, 10, rng).cards == full, "cards at the cap stay at the cap")
	# ラン中の PRAY は1回ずつ引くので、引いた枚数と R 以上が出たかを渡して保証を続ける（#149）。
	var singles: Array[Dictionary] = []
	var pulls := 0
	var got_rare := false
	for i in 1000:
		var single := Gacha.pull({}, 1, rng, pulls, got_rare)
		pulls += 1
		got_rare = single.got_rare
		singles.append(single.draws[0])
	var single_guaranteed := true
	for block in 100:
		single_guaranteed = single_guaranteed and range(block * 10, block * 10 + 10).any(func(i: int) -> bool: return singles[i].rarity != "N")
	_check(single_guaranteed, "single pulls in a run still hold an R or better every 10")
	# デッキで上限のカードは抜く。保証で R が全部抜けていたら SR に上げる（#151）。
	var all_r: Array[String] = []
	for card in Gacha._cards_of("R"):
		all_r.append(card.id)
	var skipped := Gacha.pull({}, 1000, rng, 0, false, all_r)
	var no_r := true
	var lifted := true
	for i in 1000:
		no_r = no_r and skipped.draws[i].rarity != "R"
		if i % 10 == 9:
			lifted = lifted and range(i - 9, i + 1).any(func(j: int) -> bool: return skipped.draws[j].rarity != "N")
	_check(no_r, "excluded cards never come up")
	_check(lifted, "with every R excluded the guarantee lifts N to SR or better")
	var all_rare: Array[String] = all_r.duplicate()
	for rarity in ["SR", "SSR"]:
		for card in Gacha._cards_of(rarity):
			all_rare.append(card.id)
	_check(Gacha._lowest_rare(all_rare) == "N" and Gacha._lowest_rare(all_r) == "SR", "with no rare card left the guarantee keeps N")

	var plus_rng := RandomNumberGenerator.new()
	plus_rng.seed = 123
	var plus := Gacha.pull({}, 6000, plus_rng, 0, false, [], "SR")
	var ssr_count := 0
	var sr_count := 0
	for draw in plus.draws:
		ssr_count += int(draw.rarity == "SSR")
		sr_count += int(draw.rarity == "SR")
	_check(sr_count + ssr_count == 6000 and abs(ssr_count - 1000) < 120, "PRAY+ draws only SR and SSR at 10:2")
	var excluded_plus: Array[String] = []
	for excluded_rarity in ["SR", "SSR"]:
		var excluded_ids: Array[String] = []
		for card in Gacha._cards_of(excluded_rarity):
			excluded_ids.append(card.id)
		excluded_plus.append_array(excluded_ids)
		var remaining := Gacha.pull({}, 100, plus_rng, 0, false, excluded_ids, "SR")
		var expected := "SR" if excluded_rarity == "SSR" else "SSR"
		_check(remaining.draws.all(func(d: Dictionary) -> bool: return d.rarity == expected), "PRAY+ skips capped " + excluded_rarity)
	_check(not Gacha.can_pull(excluded_plus, "SR") and Gacha.can_pull(excluded_plus, "N"), "only regular pulls remain")
	var mixed := Gacha.pull({}, 1, plus_rng, 8, false, [], "SR")
	_check(mixed.got_rare and not Gacha.pull({}, 1, plus_rng, 9, mixed.got_rare).got_rare, "PRAY+ counts toward the same ten pulls")
	_check(Gacha.pull({}, 1, plus_rng, 19, false).draws[0].rarity != "N", "the next ten still guarantee R or better")

	# デッキの枠（#152）: 5 から始め、フェーズ 11・21… に入るたびに1つ増え、10 で止まる。
	_check(Rules.deck_slots_at(1, 5) == 5 and Rules.deck_slots_at(10, 5) == 5 and Rules.deck_slots_at(11, 5) == 6 and Rules.deck_slots_at(21, 5) == 7,
		"a slot is added on entering phase 11, 21 and so on")
	_check(Rules.deck_slots_at(51, 5) == 10 and Rules.deck_slots_at(200, 5) == 10, "slots stop at the cap")

	# フェーズクリアでもらうランの灰（#149）: max(1, round((2 + 残り秒×0.5 + フェーズ×0.5) × 倍率))。
	_check(Rules.clear_ash(10.0, 1) == 8 and Rules.clear_ash(0.0, 3) == 4, "clearing gives 2 + half the seconds left + half the phase")
	_check(Rules.clear_ash(10.0, 1, 1.35) == 10, "ash cards raise the clear ash before rounding")
	Rules.clear_ash_base = 0.0
	Rules.clear_ash_per_phase = 0.0
	_check(Rules.clear_ash(0.0, 1) == 1, "a clear always gives at least 1 ash")
	Rules.clear_ash_base = 2.0
	Rules.clear_ash_per_phase = 0.5

	# 火の大きさ（0087）: フェーズの始めはロウソク、目標で焚き火、勢いで山火事へ。上限 1。
	_check(is_equal_approx(Campfire.size_for(0.0, 1.0), 0.1), "a new phase starts as a candle")
	_check(is_equal_approx(Campfire.size_for(1.0, 1.0), 0.45), "reaching the target makes a campfire")
	_check(is_equal_approx(Campfire.size_for(0.0, 2.0), 0.1 + 0.15), "turning gold adds half of the pace part")
	_check(is_equal_approx(Campfire.size_for(1.0, 3.0), 0.75) and is_equal_approx(Campfire.size_for(1.0, 9.0), 0.75),
		"a blazing pace at the target starts to smoke and stops there")
	_check(is_equal_approx(Campfire.size_for(-1.0, 0.0), 0.1), "an empty, slow fire never goes below the candle")
	# 土台の絵は 1点 = 4px なので、描く範囲のちょうど4倍の大きさ。
	_check(Vector2(Campfire.BASE_TEXTURE.get_size()) == Campfire.BASE_RECT.size * 4.0, "the campfire base art is 4px per dot of its drawn size")
	_check(Campfire.BASE_RECT.end.y == 12.0 and Campfire.BASE_RECT.get_center().y == 4.0, "the campfire base sits 8px lower so its middle is the flame's bottom")
	# マスの格子（0070）は、盤面が小数の位置にいても画面の画素の上に描く。
	for x in [-37.4, -37.5, -37.6, 0.0, -1000.25]:
		var snapped: float = x + Board.pixel_snap(x)
		_check(snapped == roundf(snapped) and absf(Board.pixel_snap(x)) <= 0.5, "the grid snaps to a whole pixel at %s" % x)
	_run_cracks()
	_run_leaderboard()

	if _failures == 0:
		print("test_rules: OK")
	quit(1 if _failures > 0 else 0)


## ヒビは素材の絵のドットの上に描き、掘る進みで4段階に伸びる（0090）。
func _run_cracks() -> void:
	_check(Board.crack_stage(0.0) == 0, "an untouched block has no crack")
	_check(Board.crack_stage(0.01) == 1, "the first bit of digging shows the first crack")
	_check(Board.crack_stage(0.5) == 2 and Board.crack_stage(0.51) == 3, "the stage steps up every quarter")
	_check(Board.crack_stage(1.0) == 4 and Board.crack_stage(1.5) == 4, "a finished dig stops at the last stage")
	_check(Board.CRACK_GRID * 8 == int(Board.TEXTURE_REGIONS[Rules.Block.WOOD].size.x), "cracks use the same 16 dots as the block art")
	var shapes := {}
	for variant in Board.CRACK_VARIANTS:
		_check(Board.crack_dots(variant, 0).is_empty(), "variant %d draws nothing before digging" % variant)
		var before: Array[Vector2i] = []
		var grows := true
		for stage in range(1, Board.CRACK_STAGES + 1):
			var dots := Board.crack_dots(variant, stage)
			grows = grows and dots.size() > before.size() and before.all(func(dot: Vector2i) -> bool: return dots.has(dot))
			before = dots
		_check(grows, "variant %d keeps every crack and adds more at each stage" % variant)
		var inside := before.all(func(dot: Vector2i) -> bool: return dot.x >= 0 and dot.y >= 0 and dot.x < Board.CRACK_GRID and dot.y < Board.CRACK_GRID)
		_check(inside, "variant %d stays inside the block" % variant)
		var square := before.any(func(dot: Vector2i) -> bool:
			return before.has(dot + Vector2i(1, 0)) and before.has(dot + Vector2i(0, 1)) and before.has(dot + Vector2i(1, 1)))
		_check(not square, "variant %d has no 2x2 hole" % variant)
		before.sort()
		shapes[before] = true
	_check(shapes.size() == Board.CRACK_VARIANTS, "every variant has its own shape")
	for block: Rules.Block in Board.TEXTURES:
		var image := Board.TEXTURES[block].get_image().get_region(Rect2i(Board.TEXTURE_REGIONS[block]))
		image.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
		var average := image.get_pixel(0, 0)
		var crack := Board.crack_color(block)
		_check(crack.v < average.v * 0.6 and crack.s >= average.s - 0.01,
			"%s cracks are a darker, at least as vivid shade of the block" % Rules.Block.keys()[block])
	_check(Board.crack_color(Rules.Block.STONE).s < 0.1, "grey stone cracks stay grey")
	_check(Board.crack_variant(Vector2i(12, 3)) == Board.crack_variant(Vector2i(12, 3)), "a block keeps its crack shape")
	var used := {}
	for x in 20:
		used[Board.crack_variant(Vector2i(x, 0))] = true
	_check(used.size() > 1, "neighbouring blocks crack differently")


func _run_gold_columns() -> void:
	_check(Rules.gold_rate(20) == 0.0 and is_equal_approx(Rules.gold_rate(21), 0.001)
		and is_equal_approx(Rules.gold_rate(100), 0.08) and is_equal_approx(Rules.gold_rate(1000), 0.08),
		"natural gold starts at d = 21 and stops at 8% from d = 100")
	var generated := ColumnGenerator.new(42)
	var before := ColumnGenerator.new(42)
	before._gold_rate_step = 0.0
	var shallow := 0
	var deep := 0
	var total := 0
	var kept := true
	for i in 1300:
		var d := i - ColumnGenerator.OPEN_COLUMNS
		var cells := generated.column(i)
		var original := before.column(i)
		if d <= 20:
			shallow += cells.count(Rules.Block.GOLD)
		elif d >= 100:
			deep += cells.count(Rules.Block.GOLD)
			total += cells.size()
		for row in ColumnGenerator.ROWS:
			if cells[row] != original[row]:
				kept = kept and original[row] == Rules.Block.STONE and cells[row] == Rules.Block.GOLD
	# 率が低いうちは1つの seed では気づけないので、浅い所はたくさんの seed で見る。
	for seed_value in 400:
		var many := ColumnGenerator.new(seed_value)
		for i in ColumnGenerator.OPEN_COLUMNS + 21:
			shallow += many.column(i).count(Rules.Block.GOLD)
	_check(shallow == 0, "no natural gold through d = 20")
	var share := float(deep) / total
	_check(share >= 0.06 and share <= 0.10, "gold without golden wood among all deep cells (%.3f)" % share)
	_check(kept, "natural gold only replaces stone and preserves hard block positions")


## 硬いブロック（0138）: d が 40 までは出ず、d = 240 で 10% になって止まる。1列 2 個までで、3 個目からは石になる。
func _run_hard_columns() -> void:
	_check(Rules.hard_rate(0) == 0.0 and Rules.hard_rate(40) == 0.0 and is_equal_approx(Rules.hard_rate(140), 0.05)
		and is_equal_approx(Rules.hard_rate(240), 0.1) and is_equal_approx(Rules.hard_rate(1000), 0.1),
		"hard blocks start past d = 40 and stop at 10% from d = 240")
	var rolls := RandomNumberGenerator.new()
	rolls.seed = 42
	var generated := ColumnGenerator.new(42)
	var shallow := 0
	var deep := 0
	var most := 0
	var overflow := 0
	var overflow_is_stone := true
	for i in range(ColumnGenerator.OPEN_COLUMNS, 1300):
		var d := i - ColumnGenerator.OPEN_COLUMNS
		var cells := generated.column(i)
		var count := cells.count(Rules.Block.HARD)
		most = maxi(most, count)
		if d <= 40:
			shallow += count
		elif d >= 240:
			deep += count
		var from := minf(0.26, 0.015 + 0.0018 * d) + maxf(0.12, 0.72 - 0.012 * d) + minf(0.18, 0.02 + 0.002 * d)
		var rolled := 0
		for row in ColumnGenerator.ROWS:
			if rolls.randf() < ColumnGenerator.EMPTY_CHANCE:
				continue
			var roll := rolls.randf()
			if roll >= from and roll < from + Rules.hard_rate(d):
				rolled += 1
				if rolled > 2:
					overflow += 1
					overflow_is_stone = overflow_is_stone and cells[row] == Rules.Block.STONE
	_check(shallow == 0, "no hard blocks up to d = 40")
	var share := float(deep) / ((1300 - ColumnGenerator.OPEN_COLUMNS - 240) * ColumnGenerator.ROWS)
	_check(share > 0.07 and share < 0.11, "about a tenth of the deep cells are hard (%.3f)" % share)
	_check(most == 2, "a column holds at most two hard blocks")
	_check(overflow > 0 and overflow_is_stone, "a third hard block in a column becomes stone")
	_run_hard_walls()


## 硬いブロックだけで上の端から下の端まで（斜めも）ふさぐ壁はできない（0138）。列ごとに置こうとする行を渡し、最後の1個だけが断られる。
func _run_hard_walls() -> void:
	var shapes: Dictionary[String, Array] = {
		"a staircase": [[0, 1], [2, 3], [4, 5]],
		"one per column": [[0], [1], [2], [3], [4], [5]],
		"two arms joined by an earlier column": [[2, 3], [1, 4], [0, 5]],
	}
	for shape in shapes:
		var generator := ColumnGenerator.new(1)
		var placed: Array[bool] = []
		for column: Array in shapes[shape]:
			var walls: Array[int] = []
			walls.resize(ColumnGenerator.ROWS)
			for row: int in column:
				placed.append(generator._join_wall(walls, row))
			generator._walls = walls
		_check(placed.count(false) == 1 and not placed[-1], "%s of hard blocks cannot close the board" % shape)
	# 盤面を作るときにも効くこと。どちらも、断らなければ本当の率で壁ができる seed と列・行。
	for found: Array in [[150, 252, 5], [81, 360, 1]]:
		var generator := ColumnGenerator.new(found[0])
		var cells: Array[Rules.Block] = []
		for i: int in found[1] + 1:
			cells = generator.column(i)
		_check(cells[found[2]] == Rules.Block.STONE, "seed %d leaves a way through the hard blocks" % found[0])


## ラン画面の景色（#128、#264）。近い層ほど速く流れ、scroll_x が止まれば止まり、絵の幅で切れ目なく巻き戻る。
func _run_backdrop() -> void:
	var backdrop := Backdrop.new()
	backdrop.scroll_to(0.0, 640.0)
	var start: Array[float] = []
	for sprite in backdrop._sprites:
		start.append(sprite.region_rect.position.x)
	backdrop.scroll_to(100.0, 640.0)
	var moved: Array[float] = []
	for i in backdrop._sprites.size():
		moved.append(backdrop._sprites[i].region_rect.position.x - start[i])
	_check(moved[0] > 0.0 and moved[0] < moved[1] and moved[1] < moved[2] and moved[2] < 100.0, "nearer backdrop layers scroll faster, all slower than the board")
	backdrop.scroll_to(100.0, 640.0)
	var wall := backdrop._sprites[3]
	_check(moved[3] == 100.0 and wall.position.y == 168.0 and wall.region_rect.size == Vector2(640, 192), "the wall covers the board and moves with it")
	_check(backdrop._glow.get_index() < wall.get_index(), "the board wall covers the campfire glow")
	_check(is_equal_approx(Board.EMPTY_COLOR.a, 0.4), "empty cells let the wall show through")
	var still := true
	for i in backdrop._sprites.size():
		still = still and backdrop._sprites[i].region_rect.position.x - start[i] == moved[i]
	_check(still, "the backdrop stays put while scroll_x does not change")
	var wraps := true
	for i in backdrop._sprites.size():
		var sprite: Sprite2D = backdrop._sprites[i]
		var rate: float = Backdrop.LAYERS[i].rate
		backdrop.scroll_to(sprite.texture.get_width() / rate, 640.0)
		wraps = wraps and sprite.region_rect.position.x == 0.0 and sprite.region_rect.size == Vector2(640, sprite.texture.get_height())
	_check(wraps, "each backdrop layer loops back after one picture width")
	backdrop.free()


## 全カードの一覧の画像（0148）。カードを足したり、名前・レア度・絵を変えたりしたら、作り直すまで落ちる。
func _run_card_sheet() -> void:
	var manifest: GDScript = load("res://tools/card_sheet_manifest.gd")
	_check(manifest.is_current(), "docs/cards.png shows the cards and art as they are now (if not, run: godot --path . res://tools/make_card_sheet.tscn)")


## docs/cards.md が正（0074）。全カードの名前・レア度・アイコン・Lv1 の説明が、ゲームの定義と同じ。
func _run_card_table() -> void:
	var rows := {}
	for line in FileAccess.get_file_as_string("res://docs/cards.md").split("\n"):
		var cells := Array(line.split("|")).map(func(cell: String) -> String: return cell.strip_edges())
		# 区切りの | の外側は空。番号の列が数の行だけが表の中身。
		if cells.size() == 8 and cells[1].is_valid_int():
			rows[cells[2]] = {"rarity": cells[3], "name": cells[4], "icon": cells[5], "text": cells[6]}
	_check(rows.size() == Cards.ALL.size(), "the card table lists every card once")
	for card in Cards.ALL:
		var row: Dictionary = rows.get(card.id, {})
		_check(row.get("name") == card.name and row.get("rarity") == card.rarity, "%s has the table's name and rarity" % card.id)
		_check(row.get("text") == Cards.describe(card.id, 1), "%s says what the table says: %s" % [card.id, Cards.describe(card.id, 1)])
		var icon: String = row.get("icon", "")
		if icon.ends_with(".png"):
			var parts := icon.get_basename().split("_")
			_check(FileAccess.file_exists("res://art_src/cards/icons/" + icon) and parts[1] == card.rarity and parts[2] == card.id,
				"%s's icon file matches its rarity and id" % card.id)
		elif icon.ends_with(".gd"):
			_check(icon == "make_icon_%s.gd" % card.id and FileAccess.file_exists("res://tools/icons/" + icon),
				"%s has its own icon drawing script" % card.id)
		else:
			var drawn := Array(DirAccess.get_files_at("res://art_src/cards/icons")).any(func(file: String) -> bool: return file.ends_with("_%s.png" % card.id))
			_check(icon.begins_with("未着") and not drawn, "%s borrows an icon only while its art has not come" % card.id)
	# 説明文の {id} はそのカードのアイコンにし、[ は文字のまま出す（0152）。
	_check(Cards.rich_text("a{range}[b]", 14) == "a[img=14x14]res://images/cards/icon_range.png[/img][lb]b]", "{id} in a description becomes that card's icon")
	for card in Cards.ALL:
		for token in Cards.describe(card.id, 1).split("{").slice(1):
			var id := token.get_slice("}", 0)
			_check(not Cards.find(id).is_empty() and FileAccess.file_exists("res://images/cards/icon_%s.png" % id), "%s names a card icon: %s" % [card.id, id])


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error("FAIL: " + message)


func _run_ui_skin() -> void:
	var theme: Theme = load("res://assets/theme.tres")
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := theme.get_stylebox(state, "Button") as StyleBoxTexture
		_check(box != null and box.expand_margin_bottom == 3, state + " uses a textured button")
		if state in ["pressed", "hover_pressed"]:
			var image := box.texture.get_image()
			_check(image.get_pixel(6, 1).a == 0 and image.get_pixel(6, 2).a == 1
				and box.content_margin_top == 6 and box.content_margin_bottom == 2, "pressed face and text sink two pixels")
	var dialog := theme.get_stylebox("panel", "Dialog") as StyleBoxTexture
	_check(dialog.expand_margin_bottom == 4 and absf(dialog.texture.get_image().get_pixel(8, 19).a - 0.6) < 0.01,
		"dialog casts a four-pixel shadow")


## リーダーボードのサーバーの決まり（#154）。
func _run_leaderboard() -> void:
	var pages := Leaderboard.target("useai-seaurchinplease.github.io", "/FireStartBeta/")
	_check(pages == {"api": Leaderboard.PROD_API, "env": "main"}, "the Pages build reads the main board from the server")
	_check(Leaderboard.target("useai-seaurchinplease.github.io", "/FireStartBeta/dev/").env == "dev", "the dev build reads the dev board")
	_check(Leaderboard.target("desktop-x.tail.ts.net", "/").api == "https://desktop-x.tail.ts.net:18787"
		and Leaderboard.target("desktop-x.tail.ts.net", "/").env == "local", "a tailnet play build reads the local server on the same machine")
	_check(Leaderboard.target("", "") == {"api": "http://localhost:8787", "env": "local"}, "the editor reads the local server")
	_check(Leaderboard.target("evil.example", "/") .env == "local", "other places never read the real board")
	_check(Leaderboard.board_url(pages) == Leaderboard.PROD_API + "/runs?season=1&env=main&limit=10", "the board asks for the top ten")
	_check(Leaderboard.board_url(pages, "time_attack") == Leaderboard.PROD_API + "/runs?season=1&env=main&mode=time_attack&limit=10", "タイムアタックの一覧はモードを指定する")
	var rows: Variant = Leaderboard.parse_runs('{"season":1,"env":"main","runs":[{"rank":1,"id":5,"name":"たろう","phase":3,"temperature":120,"time_ms":75400,"cause":"cold","version":"abc","created_at":1}]}')
	_check(rows is Array and rows.size() == 1 and rows[0] == {"id": 5, "rank": 1, "name": "たろう", "phase": 3, "temperature": 120, "seconds": 75, "time_ms": 75400},
		"a reply becomes rows of rank, name, phase, heat and whole seconds")
	_check(Leaderboard.parse_runs("not json") == null and Leaderboard.parse_runs('{"error":"x"}') == null
		and Leaderboard.parse_runs('{"runs":[{"rank":"1"}]}') == null, "a broken reply is the same as a failed load")
	var many := []
	for i in 12:
		many.append({"rank": i + 1, "name": "x".repeat(40), "phase": 1, "temperature": 1, "time_ms": 0})
	var cut: Variant = Leaderboard.parse_runs(JSON.stringify({"runs": many}))
	_check(cut.size() == 10 and (cut[0].name as String).length() == 16, "at most ten rows and sixteen letters of a name")
	_check(Leaderboard.format_time(75) == "1:15" and Leaderboard.format_time(5) == "0:05", "time is minutes and seconds")
	# 10 位以内に入るか。同点は先に登録した方が上なので、同点の行の下になる。
	var board: Array[Dictionary] = []
	for i in 10:
		board.append({"phase": 10 - i, "temperature": 100})
	_check(Leaderboard.rank_of(board, 11, 0) == 1 and Leaderboard.rank_of(board, 5, 101) == 6, "a run ranks below the better ones")
	_check(Leaderboard.rank_of(board, 1, 100) == 0 and Leaderboard.rank_of(board, 1, 99) == 0, "a tie with the tenth or worse is out")
	_check(Leaderboard.rank_of(board.slice(0, 9), 0, 0) == 10 and Leaderboard.rank_of([] as Array[Dictionary], 0, 0) == 1, "a short board has room")
	var times: Array[Dictionary] = []
	for i in 10:
		times.append({"time_ms": 1000 + i * 100})
	_check(Leaderboard.time_attack_rank_of(times, 1899) == 10 and Leaderboard.time_attack_rank_of(times, 1900) == 0
		and Leaderboard.time_attack_rank_of(times, 1901) == 0, "10位より速ければ入る。同タイムと遅いタイムは入らない")
	_check(Leaderboard.time_attack_rank_of(times.slice(0, 9), 2000) == 10
		and Leaderboard.time_attack_rank_of([], 2000) == 1, "空きがあれば入る")
	var payload := Leaderboard.run_payload("main", "  たろう ", 3, 1234, 75.4567, "gave_up", "endless", 123)
	_check(payload.name == "たろう" and payload.time_ms == 75456 and payload.season == 1 and payload.env == "main"
		and payload.cause == "gave_up" and payload.temperature == 1234, "the payload has the trimmed name and whole milliseconds")
	_check(payload.seed == 123 and not payload.has("mode"), "エンドレスにも盤面の seed を送る")
	var attack := Leaderboard.run_payload("dev", "はな", Rules.TIME_ATTACK_GOAL, 1234, 12.345, "goal", "time_attack", 4294967295)
	_check(attack.mode == "time_attack" and attack.seed == 4294967295 and attack.phase == Rules.TIME_ATTACK_GOAL
		and attack.time_ms == 12345 and attack.cause == "goal", "タイムアタックの登録本文はゴールと正確なミリ秒、seed を送る")
	_check(Leaderboard.name_problem("  ") != "" and Leaderboard.name_problem("あ".repeat(17)) != ""
		and Leaderboard.name_problem(" " + "あ".repeat(16) + " ") == "", "a name is one to sixteen letters after trimming")
	_check(Leaderboard.register_error_text(HTTPRequest.RESULT_SUCCESS, 409, '{"error":"not_personal_best"}').contains("同じ名前")
		and Leaderboard.register_error_text(HTTPRequest.RESULT_SUCCESS, 409, '{"error":"not_top10"}').contains("先を越され")
		and Leaderboard.register_error_text(HTTPRequest.RESULT_CANT_CONNECT, 0, "").contains("送れません")
		and Leaderboard.register_error_text(HTTPRequest.RESULT_SUCCESS, 429, "").contains("1 分"), "each failure says why")
