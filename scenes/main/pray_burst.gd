class_name PrayBurst
extends Control
## PRAY で SR・SSR が出たときの光（0063）。カードの真ん中に置く。
## GLOW は SSR の前ぶれ（めくる前に脈打つ光）、BURST は出た瞬間に広がる輪（SSR は内側の光線が回る）。
## progress（0〜1）を Tween で進め、1 で消える。

enum Mode { GLOW, BURST }

const SSR_RAYS := 12
const SR_AURA_RAYS := 8
const SR_BURST_RAYS := 6
const SSR_AURA_LENGTH := 120.0
const SR_AURA_LENGTH := 100.0
const INNER_LENGTH := 80.0
const SSR_BURST_LENGTHS := Vector2(150, 95)
const SR_BURST_LENGTHS := Vector2(100, 60)
const BREATH_AMOUNT := 0.12
const BREATH_SPEED := 4.0
const CARD_DOT := 1.0
const PIXEL_SHADER := preload("res://scenes/main/pray_glow.gdshader")

var mode := Mode.BURST
var color := Color.WHITE
var rarity := ""
var progress := 0.0:
	set(value):
		progress = value
		queue_redraw()


func setup(new_mode: Mode, new_color: Color, of: String) -> PrayBurst:
	mode = new_mode
	color = new_color
	rarity = of
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	return self


func _draw() -> void:
	if mode == Mode.GLOW:
		_draw_presign()
	elif rarity in ["SR", "SSR"]:
		_draw_burst()


static func _rand(k: int) -> float:
	return fposmod(sin(k * 12.9898) * 43758.5453, 1.0)


## ci の上に、center を真ん中にした一辺 extent×2 の四角を描き、layers（シェーダーの uniform）で光の形を決める。dot はローカル座標での1ドット。
static func draw_pixel(ci: CanvasItem, center: Vector2, extent: float, dot: float, color: Color, strength: float, layers: Dictionary) -> void:
	if strength <= 0.0:
		return
	if not ci.material is ShaderMaterial:
		var made := ShaderMaterial.new()
		made.shader = PIXEL_SHADER
		ci.material = made
	var values := {
		center = center, dot_size = dot, tint = color, strength = strength,
		disks = PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]),
		rays = Vector4.ZERO, ray_style = Vector4.ZERO, inner = Vector4.ZERO, inner_style = Vector4.ZERO,
		rings = PackedVector4Array([Vector4.ZERO, Vector4.ZERO]), cap = 1000000.0, sparks = PackedVector4Array(),
	}
	values.merge(layers, true)
	var sparks: PackedVector4Array = values.sparks
	sparks.resize(16)
	values.sparks = sparks
	var material: ShaderMaterial = ci.material
	for key: String in values:
		material.set_shader_parameter(key, values[key])
	ci.draw_rect(Rect2(center - Vector2.ONE * extent, Vector2.ONE * extent * 2.0), Color.WHITE)


static func _breathe(t: float) -> float:
	return 1.0 + BREATH_AMOUNT * sin(t * BREATH_SPEED)


## 粒（十字）を uniform の形にする。size はローカル座標の大きさ、腕は 0〜2 ドット。
static func _spark(pos: Vector2, size: float, dot: float) -> Vector4:
	return Vector4(pos.x, pos.y, clampf(roundf(size / dot * 0.7), 0.0, 2.0), 1.0 if size >= 1.0 else 0.0)


## 大写しの後ろの光（ドット絵）。1ドット = 2px（大写しのカードのドット）。cap は真ん中から説明の文の左端までの距離。
static func draw_aura(ci: CanvasItem, center: Vector2, of: String, color: Color, strength: float, t: float, cap: float) -> void:
	const DOT := 2.0
	# [半径, 濃さ, 落ち方]。N・R はカードの外に見える幅が狭いので、ゆるく落として縁まで残す。
	var glow: Array = {N = [110.0, 0.9, 0.5], R = [125.0, 1.0, 0.55], SR = [145.0, 0.75, 0.8], SSR = [165.0, 0.85, 0.8]}[of]
	var ssr := of == "SSR"
	var layers := {cap = cap, disks = PackedVector3Array([Vector3(glow[0], glow[1], glow[2]), Vector3(112.0, 0.35 if ssr else 0.0, 1.0), Vector3.ZERO])}
	if of in ["SR", "SSR"]:
		var n := SSR_RAYS if ssr else SR_AURA_RAYS
		var length := (SSR_AURA_LENGTH if ssr else SR_AURA_LENGTH) * _breathe(t)
		layers.rays = Vector4(n, 70 + length, 70 + length * 0.5, 70)
		layers.ray_style = Vector4(16.0 if ssr else 14.0, 0.7 if ssr else 0.6, 0, 0)
		var sparks := PackedVector4Array()
		const LIFE := 0.5
		var count := 7 if ssr else 3
		for k in count:
			var shifted := t + k * LIFE / count + _rand(k) * 0.2
			var cycle := floori(shifted / LIFE)
			var phase := fposmod(shifted, LIFE) / LIFE
			var seed := k * 97 + cycle * 31
			var pos := Vector2.from_angle(_rand(seed) * TAU) * (lerpf(100.0, 230.0, _rand(seed + 1)) + phase * 12.0)
			# 説明の文の下に出る粒は、左右を入れ替えてカードの左へ出す。
			if pos.x > cap - 8.0:
				pos.x = -pos.x
			sparks.append(_spark(pos, (6.0 if ssr else 5.0) * sin(PI * phase) * (0.6 + 0.4 * _rand(seed + 2)), DOT))
		layers.sparks = sparks
	if ssr:
		layers.inner = Vector4(SSR_RAYS, 60 + INNER_LENGTH * _breathe(t + 0.4), 60, 6)
		layers.inner_style = Vector4(0, 0.55, PI / SSR_RAYS, 0)
		var phase := fposmod(t / 1.2, 1.0)
		layers.rings = PackedVector4Array([Vector4(lerpf(90.0, 220.0, ease(phase, 0.5)), 1.0, (1.0 - phase) * 0.8, 0), Vector4.ZERO])
	draw_pixel(ci, center, 240.0, DOT, color, strength, layers)


