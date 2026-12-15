class_name Gacha
extends RefCounted
## PRAY の抽選。レア度を重みで引き、その中のカードを一様に引く。数値は試作の値の仮決め（docs/todo.md）。

## PRAY のボタンになる回数。100連・1000連はここに足す。
const PULL_COUNTS: Array[int] = [1, 10]
const RARITY_ORDER: Array[String] = ["SSR", "SR", "R", "N"]
const WEIGHTS: Dictionary[String, int] = {"N": 60, "R": 28, "SR": 10, "SSR": 2}
## 上限のカードが出たときに戻る灰。
const REFUNDS: Dictionary[String, int] = {"N": 1, "R": 3, "SR": 8, "SSR": 20}
## この枚数ごとに R 以上を1枚保証する。
const GUARANTEE_EVERY := 10


static func cost(count: int) -> int:
	return Rules.pray_cost * count


## count 枚引いた結果。cards は書き換えない。
## 1回ずつ引くラン中の PRAY は、それまでに引いた枚数 pulled と、今の10枚のうちに R 以上が出たか got_rare を渡して保証を続ける。
## excluded の id は抽選から抜く（デッキで上限のカード。#151）。
## 戻り値: {"cards": 引いたあとの {id: レベル}, "draws": [{id, rarity, level, new, refund}], "refund": 灰の合計, "got_rare": 次に渡す got_rare}
static func pull(cards: Dictionary, count: int, rng: RandomNumberGenerator, pulled := 0, got_rare := false, excluded: Array[String] = []) -> Dictionary:
	var result := cards.duplicate()
	var draws: Array[Dictionary] = []
	var refund := 0
	for i in count:
		var rarity := _roll_rarity(rng, excluded)
		if (pulled + i + 1) % GUARANTEE_EVERY == 0:
			if not got_rare and rarity == "N":
				rarity = _lowest_rare(excluded)
			got_rare = false
		elif rarity != "N":
			got_rare = true
		var pool := _cards_of(rarity, excluded)
		var id: String = pool[rng.randi_range(0, pool.size() - 1)].id
		var level := Cards.level(result, id)
		var draw := {"id": id, "rarity": rarity, "new": level == 0, "refund": 0}
		if level < Cards.MAX_LEVEL:
			level += 1
			result[id] = level
		else:
			draw.refund = REFUNDS[rarity]
			refund += draw.refund
		draw.level = level
		draws.append(draw)
	return {"cards": result, "draws": draws, "refund": refund, "got_rare": got_rare}


## 引いた結果をカードごとにまとめる（11枚以上の見せ方）。レア度の高い順、同じレア度は定義順。
## 戻り値: [{id, rarity, count, from, to, refund}]（from は引く前のレベル）
static func summarize(before: Dictionary, draws: Array[Dictionary]) -> Array[Dictionary]:
	var by_id := {}
	for draw in draws:
		if not by_id.has(draw.id):
			by_id[draw.id] = {"id": draw.id, "rarity": draw.rarity, "count": 0,
				"from": Cards.level(before, draw.id), "to": 0, "refund": 0}
		var row: Dictionary = by_id[draw.id]
		row.count += 1
		row.to = draw.level
		row.refund += draw.refund
	var rows: Array[Dictionary] = []
	for rarity in RARITY_ORDER:
		for card in _cards_of(rarity):
			if by_id.has(card.id):
				rows.append(by_id[card.id])
	return rows


## カードが1枚もないレア度は抜いて、残りの重みで引く。
static func _roll_rarity(rng: RandomNumberGenerator, excluded: Array[String] = []) -> String:
	var total := 0
	for rarity in RARITY_ORDER:
		if not _cards_of(rarity, excluded).is_empty():
			total += WEIGHTS[rarity]
	var x := rng.randi_range(0, total - 1)
	for rarity in RARITY_ORDER:
		if _cards_of(rarity, excluded).is_empty():
			continue
		x -= WEIGHTS[rarity]
		if x < 0:
			return rarity
	return "N"


## 保証で N から上げるレア度。R が全部抜けていたら SR、SR もなければ SSR。どれもなければ N のまま。
static func _lowest_rare(excluded: Array[String]) -> String:
	for rarity in ["R", "SR", "SSR"]:
		if not _cards_of(rarity, excluded).is_empty():
			return rarity
	return "N"


static func _cards_of(rarity: String, excluded: Array[String] = []) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for card in Cards.ALL:
		if card.rarity == rarity and not excluded.has(card.id):
			pool.append(card)
	return pool
