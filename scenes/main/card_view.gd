class_name CardView
extends Button
## カード1枚（0061）: レア度の枠、窓のアイコン、名前と Lv。PRAY の結果と図鑑で使う。
## 届いた絵は tools/make_card_art.gd で1ドット = 1px に縮めたもの。持っていないカードは影絵と「？？？」で伏せる。

## 光が1回カードを横切る秒数（0145）。
const GLOSS_SECONDS := 0.4
const SIZE := Vector2(80, 136)
## 枠の絵の窓の真ん中（1ドット = 1px）。
const WINDOW_CENTER := Vector2(40, 50)
const ICON_SIZE := Vector2(30, 30)
const ICON60_SIZE := Vector2(62, 62)
## 名前と Lv を書く暗い場所。
const TEXT_RECT := Rect2(4, 98, 72, 34)
const HIDDEN_FRAME := Color(0.45, 0.45, 0.45)
## 12px で1行に入る字数。これより長い名前（ダイヤの輝き・ドリルラッシュ）は 10px にする。
const NAME_FIT := 5
## 絵の中の文字の色（Godot の Label の既定の白）。絵の一部なので、テーマの本文の色は当てない（0072）。
const ART_TEXT := Color.WHITE

## 下の暗い場所の文字。テストと PRAY が見る。
var name_label := Label.new()
var level_label := Label.new()
var icon_rect := TextureRect.new()
var plate: Plate
var _gloss: TextureRect
var _shine: Tween


class Plate extends Control:
	var color: Color

	func _draw() -> void:
		# 四隅を落とし、上端の光だけを重ねる。
		draw_rect(Rect2(11, 20, 58, 60), color)
		draw_rect(Rect2(10, 21, 1, 58), color)
		draw_rect(Rect2(69, 21, 1, 58), color)
		draw_rect(Rect2(12, 20, 56, 1), Color(color.lightened(0.4), 0.51))


static func icon60_for(id: String) -> Texture2D:
	return load("res://images/cards/icon60_%s.png" % id)


static func icon_for(id: String) -> Texture2D:
	return load("res://images/cards/icon_%s.png" % id)


func _init() -> void:
	# 押した音と乗った音はカードの音（0099）。
	add_to_group(Audio.CARD_GROUP)


static func frame_for(rarity: String) -> Texture2D:
	return load("res://images/cards/frame_%s.png" % rarity)


## lv が 0 なら伏せる。level_text は Lv の行（空なら「Lv.n」か「MAX」。不死鳥は「×N」）。
func setup(card: Dictionary, lv: int, level_text := "") -> CardView:
	set_meta("id", card.id)
	custom_minimum_size = SIZE
	size = SIZE
	# 枠の絵が見た目なので、テーマの灰の枠と塗りは出さない。ホバーは白い枠（0058）。
	var none := StyleBoxEmpty.new()
	var white := StyleBoxFlat.new()
	white.draw_center = false
	white.border_color = Color.WHITE
	white.set_border_width_all(2)
	for state in ["normal", "pressed", "disabled"]:
		add_theme_stylebox_override(state, none)
	for state in ["hover", "hover_pressed"]:
		add_theme_stylebox_override(state, white)
	var hidden := lv <= 0
	var frame := TextureRect.new()
	frame.texture = frame_for(card.rarity)
	frame.size = SIZE
	if hidden:
		frame.self_modulate = HIDDEN_FRAME
	add_child(frame)
	if not hidden:
		plate = Plate.new()
		plate.color = Color(Pray.RARITY_COLORS[card.rarity], 0.3)
		add_child(plate)
	icon_rect.texture = icon60_for(card.id)
	icon_rect.size = ICON60_SIZE
	icon_rect.position = WINDOW_CENTER - ICON60_SIZE / 2.0
	if hidden:
		icon_rect.self_modulate = Color.BLACK
	add_child(icon_rect)
	name_label.text = Cards.HIDDEN if hidden else card.name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 幅を文字に合わせて広げず、決まった幅の中で真ん中に置く。
	name_label.clip_text = true
	name_label.position = TEXT_RECT.position
	name_label.size = Vector2(TEXT_RECT.size.x, 0)
	name_label.add_theme_font_size_override("font_size", 12 if name_label.text.length() <= NAME_FIT else 10)
	name_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.45) if hidden else ART_TEXT)
	add_child(name_label)
	if level_text == "" and not hidden:
		level_text = Cards.art_level_text(card.id, lv)
	level_label.text = level_text
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	level_label.position = TEXT_RECT.position
	level_label.size = TEXT_RECT.size
	level_label.add_theme_font_size_override("font_size", 12)
	level_label.add_theme_color_override("font_color", Pray.RARITY_COLORS[card.rarity])
	add_child(level_label)
	if not hidden and card.rarity in ["SR", "SSR"]:
		_gloss = TextureRect.new()
		_gloss.texture = frame.texture
		_gloss.size = SIZE
		var shader_material := ShaderMaterial.new()
		shader_material.shader = preload("res://scenes/main/card_gloss.gdshader")
		_gloss.material = shader_material
		_gloss.hide()
		add_child(_gloss)
	for child in get_children():
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return self


## 見つけた SR・SSR だけ、枠の形に沿って光を1回走らせる（0145）。
func shine() -> void:
	if not _gloss or _gloss.visible:
		return
	_gloss.material.set_shader_parameter("progress", 0.0)
	_gloss.show()
	_shine = create_tween()
	_shine.tween_property(_gloss.material, "shader_parameter/progress", 1.0, GLOSS_SECONDS)
	_shine.finished.connect(_gloss.hide)
