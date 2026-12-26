extends SceneTree
## 30×30 の原画からカード用の絵を作る（0174）。

const DIR := "res://images/cards/"
const OUTLINE := Color("0d0a14")
## 絵ごとに足す模様。木目の向き: v = 縦、h = 横、dd = 左上から右下、du = 左下から右上。
const WOOD := {"crush": "dd", "crushc": "dd", "crushd": "dd", "crushg": "dd", "crushw": "dd", "goldw": "v", "wood": "v", "sand": "h", "log": "v"}
const PITS := ["rock", "copperb", "goldb", "stoneb", "erupt"]
const SPARKLE := ["golden", "alch", "freeze", "goldb"]
const FACETS := ["combo", "erupt", "phoenix", "blast", "freeze", "chain", "golden", "alch", "time", "drill", "rain"]
const METAL := ["bomb", "chain", "drill", "crush", "crushc", "crushd", "crushg", "crushw", "time", "streak", "magnet"]


func _initialize() -> void:
	for file in DirAccess.get_files_at(DIR):
		if not file.begins_with("icon_") or not file.ends_with(".png"):
			continue
		var id := file.trim_prefix("icon_").trim_suffix(".png")
		var src := Image.load_from_file(ProjectSettings.globalize_path(DIR + file))
		if not src or src.get_size() != Vector2i(30, 30) or convert_icon(id, src).save_png(DIR + "icon60_%s.png" % id) != OK:
			push_error(file)
			quit(1)
			return
	quit()


static func convert_icon(id: String, src: Image) -> Image:
	var img := _bevel(_epx(src))
	match id:
		"meteor": _detail_meteor(img)
		"dia": _detail_dia(img)
		"mspd": _detail_mspd(img)
		_: _generic(id, img)
	return _outlined(img)


static func _outlined(src: Image) -> Image:
	var img := Image.create_empty(src.get_width() + 2, src.get_height() + 2, false, Image.FORMAT_RGBA8)
	img.blit_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i.ONE)
	var copy := img.duplicate()
	for y in img.get_height():
		for x in img.get_width():
			if copy.get_pixel(x, y).a > 0.5:
				continue
			for d in N4:
				var p: Vector2i = Vector2i(x, y) + d
				if p.x >= 0 and p.y >= 0 and p.x < img.get_width() and p.y < img.get_height() and copy.get_pixelv(p).a > 0.5:
					img.set_pixel(x, y, OUTLINE)
					break
	return img


