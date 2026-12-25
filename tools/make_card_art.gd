extends SceneTree
## 届いたカードの絵（art_src/cards/。ゲームには読ませない）を、絵の1ドット = 1px に縮めて images/cards/ に書き出す（0061）。
## 枠は 8px、アイコンは 16px が1ドット。各ドットの真ん中の色を取るので、ドットは崩れない。
## アイコンは「NN_レア度_id.png」から id だけの名前にする。
##   godot --headless --path . --script res://tools/make_card_art.gd
##   godot --headless --path . --import

const SOURCE := "res://art_src/cards/"
const OUT := "res://images/cards/"
const FRAME_DOT := 8
const ICON_DOT := 16
## ハンマーだけの絵では使わないアイコン。make_crush_icons.gd がブロックと重ねて書き出す（0136）。
const SKIP := "29_N_crush.png"


func _init() -> void:
	var ok := true
	for rarity in ["N", "R", "SR", "SSR"]:
		ok = _shrink("frames/frame_%s.png" % rarity, "frame_%s.png" % rarity, FRAME_DOT) and ok
	for file in DirAccess.get_files_at(SOURCE + "icons"):
		if file.get_extension() == "png" and file != SKIP:
			ok = _shrink("icons/" + file, "icon_%s.png" % file.get_basename().get_slice("_", 2), ICON_DOT) and ok
	quit(0 if ok else 1)


## ドットの真ん中を拾って縮める。拾った色で元の大きさに戻したときに元と違う画素が多ければ、ドットの区切りがずれている。
func _shrink(from: String, to: String, dot: int) -> bool:
	var image := Image.load_from_file(ProjectSettings.globalize_path(SOURCE + from))
	image.convert(Image.FORMAT_RGBA8)
	var size := image.get_size() / dot
	var small := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			small.set_pixel(x, y, image.get_pixel(x * dot + dot / 2, y * dot + dot / 2))
	var wrong := 0
	for y in image.get_height():
		for x in image.get_width():
			if not image.get_pixel(x, y).is_equal_approx(small.get_pixel(mini(x / dot, size.x - 1), mini(y / dot, size.y - 1))):
				wrong += 1
	var share := float(wrong) / (image.get_width() * image.get_height())
	print("%s -> %s %s  ずれ %.2f%%" % [from, to, size, share * 100.0])
	if dot == FRAME_DOT:
		_expand_window(small)
	small.save_png(ProjectSettings.globalize_path(OUT + to))
	return share < 0.01


## 元の枠から配色・網の帯・レア度の札を引き継ぐ（0173）。
func _expand_window(frame: Image) -> void:
	var img: Image = frame.duplicate()
	var fill := img.get_pixel(5, 6)
	var r := Rect2i()
	for y in range(3, 20):
		for x in range(3, 30):
			if img.get_pixel(x, y).is_equal_approx(fill):
				r = Rect2i(x, y, 1, 1) if r.size == Vector2i.ZERO else r.expand(Vector2i(x, y)).expand(Vector2i(x + 1, y + 1))
	frame.fill_rect(Rect2i(3, 3, 74, 98), img.get_pixel(4, 30))
	frame.blit_rect(img, Rect2i(3, 58, 74, 20), Vector2i(3, 84))
	var inner := img.get_pixel(40, 30)
	var hi := img.get_pixel(14, 20)
	var lo := img.get_pixel(65, 20)
	frame.fill_rect(Rect2i(8, 18, 64, 64), inner)
	for y in 64:
		for x in range(y % 4, 64, 4):
			frame.set_pixel(8 + x, 18 + y, inner.lightened(0.03))
	frame.fill_rect(Rect2i(8, 18, 64, 1), hi)
	frame.fill_rect(Rect2i(8, 18, 1, 64), hi)
	frame.fill_rect(Rect2i(8, 81, 64, 1), lo)
	frame.fill_rect(Rect2i(71, 18, 1, 64), lo)
	frame.blit_rect(img, r, r.position)
