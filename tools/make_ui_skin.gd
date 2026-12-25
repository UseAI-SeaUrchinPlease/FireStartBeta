extends SceneTree
## 共通テーマの9スライス画像を書き出す。
const CLEAR := Color(0, 0, 0, 0)


func _img(w: int, h: int) -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(CLEAR)
	return img


## 上・左右・下で色の違う縁の板。角は1px欠く（ドット絵の丸角）。
func _plate(img: Image, r: Rect2i, bw: int, top: Color, side: Color, bottom: Color, fill: Color) -> void:
	img.fill_rect(r, fill)
	img.fill_rect(Rect2i(r.position.x, r.position.y, bw, r.size.y), side)
	img.fill_rect(Rect2i(r.end.x - bw, r.position.y, bw, r.size.y), side)
	img.fill_rect(Rect2i(r.position.x, r.position.y, r.size.x, bw), top)
	img.fill_rect(Rect2i(r.position.x, r.end.y - bw, r.size.x, bw), bottom)
	_notch(img, r)


func _notch(img: Image, r: Rect2i) -> void:
	for p in [r.position, Vector2i(r.end.x - 1, r.position.y), Vector2i(r.position.x, r.end.y - 1), r.end - Vector2i.ONE]:
		img.set_pixelv(p, CLEAR)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://images/ui")
	# ボタン: 面 12px の下に 2px の側面（厚み）と 1px の影。押すと面が 2px 沈んで側面が隠れる。
	var shadow := Color(0, 0, 0, 0.5)
	var face := Rect2i(0, 0, 12, 12)
	var n := _img(12, 15)
	_raised(n, Color("eee8f6"), Color("b8b0c0"), Color("5e5868"), Color(0.2, 0.2, 0.2, 0.85), Color("3c3644"), shadow)
	var h := _img(12, 15)
	_raised(h, Color("ffffff"), Color("f0ecf4"), Color("8a8296"), Color(0.36, 0.34, 0.38, 0.9), Color("5a5266"), shadow)
	var p := _img(12, 15)
	_plate(p, Rect2i(0, 2, 12, 12), 2, Color("5e5868"), Color("d8d2e0"), Color("ffffff"), Color(0, 0, 0, 0.7))
	var d := _img(12, 15)
	_plate(d, face, 2, Color(0.42, 0.39, 0.44, 0.4), Color(0.42, 0.39, 0.44, 0.4), Color(0.42, 0.39, 0.44, 0.4), Color(0.1, 0.1, 0.1, 0.3))
	# 窓の板: 暗い紫・オレンジの縁。上の縁を明るく下を暗く、内側に1pxの段、真下に 4px の影。
	var w := _img(16, 20)
	w.fill_rect(Rect2i(0, 4, 16, 16), Color(0, 0, 0, 0.6))
	_notch(w, Rect2i(0, 4, 16, 16))
	_plate(w, Rect2i(0, 0, 16, 16), 2, Color("ffbe8a"), Color("ff8a3d"), Color("a8481a"), Color("1b1620"))
	w.fill_rect(Rect2i(2, 2, 12, 1), Color("2e2638"))
	w.fill_rect(Rect2i(2, 13, 12, 1), Color("0e0b12"))
	# キーキャップ: 1px の黒い輪郭、上1px の明かり、下2px のキーの側面。ボタンより小さく暗い。
	var img := _img(8, 11)
	var r := Rect2i(0, 0, 8, 11)
	img.fill_rect(r, Color("0e0b12"))
	img.fill_rect(r.grow(-1), Color("3e3946"))
	img.fill_rect(Rect2i(1, 1, 6, 1), Color("6a6476"))
	img.fill_rect(Rect2i(1, 8, 6, 2), Color("201c26"))
	_notch(img, r)
	var images := {"normal": n, "hover": h, "pressed": p, "disabled": d, "dialog": w, "key_chip": img}
	for name in images:
		if images[name].save_png("res://images/ui/%s.png" % name) != OK:
			push_error(name)
			quit(1)
			return
	quit()


func _raised(img: Image, top: Color, side: Color, bottom: Color, fill: Color, thick: Color, shadow: Color) -> void:
	img.fill_rect(Rect2i(0, 3, 12, 12), shadow)
	_notch(img, Rect2i(0, 3, 12, 12))
	img.fill_rect(Rect2i(0, 2, 12, 12), thick)
	_notch(img, Rect2i(0, 2, 12, 12))
	_plate(img, Rect2i(0, 0, 12, 12), 2, top, side, bottom, fill)