static func _epx(src: Image) -> Image:
	var w := src.get_width()
	var h := src.get_height()
	var img := Image.create_empty(w * 2, h * 2, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var p := src.get_pixel(x, y)
			var a := src.get_pixel(x, maxi(y - 1, 0))
			var b := src.get_pixel(mini(x + 1, w - 1), y)
			var c: Color = src.get_pixel(maxi(x - 1, 0), y)
			var d := src.get_pixel(x, mini(y + 1, h - 1))
			img.set_pixel(x * 2, y * 2, a if c == a and c != d and a != b else p)
			img.set_pixel(x * 2 + 1, y * 2, b if a == b and a != c and b != d else p)
			img.set_pixel(x * 2, y * 2 + 1, c if d == c and d != b and c != a else p)
			img.set_pixel(x * 2 + 1, y * 2 + 1, d if b == d and b != a and d != c else p)
	return img


static func _at(img: Image, x: int, y: int) -> Color:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return Color(0, 0, 0, 0)
	return img.get_pixel(x, y)


static func _ink(c: Color) -> bool:
	return c.a >= 0.5 and maxf(c.r, maxf(c.g, c.b)) < 0.16


static func _body(c: Color) -> bool:
	return c.a >= 0.5 and not _ink(c)


const N4 := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


## 左上から光が当たるように、ふちのすぐ内側の 1 ドットを、左上側は明るく、右下側は暗くする。
static func _bevel(src: Image) -> Image:
	var img := src.duplicate()
	for y in src.get_height():
		for x in src.get_width():
			var c: Color = src.get_pixel(x, y)
			if not _body(c):
				continue
			var up: Color = _at(src, x, y - 1)
			var left: Color = _at(src, x - 1, y)
			var down: Color = _at(src, x, y + 1)
			var right: Color = _at(src, x + 1, y)
			if not _body(up) or not _body(left):
				img.set_pixel(x, y, c.lightened(0.22))
			elif not _body(down) or not _body(right):
				img.set_pixel(x, y, c.darkened(0.2))
	return img


static func _hash(x: int, y: int) -> int:
	return absi((x * 73856093) ^ (y * 19349663)) % 997


## 流星: 炎に尾の向き（右上）の明るい筋、岩に小さなくぼみ。
static func _detail_meteor(img: Image) -> void:
	var src := img.duplicate()
	for y in img.get_height():
		for x in img.get_width():
			var c: Color = src.get_pixel(x, y)
			if not _body(c) or not _inside(src, x, y):
				continue
			if c.s > 0.45 and c.v > 0.8:
				if (x + y) % 5 == 0:
					img.set_pixel(x, y, c.lightened(0.25))
			elif c.v < 0.6 and _hash(x, y) % 29 == 0 and _inside(src, x + 1, y + 1) and src.get_pixel(x + 1, y + 1).v < 0.6:
				img.set_pixel(x, y, c.darkened(0.4))
				img.set_pixel(x + 1, y, c.darkened(0.25))
				img.set_pixel(x + 1, y + 1, c.lightened(0.18))


## ダイヤ: 面の境目の明るい側を 1 ドット光らせ、左上にきらめき。
static func _detail_dia(img: Image) -> void:
	var src := img.duplicate()
	var box := _bounds(src)
	for y in img.get_height():
		for x in img.get_width():
			var c: Color = src.get_pixel(x, y)
			if not _body(c) or not _inside(src, x, y):
				continue
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var q: Color = _at(src, x + d.x, y + d.y)
				if _body(q) and absf(c.v - q.v) + absf(c.s - q.s) > 0.12:
					if c.v >= q.v:
						img.set_pixel(x, y, c.lightened(0.35))
					else:
						img.set_pixel(x + d.x, y + d.y, q.lightened(0.35))
	var at := Vector2i(box.position.x + int(box.size.x * 0.3), box.position.y + int(box.size.y * 0.3))
	img.set_pixelv(at, Color.WHITE)
	for k in [1, 2]:
		var tint := Color.WHITE if k == 1 else Color("bfefff")
		for d in N4:
			img.set_pixelv(at + d * k, tint)


## つるはし: 柄に木目（柄の向きの筋）、刃の上のふちにもう 1 段の光。
static func _detail_mspd(img: Image) -> void:
	var src := img.duplicate()
	for y in img.get_height():
		for x in img.get_width():
			var c: Color = src.get_pixel(x, y)
			if not _body(c) or not _inside(src, x, y):
				continue
			var wood: bool = c.h > 0.03 and c.h < 0.13 and c.s > 0.3
			var metal: bool = c.h > 0.42 and c.h < 0.58
			if wood and (x - y) % 4 == 0 and _hash(x, y) % 5 != 0:
				img.set_pixel(x, y, c.darkened(0.14))
			elif metal and not _inside(src, x, y - 2):
				img.set_pixel(x, y, c.lightened(0.3))


## 上下左右がどれも中身（ふちでも透明でもない）。
static func _inside(img: Image, x: int, y: int) -> bool:
	if not _body(_at(img, x, y)):
		return false
	for d in N4:
		if not _body(_at(img, x + d.x, y + d.y)):
			return false
	return true


static func _bounds(img: Image) -> Rect2i:
	var lo := Vector2i(img.get_width(), img.get_height())
	var hi := Vector2i(-1, -1)
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a >= 0.5:
				lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
				hi = Vector2i(maxi(hi.x, x), maxi(hi.y, y))
	return Rect2i(lo, hi - lo + Vector2i.ONE)


static func _along(dir: String, x: int, y: int, step: int) -> bool:
	match dir:
		"v": return x % step == 0
		"h": return y % step == 0
		"dd": return (x - y + 600) % step == 0
	return (x + y) % step == 0


## 試作した3枚の模様を、素材の色ごとの決まりにして、ほかの絵にも付ける。
static func _generic(id: String, img: Image) -> void:
	var src := img.duplicate()
	for y in img.get_height():
		for x in img.get_width():
			var c: Color = src.get_pixel(x, y)
			if not _inside(src, x, y):
				continue
			var wood: bool = c.h > 0.03 and c.h < 0.13 and c.s > 0.3 and c.v < 0.8
			var metal: bool = c.s < 0.35 and c.v > 0.45
			if WOOD.has(id) and wood and _along(WOOD[id], x, y, 4) and _hash(x, y) % 5 != 0:
				img.set_pixel(x, y, c.darkened(0.14))
			elif id in METAL and metal and not _inside(src, x, y - 2):
				img.set_pixel(x, y, c.lightened(0.3))
			elif id in PITS and _hash(x, y) % 29 == 0 and _inside(src, x + 1, y + 1):
				img.set_pixel(x, y, c.darkened(0.35))
				img.set_pixel(x + 1, y, c.darkened(0.2))
				img.set_pixel(x + 1, y + 1, c.lightened(0.15))
			if id in FACETS:
				for d in [Vector2i(1, 0), Vector2i(0, 1)]:
					var q: Color = _at(src, x + d.x, y + d.y)
					if _body(q) and absf(c.v - q.v) + absf(c.s - q.s) > 0.15:
						if c.v >= q.v:
							img.set_pixel(x, y, c.lightened(0.3))
						else:
							img.set_pixel(x + d.x, y + d.y, q.lightened(0.3))
	if id in SPARKLE:
		var box := _bounds(src)
		var at := Vector2i(box.position.x + int(box.size.x * 0.3), box.position.y + int(box.size.y * 0.3))
		if _inside(src, at.x, at.y):
			img.set_pixelv(at, Color.WHITE)
			for d in N4:
				img.set_pixelv(at + d, Color.WHITE)
				img.set_pixelv(at + d * 2, c_tint(src.get_pixelv(at)))


static func c_tint(c: Color) -> Color:
	return c.lightened(0.6)
