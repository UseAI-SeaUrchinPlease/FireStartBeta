extends SceneTree
## 30×30 の原画を描く。単独で走らせると見本の岩を保存する。
const INK := Color("1a0e0a")
const LIGHT := Vector2(-0.6, -0.8)
## 素材の色の段（暗い → 明るい）。届いた絵から拾った色。
const RAMPS := {
	"stone": ["4f5457", "666d70", "878481", "968f89", "ada197", "beafa2"],
	"wood": ["7a4a36", "a0654c", "ad7156", "c78454", "e09f52", "f2ba6e"],
	"iron": ["1f2430", "2d3444", "3e4759", "55617a", "7b8aa6", "a9b8d0"],
	"fire": ["c2321c", "e8542a", "ff8a2a", "ffb444", "ffd26a", "fff4d0"],
	"leaf": ["3f6e12", "5e9819", "7ab323", "8ec32c", "97cf2f", "bed545"],
}

var img := Image.create_empty(30, 30, false, Image.FORMAT_RGBA8)
var owner_of := {}  # 画素 → 何番目の形か（境目の線に使う）
var shape_count := 0


func _initialize() -> void:
	_draw_rock()
	_outline()
	var path := "user://icon_rock.png"
	var error := img.save_png(path)
	if error == OK:
		print("wrote ", ProjectSettings.globalize_path(path))
	quit(error)


func _draw_rock() -> void:
	_poly([Vector2(4, 22), Vector2(6, 11), Vector2(12, 5), Vector2(19, 4), Vector2(25, 10), Vector2(27, 20), Vector2(24, 26), Vector2(8, 27)], "stone")
	_poly([Vector2(12, 6), Vector2(19, 5), Vector2(22, 9), Vector2(15, 12), Vector2(10, 10)], "stone", 1)


func _fill(inside: Callable, center: Vector2, radius: float, ramp_name: String, lift: int) -> void:
	var ramp: Array = RAMPS[ramp_name]
	for y in 30:
		for x in 30:
			var p := Vector2(x + 0.5, y + 0.5)
			if not inside.call(p):
				continue
			var off := (p - center) / maxf(radius, 1.0)
			var lit := off.dot(LIGHT.normalized())  # 左上が +
			var t := 0.45 + 0.45 * lit - 0.25 * maxf(off.length() - 0.6, 0.0)
			var noise := float(absi((x * 73856093) ^ (y * 19349663)) % 100) / 100.0
			if noise < 0.08:
				t += 0.12
			elif noise > 0.92:
				t -= 0.12
			var step := clampi(int(t * ramp.size()) + lift, 0, ramp.size() - 1)
			img.set_pixel(x, y, Color(ramp[step]))
			owner_of[Vector2i(x, y)] = shape_count
	shape_count += 1


func _poly(points: Array, ramp: String, lift := 0) -> void:
	var packed := PackedVector2Array(points)
	var center := Vector2.ZERO
	for p in points:
		center += p
	center /= points.size()
	var radius := 0.0
	for p in points:
		radius = maxf(radius, (p - center).length())
	_fill(func(p: Vector2) -> bool: return Geometry2D.is_point_in_polygon(p, packed), center, radius, ramp, lift)


func _ellipse(center: Vector2, radii: Vector2, ramp: String, lift := 0) -> void:
	_fill(func(p: Vector2) -> bool: return ((p - center) / radii).length_squared() <= 1.0, center, maxf(radii.x, radii.y), ramp, lift)


func _star(center: Vector2, arm: float, ramp: String) -> void:
	_fill(func(p: Vector2) -> bool:
		var d := (p - center).abs()
		return d.x + d.y * 2.5 <= arm or d.y + d.x * 2.5 <= arm, center, arm, ramp, 2)


## 外側に 1 ドットの黒いふち。前の形に重なった後ろの形の画素のうち、前の形と接する画素を一番暗い段に。
func _outline() -> void:
	var src := img.duplicate()
	for y in 30:
		for x in 30:
			var here := Vector2i(x, y)
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = here + d
				var inside := q.x >= 0 and q.y >= 0 and q.x < 30 and q.y < 30
				if src.get_pixelv(here).a < 0.5:
					if inside and src.get_pixelv(q).a >= 0.5:
						img.set_pixelv(here, INK)
						break
				elif inside and owner_of.has(q) and owner_of[q] > owner_of[here]:
					img.set_pixelv(here, src.get_pixelv(here).darkened(0.35))
					break
