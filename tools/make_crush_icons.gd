extends SceneTree
## 砕きの5枚の絵を、届いた石砕きのハンマーの後ろに、その素材のブロックを置いて作る（0136）。
##   godot --headless --path . --script res://tools/make_crush_icons.gd
##   godot --headless --path . --import

const HAMMER := "res://art_src/cards/icons/29_N_crush.png"
## ハンマーの絵の1ドット（make_card_art.gd の ICON_DOT と同じ）。
const HAMMER_DOT := 16
const OUT := "res://images/cards/icon_%s.png"
const BLOCKS: Dictionary[String, String] = {
	"crushw": "res://images/wood_planks.png",
	"crush": "res://images/stone.png",
	# 盤面の銅はこの絵に変わる予定。盤面が変わったら images/copper.png に向ける（todo.md）。
	"crushc": "res://art_src/copper_new.png",
	"crushg": "res://images/gold.png",
	"crushd": "res://images/diamond.png",
}
const ICON := 30
const BLOCK := 24
## ハンマーが埋もれないように、後ろのブロックを暗くする割合。
const DIM := 0.8
const OUTLINE := Color8(26, 15, 10)


func _init() -> void:
	var hammer := _load(HAMMER)
	if hammer == null:
		quit(1)
		return
	for id in BLOCKS:
		var block := _load(BLOCKS[id])
		if block == null:
			quit(1)
			return
		var icon := Image.create_empty(ICON, ICON, false, Image.FORMAT_RGBA8)
		var corner := (ICON - BLOCK) / 2
		icon.fill_rect(Rect2i(corner - 1, corner, BLOCK + 2, BLOCK), OUTLINE)
		icon.fill_rect(Rect2i(corner, corner - 1, BLOCK, BLOCK + 2), OUTLINE)
		# 素材の絵は余白が広いので、描かれている所だけを縮める。
		var drawn := block.get_used_rect()
		for y in BLOCK:
			for x in BLOCK:
				var from := drawn.position + Vector2i((Vector2(x, y) + Vector2(0.5, 0.5)) * Vector2(drawn.size) / BLOCK)
				var color := block.get_pixelv(from)
				icon.set_pixel(corner + x, corner + y, Color(color.r * DIM, color.g * DIM, color.b * DIM))
		for y in ICON:
			for x in ICON:
				var color := hammer.get_pixel(x * HAMMER_DOT + HAMMER_DOT / 2, y * HAMMER_DOT + HAMMER_DOT / 2)
				if color.a > 0:
					icon.set_pixel(x, y, color)
		if icon.save_png(ProjectSettings.globalize_path(OUT % id)) != OK:
			push_error("書き出せません: " + OUT % id)
			quit(1)
			return
	quit(0)


func _load(path: String) -> Image:
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	if image == null:
		push_error("読み込めません: " + path)
		return null
	image.convert(Image.FORMAT_RGBA8)
	return image
