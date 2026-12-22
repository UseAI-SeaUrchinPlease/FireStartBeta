class_name Cards
extends RefCounted
## カードの定義（試作の CARDS）と、持っているカードのレベルから効果の値を出す式。
## レベルの辞書は {id: レベル}。数値は試作の値の仮決め（docs/todo.md）。

const MAX_LEVEL := 5
const SPARK_HEAT := 3.0
const SPARK_COLOR := Color("ff8a3d")
## 図鑑で伏せる名前と効果。
const HIDDEN := "？？？"
## 素材ごとの砕きのカード（0026、0045）。
const CRUSH_IDS: Dictionary[Rules.Block, String] = {
	Rules.Block.WOOD: "crushw",
	Rules.Block.STONE: "crush",
	Rules.Block.COPPER: "crushc",
	Rules.Block.GOLD: "crushg",
	Rules.Block.DIAMOND: "crushd",
}
const BLOCK_NAMES: Dictionary[Rules.Block, String] = {
	Rules.Block.WOOD: "木",
	Rules.Block.STONE: "石",
	Rules.Block.COPPER: "銅",
	Rules.Block.GOLD: "金",
	Rules.Block.DIAMOND: "ダイヤ",
}
## 試作の定義順。あとから足したカードは、近いカードの次か各レア度の最後に置く。id はセーブに書くので変えない。
const ALL: Array[Dictionary] = [
	{"id": "mspd", "name": "採掘速度", "rarity": "N"},
	{"id": "chain", "name": "連鎖", "rarity": "N"},
	{"id": "move", "name": "軽い足取り", "rarity": "N"},
	{"id": "wood", "name": "木の目利き", "rarity": "N"},
	{"id": "stoneb", "name": "石の目利き", "rarity": "N"},
	{"id": "copperb", "name": "銅の目利き", "rarity": "N"},
	{"id": "time", "name": "延長", "rarity": "N"},
	{"id": "wind", "name": "追い風", "rarity": "N"},
	{"id": "ash", "name": "灰拾い", "rarity": "N"},
	{"id": "crush", "name": "石砕き", "rarity": "N"},
	{"id": "crushw", "name": "木砕き", "rarity": "N"},
	{"id": "crushc", "name": "銅砕き", "rarity": "N"},
	{"id": "bless", "name": "祝福", "rarity": "R"},
	{"id": "spark", "name": "火の粉", "rarity": "R"},
	{"id": "streak", "name": "連続採掘", "rarity": "R"},
	{"id": "dia", "name": "ダイヤの輝き", "rarity": "R"},
	{"id": "range", "name": "採掘範囲", "rarity": "R"},
	{"id": "ashr", "name": "灰の恵み", "rarity": "R"},
	{"id": "crushg", "name": "金砕き", "rarity": "R"},
	{"id": "goldb", "name": "金の目利き", "rarity": "R"},
	{"id": "blast", "name": "爆裂採掘", "rarity": "SR"},
	{"id": "pierce", "name": "貫通掘り", "rarity": "SR"},
	{"id": "goldw", "name": "黄金の木", "rarity": "SR"},
	{"id": "alch", "name": "錬金術", "rarity": "SR"},
	{"id": "combo", "name": "コンボ炎", "rarity": "SR"},
	{"id": "sand", "name": "時の砂", "rarity": "SR"},
	{"id": "rain", "name": "ダイヤの雨", "rarity": "SR"},
	{"id": "freeze", "name": "氷結", "rarity": "SR"},
	{"id": "crushd", "name": "ダイヤ砕き", "rarity": "SR"},
	{"id": "meteor", "name": "流星群", "rarity": "SSR"},
	{"id": "drill", "name": "ドリルラッシュ", "rarity": "SSR"},
	{"id": "erupt", "name": "大噴火", "rarity": "SSR"},
	{"id": "golden", "name": "黄金時代", "rarity": "SSR"},
	{"id": "magnet", "name": "磁石", "rarity": "SSR"},
	{"id": "phoenix", "name": "不死鳥", "rarity": "SSR"},
]
## 採掘範囲のレベルごとに足すマス（カーソルのマスからのずれ）。Lv0 1・Lv1 5・Lv2 9・Lv3 13・Lv4 21・Lv5 25マス。
const RANGE_STEPS := [
	[Vector2i(0, 0)],
	[Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)],
	[Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)],
	[Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)],
	[Vector2i(2, 1), Vector2i(2, -1), Vector2i(-2, 1), Vector2i(-2, -1),
		Vector2i(1, 2), Vector2i(-1, 2), Vector2i(1, -2), Vector2i(-1, -2)],
	[Vector2i(2, 2), Vector2i(-2, 2), Vector2i(2, -2), Vector2i(-2, -2)],
]


