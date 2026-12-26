extends SceneTree
## 硬いブロックの絵（0229）。青みのある鉄の板に斜めの光の筋と四隅の鋲を描く。
## ほかのブロックの絵と同じく 16×16 ドットを、1000×1000 の真ん中の 128px 角（1ドット 8px）に描く。
##   godot --headless --path . --script res://tools/make_hard_block.gd
##   godot --headless --path . --import

const PLATE := [
	"KKKKKKKKKKKKKKKK",
	"KWWWWWWWWWWWWWLK",
	"KWoLLLLLLLLLLoMK",
	"KWLLLLLLLWLLLMMK",
	"KWLLLLLLWLLLLMMK",
	"KWLLLLLWLLLLLMMK",
	"KWLLLLWLLLLLLMMK",
	"KWLLLWLLLLLLLMMK",
	"KWLLWLLLLLLLLMMK",
	"KWLWLLLLLLLLLMMK",
	"KWWLLLLLLLLLLMMK",
	"KWLLLLLLLLLLLMMK",
	"KWLLLLLLLLLLLMMK",
	"KWoMMMMMMMMMMoMK",
	"KLMMMMMMMMMMMMDK",
	"KKKKKKKKKKKKKKKK",
]
const COLORS := {"K": "0b0910", "W": "a9b8d0", "L": "55617a", "M": "2d3444", "D": "1f2430", "o": "d8e2f0"}
const SIZE := 1000
const DOT := 8
const CORNER := 436


func _init() -> void:
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in PLATE.size():
		for x in PLATE[y].length():
			image.fill_rect(Rect2i(CORNER + x * DOT, CORNER + y * DOT, DOT, DOT), Color(COLORS[PLATE[y][x]]))
	quit(image.save_png(ProjectSettings.globalize_path("res://images/hard.png")))
