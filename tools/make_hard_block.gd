extends SceneTree
## 硬いブロックの絵（0138）。黒い岩の塊をひび割れで区切り、塊ごとに左上を明るく、右下を暗くする。
## ほかのブロックの絵と同じく 16×16 ドットを、1000×1000 の真ん中の 128px 角（1ドット 8px）に描く。
##   godot --headless --path . --script res://tools/make_hard_block.gd
##   godot --headless --path . --import

## 「#」はひび割れと縁。英字は岩の塊で、同じ字が1つの塊。
const ROCK := [
	"################",
	"#aaaaa#bbbbbbbb#",
	"#aaaaa#bbbbbbbb#",
	"#aaaaa#bbbbbbb##",
	"#aaaa#cccc#bbbb#",
	"#####ccccc#bbbb#",
	"#ddd#ccccc######",
	"#ddd#cccc#eeeee#",
	"#dddd####eeeeee#",
	"#dddd#ffff#eeee#",
	"#####fffff#eeee#",
	"#gggg#ffff######",
	"#gggg#fff#hhhhh#",
	"#ggggg###hhhhhh#",
	"#ggggg#hhhhhhhh#",
	"################",
]
const CRACK := Color("0b0910")
## 塊ごとの色の組（地・右下の影・左上の光）。隣の塊と明るさを変えて、塊を見分けやすくする。
const TONES := [
	[Color("2a2534"), Color("1b1722"), Color("3f3a4c")],
	[Color("24202d"), Color("16131c"), Color("37324a")],
	[Color("2f2a3b"), Color("1e1a27"), Color("4a4459")],
]
const TONE_OF := {"a": 0, "b": 1, "c": 2, "d": 1, "e": 0, "f": 1, "g": 2, "h": 0}
const SIZE := 1000
const DOT := 8
const CORNER := 436


func _init() -> void:
	var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in ROCK.size():
		for x in ROCK[y].length():
			image.fill_rect(Rect2i(CORNER + x * DOT, CORNER + y * DOT, DOT, DOT), _color(x, y))
	quit(image.save_png(ProjectSettings.globalize_path("res://images/hard.png")))


func _color(x: int, y: int) -> Color:
	var piece: String = ROCK[y][x]
	if piece == "#":
		return CRACK
	var tone: Array = TONES[TONE_OF[piece]]
	if ROCK[y - 1][x] != piece or ROCK[y][x - 1] != piece:
		return tone[2]
	if ROCK[y + 1][x] != piece or ROCK[y][x + 1] != piece:
		return tone[1]
	return tone[0]
