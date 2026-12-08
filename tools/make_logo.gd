extends SceneTree
## タイトルのロゴ「FIRE STARTING」のドット絵を images/logo.png に書き出す（0055）。
## 見本はキービジュアル（docs/key_visual.png）の文字: 太い線、上が黄で下が赤、暗い縁取り。
##   godot --headless --path . --script res://tools/make_logo.gd
##   godot --headless --path . --import

const PATH := "res://images/logo.png"
const LINES: Array[String] = ["FIRE", "STARTING"]
## 文字は 5×7 マス。1マスを THICK×THICK 点で描いて線を太くし、1点を DOT px で書き出す。
const THICK := 2
const DOT := 2
## 文字の間と行の間（マス）。
const LETTER_GAP := 1
const LINE_GAP := 2
## 1行の中の上から下への色の帯。
const FILL_STOPS: Array[Color] = [Color("fff27a"), Color("ffc22e"), Color("ff7a1a"), Color("d8341a")]
const OUTLINE := Color("2a0d06")
const FONT := {
	"F": ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
	"I": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "#####"],
	"R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
	"E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
	"S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
	"T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
	"A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"N": ["#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#", "#...#"],
	"G": [".####", "#....", "#....", "#.###", "#...#", "#...#", ".###."],
}
const CELL_W := 5
const CELL_H := 7


func _init() -> void:
	var widest := 0
	for line in LINES:
		widest = maxi(widest, _line_cells(line))
	# 縁取りの分、まわりに1点ずつ空ける。
	var width := widest * THICK + 2
	var height := (LINES.size() * CELL_H + (LINES.size() - 1) * LINE_GAP) * THICK + 2
	var fill := {}
	for i in LINES.size():
		var line := LINES[i]
		var left := 1 + (widest - _line_cells(line)) * THICK / 2
		var top := 1 + i * (CELL_H + LINE_GAP) * THICK
		for j in line.length():
			var glyph: Array = FONT[line[j]]
			for row in CELL_H:
				for column in CELL_W:
					if glyph[row][column] != "#":
						continue
					for dy in THICK:
						for dx in THICK:
							var x := left + (j * (CELL_W + LETTER_GAP) + column) * THICK + dx
							var y := row * THICK + dy
							fill[Vector2i(x, top + y)] = _fill_color(float(y) / (CELL_H * THICK - 1))
	var image := Image.create_empty(width * DOT, height * DOT, false, Image.FORMAT_RGBA8)
	for y in height:
		for x in width:
			var point := Vector2i(x, y)
			var color := Color.TRANSPARENT
			if fill.has(point):
				color = fill[point]
			elif _touches(fill, point):
				color = OUTLINE
			if color.a > 0.0:
				image.fill_rect(Rect2i(x * DOT, y * DOT, DOT, DOT), color)
	var error := image.save_png(PATH)
	if error != OK:
		push_error("could not write %s (%d)" % [PATH, error])
	print("make_logo: wrote %dx%d" % [image.get_width(), image.get_height()])
	quit()


func _line_cells(line: String) -> int:
	return line.length() * (CELL_W + LETTER_GAP) - LETTER_GAP


## ドット絵らしく、なめらかにせず帯に分ける。
func _fill_color(t: float) -> Color:
	return FILL_STOPS[roundi(clampf(t, 0.0, 1.0) * (FILL_STOPS.size() - 1))]


## 斜めも含めて隣に文字の点がある。
func _touches(fill: Dictionary, point: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if fill.has(point + Vector2i(dx, dy)):
				return true
	return false
