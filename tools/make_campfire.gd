extends SceneTree
## 焚き火の土台（組んだ丸太と熾火）のドット絵を images/campfire.png に書き出す（0049）。
## 見本はキービジュアル「FIRE STARTING」の焚き火。丸太の色は届いた wood_planks.png の4色に樹皮の影（D）と切り口（C）の2色を足し、熾火は3色。
## 樹皮のてかり（H）と切り口の外の輪（R）は同じ色。
##   godot --headless --path . --script res://tools/make_campfire.gd
##   godot --headless --path . --import

const PATH := "res://images/campfire.png"
## 1点の大きさ。届いた素材と同じ 4px。
const DOT := 4
const PALETTE := {
	"K": "3a240e", # 縁
	"D": "553417", # 樹皮の影
	"M": "704a24", # 樹皮
	"L": "a5743c", # 樹皮の明るいところ
	"H": "be8e50", # 樹皮のてかり
	"R": "be8e50", # 切り口の外の輪
	"C": "e0b878", # 切り口
	"r": "a8321a", # 熾火の暗いところ
	"E": "f07a1e", # 熾火
	"Y": "ffc628", # 熾火の明るいところ
}
## 40×16 点。「.」は透明。奥の丸太、手前の丸太、その下の熾火。
const GRID: Array[String] = [
	"........................................",
	"........................................",
	"......KKKKKKKKKKKKKKKKKKKKKKKKKKKK......",
	"......KRRRKMLLMLLLMLLLLMLLLMLKRRRK......",
	"......KRDRKMMMMDMMMMMMDMMMMMMKRDRK......",
	"......KRRRKDDMDDDDDDMDDDDDMDDKRRRK......",
	"......KKKKKKKKKKKKKKKKKKKKKKKKKKKK......",
	".KKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKK.",
	"KRRRRKLHHHLLHHHHLLLHHHLLHHHHLLHHHLKRRRRK",
	"KRCCRKLLLDLLLLLLLLDLLLLLLLDLLLLLLLKRCCRK",
	"KRCDRKMMLMMMMMDMMMMMMLMMMMMMDMMMMMKRCDRK",
	"KRCCRKMMMMDMMMMMMMMMMMDMMMMMMMMMDMKRCCRK",
	"KRRRRKDDDDDDDMDDDDDDDDDDDMDDDDDDDDKRRRRK",
	".KKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKKK.",
	"....rEYErrEYYEErEYErEEYYErEYErEEYErr....",
	".....rrErrrEErrrErrrrEErrrErrrEErrr.....",
]


func _init() -> void:
	var image := Image.create_empty(GRID[0].length() * DOT, GRID.size() * DOT, false, Image.FORMAT_RGBA8)
	for y in GRID.size():
		assert(GRID[y].length() == GRID[0].length(), "row %d has a different width" % y)
		for x in GRID[y].length():
			var key := GRID[y][x]
			if key != ".":
				image.fill_rect(Rect2i(x * DOT, y * DOT, DOT, DOT), Color(PALETTE[key]))
	var error := image.save_png(PATH)
	if error != OK:
		push_error("could not write %s (%d)" % [PATH, error])
	print("make_campfire: wrote %s" % PATH)
	quit()