## 出た瞬間の光（ドット絵）: 段取り（閃光 → 本体 → 余韻 → 収束）。ローカル座標の 1 がカードの1ドット。
func _draw_burst() -> void:
	var ssr := rarity == "SSR"
	var flash := 1.0 - clampf(progress / 0.15, 0.0, 1.0)
	var body := ease(clampf(progress / 0.55, 0.0, 1.0), 0.3)
	var fade := 1.0 - clampf((progress - 0.55) / 0.45, 0.0, 1.0)
	var late := ease(clampf((progress - 0.12) / 0.55, 0.0, 1.0), 0.3)
	var lengths := SSR_BURST_LENGTHS if ssr else SR_BURST_LENGTHS
	var layers := {
		disks = PackedVector3Array([Vector3(70.0 * (0.6 + 0.4 * body), 0.6 * fade, 0.8), Vector3(lerpf(30.0, 80.0, 1.0 - flash), 1.2 * flash, 0.6), Vector3.ZERO]),
		rays = Vector4(SSR_RAYS if ssr else SR_BURST_RAYS, 26.0 + lengths.x * body, 26.0 + lengths.y * body, 26.0),
		ray_style = Vector4(12.0 if ssr else 9.0, fade, 0, 0),
		rings = PackedVector4Array([
			Vector4(lerpf(24.0, 110.0, body), 1.0 + 3.0 * (1.0 - body), 0.9 * fade, 0),
			Vector4(lerpf(16.0, 80.0, late), 1.0 + 2.0 * (1.0 - late), 0.8 * fade if ssr and progress > 0.12 else 0.0, 0),
		]),
	}
	if ssr:
		layers.inner = Vector4(SSR_RAYS, 22.0 + lengths.x * 0.6 * body, 22, 4)
		layers.inner_style = Vector4(4, 0.75 * fade, PI / SSR_RAYS - progress * 0.6, 0)
	var sparks := PackedVector4Array()
	for k in 8 if ssr else 3:
		var dir := Vector2.from_angle(_rand(k * 7 + 3) * TAU)
		var dist := lerpf(20.0, 120.0 if ssr else 90.0, body) * (0.6 + 0.4 * _rand(k * 7 + 4))
		sparks.append(_spark(dir * dist, 5.0 * (1.0 - progress) * (0.6 + 0.4 * _rand(k)), CARD_DOT))
	layers.sparks = sparks
	draw_pixel(self, Vector2.ZERO, 200.0, CARD_DOT, color, 1.0, layers)


## SSR の前ぶれ（ドット絵）: 脈打つ段つきの丸い光に、外から粒が吸い込まれる。
func _draw_presign() -> void:
	var pulse := 0.5 + 0.5 * sin(progress * TAU * 2.0 - PI / 2.0)
	var sparks := PackedVector4Array()
	for k in 5:
		var phase := fposmod(progress * 1.6 + float(k) / 5, 1.0)
		var dir := Vector2.from_angle(_rand(k * 5 + 1) * TAU + floorf(progress * 1.6 + float(k) / 5))
		sparks.append(_spark(dir * lerpf(80.0, 8.0, ease(phase, 2.0)), 4.5 * sin(PI * phase), CARD_DOT))
	draw_pixel(self, Vector2.ZERO, 100.0, CARD_DOT, color, 1.0, {
		disks = PackedVector3Array([Vector3(70.0, 0.4, 1.0), Vector3(40.0 + 20.0 * pulse, 0.25 + 0.45 * pulse * progress, 0.7), Vector3(14.0 + 10.0 * pulse * progress, 0.6 + 0.4 * pulse * progress, 0.5)]),
		sparks = sparks,
	})
