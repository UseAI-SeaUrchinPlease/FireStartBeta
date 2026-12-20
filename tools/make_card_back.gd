extends SceneTree
## #229 の絵が届くまで使う裏面。godot --headless --path . --script res://tools/make_card_back.gd

func _init() -> void:
	var image := Image.load_from_file("res://images/cards/frame_N.png")
	image.convert(Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			# 左上の N の札は右上を反転して消す。
			var pixel := image.get_pixel(79 - x if x < 16 and y < 22 else x, y)
			var ink := Color("100b10").lerp(Color("79452b"), pixel.get_luminance())
			ink.a = pixel.a
			image.set_pixel(x, y, ink)
	var flame := [
		"    r    ",
		"    rr   ",
		"   ror   ",
		"   roor  ",
		" r roor  ",
		" rrooor r",
		"rooooyorr",
		"roooyyoor",
		"rooyyyyor",
		" royyyyr ",
		"  rooor  ",
	]
	var colors := {"r": Color("d44920"), "o": Color("ff922b"), "y": Color("ffe27a")}
	for y in flame.size():
		for x in flame[y].length():
			var dot: String = flame[y][x]
			if dot in colors:
				image.fill_rect(Rect2i(22 + x * 4, 46 + y * 4, 4, 4), colors[dot])
	quit(image.save_png("res://images/cards/back.png"))
