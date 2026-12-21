class_name AshCount
extends PanelContainer
## 灰の数（0071）: 灰の絵＋明るい色の数。持っている灰は暗い角丸の枠に入れ、値段や得た灰は枠なしで出す。
## 増え減りしたら、前の数から新しい数へ数え、絵が小さく弾む。タイトル・PRAY・ゲームオーバーで同じ部品を使う。

const ICON := preload("res://images/ash.png")
const COUNT_SECONDS := 0.4
const BOUNCE := Vector2(1.25, 1.25)

var value := 0
var icon_rect := TextureRect.new()
var number := Label.new()
var _tween: Tween


## framed なら持っている灰の枠に入れる。prefix は絵の前に置く文字（得た灰の「+」）。
func setup(start: int, framed := false, prefix := "", font_size := 16, icon_size := 30) -> AshCount:
	var style: StyleBox = StyleBoxEmpty.new()
	if framed:
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0, 0, 0, 0.5)
		box.set_corner_radius_all(4)
		box.content_margin_left = 4
		box.content_margin_right = 8
		style = box
	add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	add_child(row)
	if prefix != "":
		var plus := Label.new()
		plus.text = prefix
		plus.theme_type_variation = &"Number"
		plus.add_theme_font_size_override("font_size", font_size)
		plus.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(plus)
	# 箱は並べ直すたびに子の scale を 1 に戻すので、弾ませる絵はただの Control に入れる。
	var holder := Control.new()
	holder.custom_minimum_size = Vector2.ONE * icon_size
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_rect.texture = ICON
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.size = holder.custom_minimum_size
	icon_rect.pivot_offset = icon_rect.size / 2.0
	if icon_size < 30:
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	holder.add_child(icon_rect)
	row.add_child(holder)
	number.theme_type_variation = &"Number"
	number.add_theme_font_size_override("font_size", font_size)
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.size_flags_vertical = Control.SIZE_FILL
	row.add_child(number)
	for child in [row, holder, icon_rect, number]:
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_value(start)
	return self


## すぐ変える（数えない）。
func show_value(new_value: int) -> void:
	if _tween:
		_tween.kill()
	value = new_value
	number.text = str(value)


## 今の数から new_value へ数え、絵を弾ませる。
func count_to(new_value: int) -> void:
	if new_value == value:
		return
	if _tween:
		_tween.kill()
	var from := value
	value = new_value
	_tween = create_tween()
	_tween.tween_method(func(shown: float) -> void: number.text = str(roundi(shown)), float(from), float(new_value), COUNT_SECONDS)
	icon_rect.scale = BOUNCE
	_tween.parallel().tween_property(icon_rect, "scale", Vector2.ONE, COUNT_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
