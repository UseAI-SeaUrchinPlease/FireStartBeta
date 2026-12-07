extends SceneTree
## 鉱夫が持つつるはしのドット絵を images/pickaxe.png に書き出す（0069）。届いた絵が来るまでの代わり。
## 鉱夫は画面で 16×30px なので、1点 = 1px で描く。色は鉱夫の絵に合わせて、縁取りのない平らな色。
## 握る所は左下の (1, 11)。Player はここを手に合わせて回す。
##   godot --headless --path . --script res://tools/make_pickaxe.gd
##   godot --headless --path . --import

const PATH := "res://images/pickaxe.png"
const PALETTE := {
	"H": "8c8c99", # 頭
	"L": "c4c4d0", # 頭の明るいところ
	"W": "8a5a2b", # 柄
}
## 12×12 点。「.」は透明。上に頭、左下へ柄。
const GRID: Array[String] = [
	"...HHHHHH...",
	".HHLLLLLLHH.",
	"HH....W...HH",
	"H.....W....H",
	".....W......",
	".....W......",
	"....W.......",
	"....W.......",
	"...W........",
	"...W........",
	"..W.........",
	".W..........",
]


func _init() -> void:
	var image := Image.create_empty(GRID[0].length(), GRID.size(), false, Image.FORMAT_RGBA8)
	for y in GRID.size():
		assert(GRID[y].length() == GRID[0].length(), "row %d has a different width" % y)
		for x in GRID[y].length():
			var key := GRID[y][x]
			if key != ".":
				image.set_pixel(x, y, Color(PALETTE[key]))
	var error := image.save_png(PATH)
	if error != OK:
		push_error("could not write %s (%d)" % [PATH, error])
	print("make_pickaxe: wrote %s" % PATH)
	quit()
