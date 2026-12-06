extends SceneTree
## 届いた灰の絵（art_src/ash.png、480×480、16px が1ドット。ゲームには読ませない）を、
## 1ドット = 1px の 30×30 に縮めて images/ash.png に書き出す（0071）。各ドットの真ん中の色を拾う。
##   godot --headless --path . --script res://tools/make_ash_icon.gd
##   godot --headless --path . --import

const SOURCE := "res://art_src/ash.png"
const OUT := "res://images/ash.png"
const DOT := 16


func _init() -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(SOURCE))
	image.convert(Image.FORMAT_RGBA8)
	var size := image.get_size() / DOT
	var small := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			small.set_pixel(x, y, image.get_pixel(x * DOT + DOT / 2, y * DOT + DOT / 2))
	# 元の大きさに戻して比べ、ドットの区切りがずれていないか確かめる。
	var wrong := 0
	for y in image.get_height():
		for x in image.get_width():
			if not image.get_pixel(x, y).is_equal_approx(small.get_pixel(x / DOT, y / DOT)):
				wrong += 1
	print("make_ash_icon: %s ずれ %d 画素" % [size, wrong])
	small.save_png(ProjectSettings.globalize_path(OUT))
	quit(0 if wrong == 0 else 1)
