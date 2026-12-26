class_name Gacha
extends RefCounted
## PRAY の抽選。レア度を重みで引き、その中のカードを一様に引く。数値は試作の値の仮決め（docs/todo.md）。

const RARITY_ORDER: Array[String] = ["SSR", "SR", "R", "N"]
const WEIGHTS: Dictionary[String, int] = {"N": 60, "R": 28, "SR": 10, "SSR": 2}
## この枚数ごとに R 以上を1枚保証する。
const GUARANTEE_EVERY := 10


static func cost(count: int) -> int:
	return Rules.pray_cost * count


## count 枚引いた結果。cards は書き換えない。
## 1回ずつ引くラン中の PRAY は、それまでに引いた枚数 pulled と、今の10枚のうちに R 以上が出たか got_rare を渡して保証を続ける。
## excluded の id は抽選から抜く（デッキで上限のカード。#151）。
## 上限のカードは上限のまま（ラン中は excluded で抜くので出ない）。
## 戻り値: {"cards": 引いたあとの {id: レベル}, "draws": [{id, rarity, level, new}], "got_rare": 次に渡す got_rare}
static func pull(cards: Dictionary, count: int, rng: RandomNumberGenerator, pulled := 0, got_rare := false, excluded: Array[String] = [], min_rarity := "N") -> Dictionary:
	var result := cards.duplicate()
	var draws: Array[Dictionary] = []
	for i in count:
		var rarity := _roll_rarity(rng, excluded, min_rarity)
		if (pulled + i + 1) % GUARANTEE_EVERY == 0:
			if not got_rare and rarity == "N":
				rarity = _lowest_rare(excluded)
			got_rare = false
		elif rarity != "N":
			got_rare = true
		var pool := _cards_of(rarity, excluded)
		var id: String = pool[rng.randi_range(0, pool.size() - 1)].id
		var level := Cards.level(result, id)
		var draw := {"id": id, "rarity": rarity, "new": level == 0}
		level = mini(level + 1, Cards.MAX_LEVEL)
		result[id] = level
		draw.level = level
		draws.append(draw)
	return {"cards": result, "draws": draws, "got_rare": got_rare}


static func can_pull(excluded: Array[String], min_rarity: String) -> bool:
	return not _available(excluded, min_rarity).is_empty()


static func _available(excluded: Array[String], min_rarity: String) -> Array[String]:
	var available: Array[String] = []
	for rarity in RARITY_ORDER:
		if not _cards_of(rarity, excluded).is_empty():
			available.append(rarity)
		if rarity == min_rarity:
			break
	return available


## カードが1枚もないレア度は抜いて、残りの重みで引く。
static func _roll_rarity(rng: RandomNumberGenerator, excluded: Array[String], min_rarity: String) -> String:
	var available := _available(excluded, min_rarity)
	var total := 0
	for rarity in available:
		total += WEIGHTS[rarity]
	var x := rng.randi_range(0, total - 1)
	for rarity in available:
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
