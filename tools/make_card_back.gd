extends SceneTree
## カードの裏（0142）。焦げ茶の地にひし形の格子、銅の二重の縁、真ん中の輪の中に炎を描く。
## 形（角の欠け）は N の枠の透明な所に合わせ、表と同じ 80×136 ドットにする。
##   godot --headless --path . --script res://tools/make_card_back.gd
##   godot --headless --path . --import

const FLAME := [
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
const FLAME_COLORS := {"r": Color("d44920"), "o": Color("ff922b"), "y": Color("ffe27a")}
const FLAME_DOT := 3
const GROUND := Color("1c100c")
const LATTICE := Color("26150f")
const LATTICE_STEP := 8
const COPPER := Color("79452b")
const GILT := Color("c8873a")
const RING_FILL := Color("140a07")
const RING_RADIUS := 20
const CENTER := Vector2(39.5, 67.5)


func _init() -> void:
	var shape := Image.load_from_file(ProjectSettings.globalize_path("res://images/cards/frame_N.png"))
	if shape == null:
		quit(1)
		return
	shape.convert(Image.FORMAT_RGBA8)
	var size := shape.get_size()
	var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			if shape.get_pixel(x, y).a > 0:
				image.set_pixel(x, y, _ground(x, y, size))
	for corner in [Vector2i(8, 8), Vector2i(size.x - 9, 8), Vector2i(8, size.y - 9), Vector2i(size.x - 9, size.y - 9)]:
		for offset in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			image.set_pixelv(corner + offset, GILT)
	var flame_size := Vector2i(FLAME[0].length(), FLAME.size()) * FLAME_DOT
	var flame_at := Vector2i(CENTER.round()) - flame_size / 2
	for y in FLAME.size():
		for x in FLAME[y].length():
			var dot: String = FLAME[y][x]
			if dot in FLAME_COLORS:
				image.fill_rect(Rect2i(flame_at + Vector2i(x, y) * FLAME_DOT, Vector2i.ONE * FLAME_DOT), FLAME_COLORS[dot])
	quit(image.save_png(ProjectSettings.globalize_path("res://images/cards/back.png")))


## 縁・輪・格子・地のどれかの色。縁は外の 2px と、1px あけた細い線。
func _ground(x: int, y: int, size: Vector2i) -> Color:
	var color := LATTICE if posmod(x + y, LATTICE_STEP) == 0 or posmod(x - y, LATTICE_STEP) == 0 else GROUND
	var edge := mini(mini(x, size.x - 1 - x), mini(y, size.y - 1 - y))
	if edge < 2:
		return COPPER
	if edge == 4:
		return GILT
	if edge == 3 or edge == 5:
		return color.darkened(0.4)
	var distance := Vector2(x, y).distance_to(CENTER)
	if distance <= RING_RADIUS - 2:
		return RING_FILL
	if distance <= RING_RADIUS - 1 or distance > RING_RADIUS + 0.5 and distance <= RING_RADIUS + 1.5:
		return COPPER
	if distance <= RING_RADIUS + 0.5:
		return GILT
	return color
