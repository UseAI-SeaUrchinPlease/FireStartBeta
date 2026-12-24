extends SceneTree
## ラン画面の坑道の景色を上の3層と盤面の岩壁に分けて書き出す（#128、#264）。
## どの層も横につなげて繰り返せる（左端と右端がつながる）。1点はブロックの素材と同じ 4px。
##   far:  奥の岩壁（不透明。背景の単色の代わり）
##   mid:  天井と床の岩、天井から吊るしたランタン
##   near: 天井から下がる手前の鍾乳石
##   board: 盤面の後ろの岩壁（far と同じ作り方で、上下を暗くしない。盤面の高さ 192px）
##   godot --headless --path . --script res://tools/make_run_background.gd
##   godot --headless --path . --import

const DOT := 4
const H := 42
const OUT := "res://images/run_bg_%s.png"
## 層ごとの幅（点）。手前ほど繰り返しが目立つので広くする。
const WIDTH := {"far": 160, "mid": 240, "near": 320}

const WALL := [Color("1a1424"), Color("211a2d"), Color("2a2138"), Color("342944")]
const CRYSTAL := [Color("3b4f8a"), Color("6f8fd8")]
const ROCK := Color("100c17")
const ROCK_EDGE := Color("231b30")
const FLOOR_TOP := Color("2e2440")
## 床の面の高さ（点）。焚き火の土台の下端（Mining の Campfire の y 120 + 12px）に合わせる。
const FLOOR := 33
const IRON := Color("1e1e26")
const LAMP_BRIGHTNESS := 0.75
const LAMP := [Color("ffe08a"), Color("ffb347"), Color("c8641e")]
const NEAR := Color("09060e")
const NEAR_EDGE := Color("17111f")
## 4×4 の並びの網点（明るさの段をなめらかに見せる）。
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]


func _init() -> void:
	_save("far", _far())
	_save("mid", _mid())
	_save("near", _near())
	_save("board", _board())
	quit()


func _save(layer: String, image: Image) -> void:
	image.resize(image.get_width() * DOT, image.get_height() * DOT, Image.INTERPOLATE_NEAREST)
	image.save_png(OUT % layer)
	print("wrote ", OUT % layer)


## 0〜1 の決まった乱数。x は period で巡回する。
func _rand(x: int, y: int, period: int, salt: int) -> float:
	return float(hash([posmod(x, period), y, salt]) & 0xffff) / 65535.0


## 横に巡回する1次元のなめらかな値。
func _wave(x: float, scale: float, period: int, salt: int) -> float:
	var cells := maxi(1, roundi(period / scale))
	var t := x / period * cells
	var i := floori(t)
	var f := t - i
	f = f * f * (3.0 - 2.0 * f)
	return lerpf(_rand(i, 0, cells, salt), _rand(i + 1, 0, cells, salt), f)


## 横に巡回する2次元のなめらかな値。
func _noise(x: float, y: float, scale: float, period: int, salt: int) -> float:
	var cells := maxi(1, roundi(period / scale))
	var tx := x / period * cells
	var ty := y / scale
	var ix := floori(tx)
	var iy := floori(ty)
	var fx := tx - ix
	var fy := ty - iy
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var top := lerpf(_rand(ix, iy, cells, salt), _rand(ix + 1, iy, cells, salt), fx)
	var bottom := lerpf(_rand(ix, iy + 1, cells, salt), _rand(ix + 1, iy + 1, cells, salt), fx)
	return lerpf(top, bottom, fy)


func _far() -> Image:
	return _wall(H, true)


func _board() -> Image:
	return _wall(48, false)


func _wall(height: int, darken_edges: bool) -> Image:
	var w: int = WIDTH.far
	var image := Image.create(w, height, false, Image.FORMAT_RGBA8)
	for y in height:
		for x in w:
			var v := 0.6 * _noise(x, y, 16.0, w, 1) + 0.3 * _noise(x, y, 6.0, w, 2) + 0.1 * _noise(x, y, 3.0, w, 3)
			# 岩の層の筋をうっすら横に通す。
			v += 0.08 * sin((y + 6.0 * _wave(x, 40.0, w, 4)) * 0.9)
			# 上と下（天井と床の近く）は暗くする。
			if darken_edges:
				v -= 0.35 * pow(absf(y - height * 0.5) / (height * 0.5), 2.0)
			var level := clampf(v * WALL.size(), 0.0, WALL.size() - 0.001)
			var step := floori(level)
			if level - step > (BAYER[(y % 4) * 4 + x % 4] + 0.5) / 16.0 and step + 1 < WALL.size():
				step += 1
			image.set_pixel(x, y, WALL[step])
	# 壁に埋まった小さな結晶。
	for i in 7:
		var cx := floori(_rand(i, 0, 1000, 11) * w)
		var cy := 8 + floori(_rand(i, 1, 1000, 11) * (height - 16))
		for offset: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
			image.set_pixel(posmod(cx + offset.x, w), cy + offset.y, CRYSTAL[0])
		image.set_pixel(cx, cy, CRYSTAL[1])
	return image


