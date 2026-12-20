extends SceneTree
## 硬いブロックの仮絵（0138）。石の明るさの範囲を、黒に近い紫から暗い灰色のグラデーションに写す。本物の絵は #230 で差し替える。


func _init() -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path("res://images/stone.png"))
	if image == null:
		quit(1)
		return
	var low := 1.0
	var high := 0.0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0:
				low = minf(low, pixel.get_luminance())
				high = maxf(high, pixel.get_luminance())
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 1.0 / 3.0, 2.0 / 3.0, 1.0])
	gradient.colors = PackedColorArray([Color("0c0812"), Color("231a30"), Color("3b3545"), Color("5e5b66")])
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0:
				var tint := gradient.sample(inverse_lerp(low, high, pixel.get_luminance()))
				tint.a = pixel.a
				image.set_pixel(x, y, tint)
	quit(image.save_png(ProjectSettings.globalize_path("res://images/hard.png")))
