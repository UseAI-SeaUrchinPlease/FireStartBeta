extends SceneTree
## 火種の仮絵（0132）。石の明るさの範囲を赤から橙のグラデーションに写す。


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
	gradient.colors = PackedColorArray([Color("5a1408"), Color("c8321a"), Color("ff8a2a"), Color("ffd27a")])
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0:
				var tint := gradient.sample(inverse_lerp(low, high, pixel.get_luminance()))
				tint.a = pixel.a
				image.set_pixel(x, y, tint)
	quit(image.save_png(ProjectSettings.globalize_path("res://images/ember.png")))
