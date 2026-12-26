class_name Backdrop
extends Node2D
## ラン画面の上と盤面の後ろに流す坑道の景色（#128、#264）。
## 上の3枚の層を scroll_x に合わせて、遠い層ほどゆっくり横へ流す（盤面の速さに掛ける倍率）。
## scroll_x が止まれば（氷結・一時停止・着火前）景色の横の動きも止まる。絵は tools/make_run_background.gd で作る。
## 焚き火の後ろの岩壁は、焚き火の灯りでほのかに照らす（流さない）。

const LAYERS: Array[Dictionary] = [
	{"texture": preload("res://images/run_bg_far.png"), "rate": 0.2},
	{"texture": preload("res://images/run_bg_mid.png"), "rate": 0.5},
	{"texture": preload("res://images/run_bg_near.png"), "rate": 0.8},
	{"texture": preload("res://images/run_bg_board.png"), "rate": 1.0},
]
const BOARD_BRIGHTNESS := 0.8
## フェーズごとの岩壁と結晶の色の倍率（#293）。最後の色はそれ以降も使う。
const PHASE_TINTS: Array[Color] = [
	Color.WHITE,
	Color(0.65, 0.85, 1.0),
	Color(0.45, 0.9, 0.65),
	Color(0.75, 0.5, 0.6),
]
## 焚き火の灯りの真ん中（y）と、輪ごとの半径（px）と濃さ。輪はブロックの素材と同じ 4px の点でかくかくさせる。
const GLOW_Y := 112.0
const GLOW_RINGS: Array[Vector2] = [Vector2(36, 0.16), Vector2(60, 0.1), Vector2(88, 0.05)]
const GLOW_COLOR := Color("ff9a3c")
const DOT := 4

var _sprites: Array[Sprite2D] = []
var _glow := Sprite2D.new()


func _init() -> void:
	for layer in LAYERS:
		var sprite := Sprite2D.new()
		sprite.texture = layer.texture
		sprite.centered = false
		sprite.region_enabled = true
		sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		add_child(sprite)
		_sprites.append(sprite)
	_sprites[-1].position.y = _sprites[0].texture.get_height()
	set_phase(1)
	# 灯りは奥の岩壁の上、床と天井の岩より奥に置く。
	_glow.texture = _glow_texture()
	_glow.scale = Vector2(DOT, DOT)
	add_child(_glow)
	move_child(_glow, 1)


## 岩壁2枚だけの色を切り替える。ランタンや焚き火の灯り、絵の横の位置はそのまま。
func set_phase(phase: int) -> void:
	var tint := PHASE_TINTS[clampi(phase - 1, 0, PHASE_TINTS.size() - 1)]
	_sprites[0].modulate = tint
	_sprites[-1].modulate = Color(tint.r * BOARD_BRIGHTNESS, tint.g * BOARD_BRIGHTNESS, tint.b * BOARD_BRIGHTNESS)


## 盤面と同じく、左端が scroll_x の画面を view_width 分だけ埋める。焚き火（画面の横の真ん中）の後ろに灯りを置く。
func scroll_to(scroll_x: float, view_width: float) -> void:
	for i in _sprites.size():
		var width := float(_sprites[i].texture.get_width())
		_sprites[i].region_rect = Rect2(roundf(fposmod(scroll_x * LAYERS[i].rate, width)), 0, view_width, _sprites[i].texture.get_height())
	_glow.position = Vector2(roundf(view_width / 2.0 / DOT) * DOT, GLOW_Y)


static func _glow_texture() -> ImageTexture:
	var radius := ceili(GLOW_RINGS[-1].x / DOT)
	var image := Image.create(radius * 2, radius * 2, false, Image.FORMAT_RGBA8)
	for y in radius * 2:
		for x in radius * 2:
			var d := Vector2(x + 0.5 - radius, y + 0.5 - radius).length() * DOT
			for ring in GLOW_RINGS:
				if d < ring.x:
					image.set_pixel(x, y, Color(GLOW_COLOR, ring.y))
					break
	return ImageTexture.create_from_image(image)
