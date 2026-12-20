extends SceneTree
## 流星群の隕石のドット絵を images/meteor.png に書き出す（0106）。届いた絵が来るまでの代わり。
## 12×12 点で、画面では 2倍（24px）で描く。左下が落ちていく向きの前で、熱で明るく光る。色は平らで縁取りなし。
##   godot --headless --path . --script res://tools/make_meteor.gd
##   godot --headless --path . --import

const PATH := "res://images/meteor.png"
const PALETTE := {
	"D": "4a3b3b", # 岩の暗いところ
	"R": "6e5a52", # 岩
	"L": "9a8274", # 岩の明るいところ
	"O": "ff8a2a", # 熱で光るひび
	"Y": "ffd26a", # 前の縁の熱
	"W": "fff4d0", # 一番熱いところ
}
## 12×12 点。「.」は透明。
const GRID: Array[String] = [
	"....RRRR....",
	"..RRLLRRRD..",
	".RLLRRRORRD.",
	".RLRRROORRD.",
	"RRRRORRRRRDD",
	"YRRROORRRRDD",
	"YORRRRRRORDD",
	"YYORRRRROORD",
	".WYORRRRRRD.",
	".WYYORRRRDD.",
	"..WYYYORDD..",
	"....WWYY....",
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
	print("make_meteor: wrote %s" % PATH)
	quit()
