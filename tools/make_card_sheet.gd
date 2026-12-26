extends Node
## 開発者向けに、全カードの絵（CardView、Lv1）を1枚に並べた docs/cards.png を書き出す（0148）。
## 図鑑と同じく SSR → SR → R → N で段を分け、同じレア度は Cards.ALL の順。各カードの下に id を添える。
## カードの絵を描くので、headless では動かない。窓を開いて走らせる（書き出したら自分で閉じる）:
##   godot --path . res://tools/make_card_sheet.tscn
## 書き出すときに、載せたカードと絵の指紋を docs/cards_sheet.txt に書く（tools/card_sheet_manifest.gd）。
## tests/test_rules.gd がこれを今のカードと比べ、カードを足したり名前・レア度・絵を変えたりしたのに作り直していなければ落とす。

const Manifest := preload("res://tools/card_sheet_manifest.gd")
## 1行に並べる枚数と、すきま・外側の余白・id の行の高さ（px、書き出す前の大きさ）。
const COLUMNS := 12
const GAP := 8
const MARGIN := 16
const ID_HEIGHT := 16
const HEADING_HEIGHT := 24
## 書き出すときの倍率。ドットの絵なので最近傍で拡大する。
const SCALE := 2
const BACKGROUND := Color(0.09, 0.07, 0.13)
const NOTE_COLOR := Color(1, 1, 1, 0.6)

func _ready() -> void:
	var sheet := Control.new()
	var y := MARGIN
	var title := _label("全カード一覧（%d枚）　カードは Lv1。作り直し: godot --path . res://tools/make_card_sheet.tscn" % Cards.ALL.size(), 12, NOTE_COLOR)
	title.position = Vector2(MARGIN, y)
	sheet.add_child(title)
	y += HEADING_HEIGHT
	var width := MARGIN * 2 + COLUMNS * int(CardView.SIZE.x) + (COLUMNS - 1) * GAP
	for rarity in Gacha.RARITY_ORDER:
		var cards := Manifest.ordered().filter(func(card: Dictionary) -> bool: return card.rarity == rarity)
		var heading := _label("%s　%d枚" % [rarity, cards.size()], 16, Pray.RARITY_COLORS[rarity])
		heading.position = Vector2(MARGIN, y)
		sheet.add_child(heading)
		y += HEADING_HEIGHT
		for i in cards.size():
			var at := Vector2(MARGIN + (i % COLUMNS) * (CardView.SIZE.x + GAP), y + (i / COLUMNS) * (CardView.SIZE.y + ID_HEIGHT + GAP))
			var view := CardView.new().setup(cards[i], 1)
			view.position = at
			sheet.add_child(view)
			var id := _label(cards[i].id, 12, NOTE_COLOR)
			id.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			id.position = at + Vector2(0, CardView.SIZE.y)
			id.size = Vector2(CardView.SIZE.x, ID_HEIGHT)
			sheet.add_child(id)
		var rows := ceili(cards.size() / float(COLUMNS))
		y += rows * int(CardView.SIZE.y + ID_HEIGHT + GAP) + GAP
	var viewport := SubViewport.new()
	viewport.size = Vector2i(width, y + MARGIN - GAP)
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var background := ColorRect.new()
	background.color = BACKGROUND
	background.size = viewport.size
	viewport.add_child(background)
	viewport.add_child(sheet)
	add_child(viewport)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.resize(image.get_width() * SCALE, image.get_height() * SCALE, Image.INTERPOLATE_NEAREST)
	var error := image.save_png(Manifest.SHEET)
	var file := FileAccess.open(Manifest.MANIFEST, FileAccess.WRITE) if error == OK else null
	if file:
		file.store_string(Manifest.text())
		file.close()
		print("wrote %s (%dx%d) and %s" % [Manifest.SHEET, image.get_width(), image.get_height(), Manifest.MANIFEST])
	else:
		push_error("could not write %s or %s" % [Manifest.SHEET, Manifest.MANIFEST])
	get_tree().quit(0 if file else 1)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label
