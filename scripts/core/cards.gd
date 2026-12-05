class_name Cards
extends RefCounted
## カードの定義（試作の CARDS）と、持っているカードのレベルから効果の値を出す式。
## レベルの辞書は {id: レベル}。数値は試作の値の仮決め（docs/todo.md）。

const MAX_LEVEL := 5
const SPARK_HEAT := 3.0
const SPARK_COLOR := Color("ff8a3d")
## 試作の定義順。id はセーブに書くので変えない。
const ALL: Array[Dictionary] = [
	{"id": "mspd", "name": "採掘速度", "rarity": "N"},
	{"id": "range", "name": "採掘範囲", "rarity": "N"},
	{"id": "move", "name": "軽い足取り", "rarity": "N"},
	{"id": "wood", "name": "木の目利き", "rarity": "N"},
	{"id": "stoneb", "name": "石の目利き", "rarity": "N"},
	{"id": "time", "name": "延長", "rarity": "N"},
	{"id": "wind", "name": "追い風", "rarity": "N"},
	{"id": "ash", "name": "灰拾い", "rarity": "N"},
	{"id": "crush", "name": "石砕き", "rarity": "N"},
	{"id": "bless", "name": "祝福", "rarity": "R"},
	{"id": "spark", "name": "火の粉", "rarity": "R"},
	{"id": "streak", "name": "連続採掘", "rarity": "R"},
	{"id": "dia", "name": "ダイヤの輝き", "rarity": "R"},
	{"id": "chain", "name": "連鎖", "rarity": "R"},
	{"id": "ashr", "name": "灰の恵み", "rarity": "R"},
	{"id": "blast", "name": "爆裂採掘", "rarity": "SR"},
	{"id": "pierce", "name": "貫通掘り", "rarity": "SR"},
	{"id": "goldw", "name": "黄金の木", "rarity": "SR"},
	{"id": "alch", "name": "錬金術", "rarity": "SR"},
	{"id": "combo", "name": "コンボ炎", "rarity": "SR"},
	{"id": "sand", "name": "時の砂", "rarity": "SR"},
	{"id": "rain", "name": "ダイヤの雨", "rarity": "SR"},
	{"id": "freeze", "name": "氷結", "rarity": "SR"},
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


static func dig_speed(cards: Dictionary) -> float:
	return 1.0 + 0.2 * level(cards, "mspd")


static func range_shape(cards: Dictionary) -> Array[Vector2i]:
	var shape: Array[Vector2i] = []
	for step: Array in RANGE_STEPS.slice(0, level(cards, "range") + 1):
		for offset: Vector2i in step:
			shape.append(offset)
	# 貫通掘りは右隣のマスを足す。
	for x in range(1, pierce(cards) + 1):
		if not shape.has(Vector2i(x, 0)):
			shape.append(Vector2i(x, 0))
	return shape


static func move_speed(cards: Dictionary) -> float:
	return 1.0 + 0.1 * level(cards, "move")


static func heat_bonus(cards: Dictionary, block: Rules.Block) -> float:
	match block:
		Rules.Block.WOOD:
			return level(cards, "wood")
		Rules.Block.STONE:
			return level(cards, "stoneb")
	return 0.0


static func extra_seconds(cards: Dictionary) -> float:
	return level(cards, "time")


static func scroll_rate(cards: Dictionary) -> float:
	return maxf(0.5, 1.0 - 0.03 * level(cards, "wind"))


static func ash_multiplier(cards: Dictionary) -> float:
	return 1.0 + 0.1 * level(cards, "ash") + 0.25 * level(cards, "ashr")


static func stone_dig_rate(cards: Dictionary) -> float:
	return 1.0 - 0.12 * level(cards, "crush")


static func pieces(cards: Dictionary) -> int:
	return 1 + level(cards, "bless")


static func spark_chance(cards: Dictionary) -> float:
	return 0.1 * level(cards, "spark")


static func streak_cap(cards: Dictionary) -> float:
	return 0.5 * level(cards, "streak")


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


static func sand_seconds(cards: Dictionary) -> float:
	return 0.2 * level(cards, "sand")


static func rain_count(cards: Dictionary) -> int:
	return 3 * level(cards, "rain")


## 氷結が来る間隔。0 ならカードがない。
static func freeze_interval(cards: Dictionary) -> float:
	var lv := level(cards, "freeze")
	return 11.0 - lv if lv > 0 else 0.0


static func freeze_seconds(cards: Dictionary) -> float:
	return 2.0 + 0.5 * (level(cards, "freeze") - 1)


## 一時停止に出す行。持っているカードだけを定義順に「レア度 名前 LvN　今の効果」。
static func lines(cards: Dictionary) -> PackedStringArray:
	var result := PackedStringArray()
	for card in ALL:
		var lv := level(cards, card.id)
		if lv > 0:
			result.append("%s %s Lv%d　%s" % [card.rarity, card.name, lv, describe(card.id, lv)])
	return result


static func describe(id: String, lv: int) -> String:
	var only := {id: lv}
	match id:
		"mspd":
			return "採掘速度 +%d%%" % (20 * lv)
		"range":
			return "一度に掘る範囲 %dマス" % range_shape(only).size()
		"move":
			return "移動速度 +%d%%" % (10 * lv)
		"wood":
			return "木の温度 %d℃" % roundi(Rules.heat[Rules.Block.WOOD] + heat_bonus(only, Rules.Block.WOOD))
		"stoneb":
			return "石の温度 %d℃" % roundi(Rules.heat[Rules.Block.STONE] + heat_bonus(only, Rules.Block.STONE))
		"time":
			return "制限時間 +%d秒" % lv
		"wind":
			return "スクロール速度 -%d%%" % roundi(100.0 * (1.0 - scroll_rate(only)))
		"ash":
			return "獲得する灰 +%d%%" % (10 * lv)
		"crush":
			return "石の採掘時間 -%d%%" % (12 * lv)
		"bless":
			return "1ブロックで%d個" % pieces(only)
		"spark":
			return "ブロックが壊れるたび%d%%で焚き火に+%d℃" % [10 * lv, int(SPARK_HEAT)]
		"streak":
			return "掘り続けるほど採掘速度アップ（最大+%d%%）" % (50 * lv)
		"dia":
			return "ダイヤの出現率 +%d%%" % (3 * lv)
		"chain":
			return "隣の同じブロックが%d%%で連鎖して壊れる" % (10 * lv)
		"ashr":
			return "獲得する灰 +%d%%" % (25 * lv)
		"blast":
			return "掘って壊すと%d%%で周囲3×3を壊す" % (5 * lv)
		"pierce":
			return "右隣%dマスも同時に掘る" % pierce(only)
		"goldw":
			return "木の%d%%が金ブロック（温度×5）" % (10 * lv)
		"alch":
			return "壊すたび%d%%で上位素材の温度になる" % (5 * lv)
		"combo":
			return "コンボ1つにつき温度 +%d%%（最大×3）" % (5 * lv)
		"sand":
			return "壊すたび制限時間 +%.1f秒" % sand_seconds(only)
		"rain":
			return "フェーズ開始時にダイヤが%d個出現" % rain_count(only)
		"freeze":
			return "%d秒ごとにスクロールが%.1f秒停止" % [roundi(freeze_interval(only)), freeze_seconds(only)]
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
