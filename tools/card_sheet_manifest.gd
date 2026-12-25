extends RefCounted
## 全カードの一覧の画像（docs/cards.png）に載せる順と、載せたカードと絵の指紋（0148）。
## tools/make_card_sheet.gd が書き出すときに docs/cards_sheet.txt へ書き、tests/test_rules.gd が今のカードと比べる。
## テストは --script で走り Audio などの autoload を読めないので、カードの絵（CardView）に触らないここに分けておく。

const SHEET := "res://docs/cards.png"
const MANIFEST := "res://docs/cards_sheet.txt"
const ICON := "res://images/cards/icon_%s.png"
const ICON60 := "res://images/cards/icon60_%s.png"
const FRAME := "res://images/cards/frame_%s.png"
const CARD_VIEW := "res://scenes/main/card_view.gd"


## 一覧に載せる順（図鑑と同じ SSR → N、同じレア度は Cards.ALL の順）。
static func ordered() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for rarity in Gacha.RARITY_ORDER:
		for card in Cards.ALL:
			if card.rarity == rarity:
				result.append(card)
	return result


## 載せたカード（id・レア度・名前）と、描くのに使ったファイル（アイコン・枠・CardView のコード）の指紋。
static func text() -> String:
	var lines := PackedStringArray([
		"# docs/cards.png に載せたカードと、描いたときの絵の指紋（0148）。tools/make_card_sheet.tscn が書くので手で直さない。",
		# 改行の違いで指紋が変わらないよう、コードは LF にそろえてから測る。
		"card_view.gd\t%s" % FileAccess.get_file_as_string(CARD_VIEW).replace("\r\n", "\n").md5_text(),
	])
	for rarity in Gacha.RARITY_ORDER:
		lines.append("frame_%s\t%s" % [rarity, FileAccess.get_md5(FRAME % rarity)])
	for card in ordered():
		lines.append("%s\t%s\t%s\t%s\t%s" % [card.id, card.rarity, card.name, FileAccess.get_md5(ICON % card.id), FileAccess.get_md5(ICON60 % card.id)])
	return "\n".join(lines) + "\n"


## docs/cards_sheet.txt が今のカードと絵の指紋と同じか（一覧の画像がなければ false）。
static func is_current() -> bool:
	return FileAccess.file_exists(SHEET) and FileAccess.get_file_as_string(MANIFEST).replace("\r\n", "\n") == text()