static func find(id: String) -> Dictionary:
	for card in ALL:
		if card.id == id:
			return card
	return {}


static func level(cards: Dictionary, id: String) -> int:
	return cards.get(id, 0)


## 不死鳥は Lv の代わりに残りの回数を持つ（0120）。数は {id: レベル} の辞書にそのまま入れ、出すときだけ「×N」にする。
## デッキの枠・一時停止・吹き出し・図鑑の小窓の「LvN」。
static func level_text(id: String, lv: int) -> String:
	return "×%d" % lv if id == "phoenix" else "Lv%d" % lv


## カードの絵と PRAY の「Lv.n」。上限は「MAX」。不死鳥は ×5 も「×5」のまま。
static func art_level_text(id: String, lv: int) -> String:
	if id == "phoenix":
		return level_text(id, lv)
	return "MAX" if lv >= MAX_LEVEL else "Lv.%d" % lv


## N の11枚（連鎖のほかの N）の式に入れる Lv（0119）。持っていれば Lv+1（Lv1 で前の Lv2 の値）、なければ 0。
## R の金の目利きも同じ式を使う（0146）。
static func n_level(cards: Dictionary, id: String) -> int:
	var lv := level(cards, id)
	return lv + 1 if lv > 0 else 0


static func dig_speed(cards: Dictionary) -> float:
	return 1.0 + 0.2 * n_level(cards, "mspd")


static func range_shape(cards: Dictionary) -> Array[Vector2i]:
	var shape := _steps_shape(level(cards, "range"))
	# 貫通掘りは右隣のマスを足す。
	for x in range(1, pierce(cards) + 1):
		if not shape.has(Vector2i(x, 0)):
			shape.append(Vector2i(x, 0))
	return shape


## ドリルラッシュが通り道の1点ごとに壊す形。Lv l は採掘範囲 Lv(l−1) の形で、採掘範囲と貫通掘りでは広げない（0056）。
static func drill_shape(cards: Dictionary) -> Array[Vector2i]:
	return _steps_shape(maxi(level(cards, "drill") - 1, 0))


## 採掘範囲の段を Lv steps まで重ねた形。
static func _steps_shape(steps: int) -> Array[Vector2i]:
	var shape: Array[Vector2i] = []
	for step: Array in RANGE_STEPS.slice(0, steps + 1):
		for offset: Vector2i in step:
			shape.append(offset)
	return shape


static func move_speed(cards: Dictionary) -> float:
	return 1.0 + 0.1 * n_level(cards, "move")


static func heat_bonus(cards: Dictionary, block: Rules.Block) -> float:
	match block:
		Rules.Block.WOOD:
			return n_level(cards, "wood")
		Rules.Block.STONE:
			return n_level(cards, "stoneb")
		Rules.Block.COPPER:
			return n_level(cards, "copperb")
		Rules.Block.GOLD:
			return n_level(cards, "goldb")
	return 0.0


static func extra_seconds(cards: Dictionary) -> float:
	return n_level(cards, "time")


static func scroll_rate(cards: Dictionary) -> float:
	return maxf(0.5, 1.0 - 0.03 * n_level(cards, "wind"))


static func ash_multiplier(cards: Dictionary) -> float:
	return 1.0 + 0.1 * n_level(cards, "ash") + 0.25 * level(cards, "ashr")


## その素材の採掘時間に掛ける倍率（砕きのカード）。N の砕き（木・石・銅）だけ n_level を使う（0119）。
static func dig_time_rate(cards: Dictionary, block: Rules.Block) -> float:
	var id: String = CRUSH_IDS.get(block, "")
	return 1.0 - 0.12 * (n_level(cards, id) if find(id).get("rarity") == "N" else level(cards, id))


static func pieces(cards: Dictionary) -> int:
	return 1 + level(cards, "bless")


static func spark_chance(cards: Dictionary) -> float:
	return 0.1 * level(cards, "spark")


static func streak_cap(cards: Dictionary) -> float:
	return float(level(cards, "streak"))


static func diamond_bonus(cards: Dictionary) -> float:
	return 0.03 * level(cards, "dia")


static func chain_chance(cards: Dictionary) -> float:
	return 0.1 * level(cards, "chain")


static func blast_chance(cards: Dictionary) -> float:
	return 0.05 * level(cards, "blast")


static func pierce(cards: Dictionary) -> int:
	return 2 * level(cards, "pierce")


static func gold_chance(cards: Dictionary) -> float:
	return 0.1 * level(cards, "goldw")


