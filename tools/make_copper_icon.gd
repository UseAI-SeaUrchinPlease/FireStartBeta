extends SceneTree
## 銅・金の目利きの絵が届くまで、石の目利きの濃淡を盤面の銅・金の色に置き換える（0131、0146）。
##   godot --headless --path . --script res://tools/make_copper_icon.gd
##   godot --headless --path . --import

const STONE := "res://images/cards/icon_stoneb.png"


func _init() -> void:
	for mineral in ["copper", "gold"]:
		if not _recolor("res://images/%s.png" % mineral, "res://images/cards/icon_%sb.png" % mineral):
			quit(1)
			return
	quit(0)


func _recolor(source: String, output: String) -> bool:
	var stone := Image.new()
	var block := Image.new()
	if stone.load(ProjectSettings.globalize_path(STONE)) != OK:
		push_error("読み込めません: " + STONE)
		return false
	if block.load(ProjectSettings.globalize_path(source)) != OK:
		push_error("読み込めません: " + source)
		return false

	var palette := _colors(block)
	var shades := _colors(stone)
	var gradient := Gradient.new()
	var offsets := PackedFloat32Array()
	for color in palette:
		offsets.append(_position(color, palette))
	gradient.offsets = offsets
	gradient.colors = PackedColorArray(palette)
	for y in stone.get_height():
		for x in stone.get_width():
			var pixel := stone.get_pixel(x, y)
			if pixel.a > 0:
				var tint := gradient.sample(_position(pixel, shades))
				tint.a = pixel.a
				stone.set_pixel(x, y, tint)
	if stone.save_png(ProjectSettings.globalize_path(output)) != OK:
		push_error("書き出せません: " + output)
		return false
	return true


func _colors(image: Image) -> Array[Color]:
	var colors: Array[Color] = []
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0 and not colors.has(pixel):
				colors.append(pixel)
	colors.sort_custom(func(a: Color, b: Color) -> bool: return _brightness(a) < _brightness(b))
	return colors


func _position(color: Color, colors: Array[Color]) -> float:
	return inverse_lerp(_brightness(colors.front()), _brightness(colors.back()), _brightness(color))


func _brightness(color: Color) -> float:
	return 0.299 * color.r + 0.587 * color.g + 0.114 * color.b