func _mid() -> Image:
	var w: int = WIDTH.mid
	var image := Image.create(w, H, false, Image.FORMAT_RGBA8)
	var ceiling := []
	var floor_top := []
	# 床は焚き火の土台の下端（y 132px = 33点）にそろえ、ほぼ平らにして焚き火を床に立たせる。
	for x in w:
		ceiling.append(2 + roundi(5.0 * _wave(x, 24.0, w, 21) + 2.0 * _wave(x, 6.0, w, 22)))
		floor_top.append(FLOOR - (1 if _wave(x, 9.0, w, 23) > 0.7 else 0))
	for x in w:
		for y in H:
			if y < ceiling[x]:
				image.set_pixel(x, y, ROCK_EDGE if y == ceiling[x] - 1 else ROCK)
			elif y >= floor_top[x]:
				# 床の面は明るく、その下は小石をまばらに混ぜる。
				var pebble := _rand(x, y, w, 25) > 0.93
				image.set_pixel(x, y, FLOOR_TOP if y == floor_top[x] else ROCK_EDGE if pebble else ROCK)
	# ランタンを天井から鎖で吊るす。間と鎖の長さを少しばらつかせる。
	for start in range(0, w, 80):
		var cx := start + 30 + floori(_rand(start, 0, w, 26) * 20)
		var top: int = ceiling[cx] + 4 + floori(_rand(start, 1, w, 26) * 6)
		for y in range(ceiling[cx], top):
			image.set_pixel(cx, y, IRON)
		_lantern(image, cx, top)
	return image


## 鎖の下に吊るしたランタン。周りを網点の灯りでぼんやり照らす。
func _lantern(image: Image, cx: int, top: int) -> void:
	var center := Vector2(cx + 0.5, top + 5.5)
	# 灯りは3段の輪（内ほど濃い）。木や岩の上には重ねない。
	for y in range(top - 8, top + 20):
		for x in range(cx - 12, cx + 13):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(center)
			var a := 0.22 if d < 4.5 else 0.13 if d < 8.0 else 0.06 if d < 11.5 else 0.0
			if a > 0.0 and image.get_pixel(x, y).a == 0.0:
				image.set_pixel(x, y, Color(LAMP[1], a * LAMP_BRIGHTNESS))
	for y in range(top, top + 3):
		image.set_pixel(cx, y, IRON)
	var body := ["IIII", "ILYI", "IYOI", "IOOI", "IIII"]
	for row in body.size():
		for col in 4:
			var c: String = body[row][col]
			var color: Color = {"I": IRON, "Y": LAMP[0], "L": LAMP[0].lightened(0.3), "O": LAMP[1]}[c]
			if c != "I":
				color = color.darkened(1.0 - LAMP_BRIGHTNESS)
			image.set_pixel(cx - 2 + col + 1, top + 3 + row, color)


func _near() -> Image:
	var w: int = WIDTH.near
	var image := Image.create(w, H, false, Image.FORMAT_RGBA8)
	# 天井のふち。
	var lip := []
	for x in w:
		lip.append(1 + roundi(2.0 * _wave(x, 10.0, w, 31)))
	# 鍾乳石。間をばらつかせて並べる。
	var x0 := 0.0
	var i := 0
	var spikes := []
	while x0 < w - 12:
		var width := 5 + floori(_rand(i, 0, 1000, 32) * 8)
		var length := 6 + floori(_rand(i, 1, 1000, 32) * 16)
		spikes.append([x0 + width * 0.5, width, length])
		x0 += width + 10 + _rand(i, 2, 1000, 32) * 40
		i += 1
	for x in w:
		var bottom: int = lip[x]
		for spike in spikes:
			var dx: float = absf(x + 0.5 - spike[0])
			if dx < spike[1] * 0.5:
				var t: float = 1.0 - dx / (spike[1] * 0.5)
				bottom = maxi(bottom, roundi(float(spike[2]) * pow(t, 1.6)))
		for y in bottom:
			image.set_pixel(x, y, NEAR_EDGE if y == bottom - 1 or (x > 0 and y >= _col_bottom(lip, spikes, x - 1)) else NEAR)
	return image


func _col_bottom(lip: Array, spikes: Array, x: int) -> int:
	var bottom: int = lip[x]
	for spike in spikes:
		var dx: float = absf(x + 0.5 - spike[0])
		if dx < spike[1] * 0.5:
			bottom = maxi(bottom, roundi(spike[2] * pow(1.0 - dx / (spike[1] * 0.5), 1.6)))
	return bottom