static func alchemy_chance(cards: Dictionary) -> float:
	return 0.05 * level(cards, "alch")


## コンボの数に応じて温度に掛ける倍率。
static func combo_rate(cards: Dictionary, combo: int) -> float:
	return minf(3.0, 1.0 + 0.05 * level(cards, "combo") * combo)


## 時の砂（0098）: 残りが時間切れの警告の秒数以下のとき、壊れるたびに足す秒数と、1フェーズで足せる合計。
static func sand_seconds(cards: Dictionary) -> float:
	return 0.1 * level(cards, "sand")


static func sand_budget(cards: Dictionary) -> float:
	return 3.0 * level(cards, "sand")


static func rain_count(cards: Dictionary) -> int:
	return 3 * level(cards, "rain")


## 氷結が来る間隔。0 ならカードがない。
static func freeze_interval(cards: Dictionary) -> float:
	var lv := level(cards, "freeze")
	return 11.0 - lv if lv > 0 else 0.0


static func freeze_seconds(cards: Dictionary) -> float:
	return 2.0 + 0.5 * (level(cards, "freeze") - 1)


## 流星群が来る間隔。0 ならカードがない。
static func meteor_interval(cards: Dictionary) -> float:
	var lv := level(cards, "meteor")
	return maxf(6.0, 16.0 - 2.0 * lv) if lv > 0 else 0.0


static func meteor_count(cards: Dictionary) -> int:
	return 3 + level(cards, "meteor")


## ドリルラッシュに要る壊した数。0 ならカードがない。
static func drill_need(cards: Dictionary) -> int:
	var lv := level(cards, "drill")
	return maxi(8, 22 - 3 * lv) if lv > 0 else 0


static func drill_seconds(cards: Dictionary) -> float:
	return 5.0 + level(cards, "drill")


## 大噴火で次のフェーズへ持ち越す割合。
static func erupt_rate(cards: Dictionary) -> float:
	return minf(1.0, 0.5 * level(cards, "erupt"))


## 黄金時代が始まる間隔。0 ならカードがない。
static func golden_interval(cards: Dictionary) -> float:
	var lv := level(cards, "golden")
	return maxf(14.0, 32.0 - 3.0 * lv) if lv > 0 else 0.0


static func golden_seconds(cards: Dictionary) -> float:
	return 8.0 + level(cards, "golden")


## 磁石が引き寄せる間隔。0 ならカードがない。
static func magnet_interval(cards: Dictionary) -> float:
	var lv := level(cards, "magnet")
	return maxf(0.4, 1.4 - 0.25 * lv) if lv > 0 else 0.0


static func revives(cards: Dictionary) -> int:
	return level(cards, "phoenix")


## 一時停止に出す「持っている能力」（0065）。持っているカードだけを SSR → SR → R → N、同じレア度は定義順。
static func abilities(cards: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for rarity in Gacha.RARITY_ORDER:
		for card in ALL:
			var lv := level(cards, card.id)
			if card.rarity == rarity and lv > 0:
				result.append({"id": card.id, "name": card.name, "rarity": rarity, "level": lv, "effect": describe(card.id, lv)})
	return result


## 図鑑の小窓の行。見出しのあとに Lv1〜上限。見つけていないカードと、ランで届いた Lv より先の効果は伏せる。
static func book_lines(card: Dictionary, lv: int) -> PackedStringArray:
	if lv <= 0:
		return PackedStringArray(["%s　%s　未発見" % [card.rarity, HIDDEN]])
	var result := PackedStringArray(["%s　%s　%s" % [card.name, card.rarity, level_text(card.id, lv)]])
	for i in range(1, MAX_LEVEL + 1):
		result.append("%s%s　%s" % ["▶" if i == lv else "　", level_text(card.id, i), describe(card.id, i) if i <= lv else HIDDEN])
	return result


## 説明文を RichTextLabel の BBCode にする。文の中の {id} は、その id のカードのアイコン（size px 四方）にする（0152）。
static func rich_text(text: String, size: int) -> String:
	var result := text.replace("[", "[lb]")
	for card in ALL:
		result = result.replace("{%s}" % card.id, "[img=%dx%d]res://images/cards/icon_%s.png[/img]" % [size, size, card.id])
	return result


static func describe(id: String, lv: int) -> String:
	var only := {id: lv}
	var crushed: Variant = CRUSH_IDS.find_key(id)
	if crushed != null:
		return "%sの採掘時間 -%d%%" % [BLOCK_NAMES[crushed], roundi(100.0 * (1.0 - dig_time_rate(only, crushed)))]
	match id:
		"mspd":
			return "採掘速度 +%d%%" % roundi(100.0 * (dig_speed(only) - 1.0))
		"range":
			return "一度に掘る範囲 %dマス" % range_shape(only).size()
		"move":
			return "移動速度 +%d%%" % roundi(100.0 * (move_speed(only) - 1.0))
		"wood":
			return "木の温度 %d℃" % roundi(Rules.heat[Rules.Block.WOOD] + heat_bonus(only, Rules.Block.WOOD))
		"stoneb":
			return "石の温度 %d℃" % roundi(Rules.heat[Rules.Block.STONE] + heat_bonus(only, Rules.Block.STONE))
		"copperb":
			return "銅の温度 %d℃" % roundi(Rules.heat[Rules.Block.COPPER] + heat_bonus(only, Rules.Block.COPPER))
		"goldb":
			return "金の温度 %d℃" % roundi(Rules.heat[Rules.Block.GOLD] + heat_bonus(only, Rules.Block.GOLD))
		"time":
			return "制限時間 +%d秒" % roundi(extra_seconds(only))
		"wind":
			return "スクロール速度 -%d%%" % roundi(100.0 * (1.0 - scroll_rate(only)))
		"ash":
			return "獲得する灰 +%d%%" % (10 * n_level(only, id))
		"bless":
			return "ブロックを壊した時、温度が%d倍上がる" % pieces(only)
		"spark":
			return "掘るたび%d%%で焚き火に+%d℃" % [10 * lv, int(SPARK_HEAT)]
		"streak":
			return "掘り続けるほど採掘速度UP（20秒で最大+%d%%）" % roundi(100.0 * streak_cap(only))
		"dia":
			return "ダイヤの出現率 +%d%%" % (3 * lv)
		"chain":
			return "隣の同じブロックを%d%%で連鎖して掘る" % (10 * lv)
		"ashr":
			return "獲得する灰 +%d%%" % (25 * lv)
		"blast":
			return "%d%%で周囲3×3を一斉に破壊" % (5 * lv)
		"pierce":
			return "カーソルから右へ%dマスも掘る（{range}採掘範囲と重なるマスは増えない）" % pierce(only)
		"goldw":
			return "木の%d%%が金ブロック（%d℃）" % [10 * lv, roundi(Rules.heat[Rules.Block.GOLD])]
		"alch":
			return "掘るたび%d%%で上位素材との温度の差ぶん上がる" % (5 * lv)
		"combo":
			return "コンボ1つにつき温度 +%d%%（最大×3）" % (5 * lv)
		"sand":
			return "残り%s秒以下のとき、掘るたび制限時間 +%.1f秒（1フェーズ%d秒まで）" % [
				str(Rules.warning_seconds).trim_suffix(".0"), sand_seconds(only), roundi(sand_budget(only))]
		"rain":
			return "フェーズ開始時にダイヤが%d個出現" % rain_count(only)
		"freeze":
			return "%d秒ごと、画面のブロックが%d%%以上ならスクロールが%.1f秒停止" % [
				roundi(freeze_interval(only)), roundi(Rules.freeze_start_ratio * 100.0), freeze_seconds(only)]
		"meteor":
			return "%d秒ごとに隕石%d個。着弾地点が一斉に焚き火へ" % [roundi(meteor_interval(only)), meteor_count(only)]
		"drill":
			# Lv1 は1マスなので範囲を書かない（docs/cards.md の文のまま）。
			var area := "" if lv <= 1 else "（範囲%dマス）" % drill_shape(only).size()
			return "%dマス掘るごとに%d秒間、カーソルが通った所を即時に掘る%s" % [drill_need(only), roundi(drill_seconds(only)), area]
		"erupt":
			return "フェーズクリア時、余った温度の%d%%を次へ持ち越し＋大噴火" % roundi(100.0 * erupt_rate(only))
		"golden":
			return "%d秒ごとに%d秒間、全ブロックの温度が10℃" % [roundi(golden_interval(only)), roundi(golden_seconds(only))]
		"magnet":
			return "%.2f秒ごとに近くのブロックが勝手に焚き火へ" % magnet_interval(only)
		"phoenix":
			return "ゲームオーバーから%d回復活" % revives(only)
	return ""


## セーブから読んだ値を {id: 1〜5} にする。知らない id・数でない値・0 以下は捨てる。
static func sanitize(raw: Variant) -> Dictionary:
	var result := {}
	if not (raw is Dictionary):
		return result
	for card in ALL:
		var value: Variant = raw.get(card.id)
		if (value is int or value is float) and int(value) >= 1:
			result[card.id] = mini(int(value), MAX_LEVEL)
	return result
