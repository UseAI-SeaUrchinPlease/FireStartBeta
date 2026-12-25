class_name CardTip
extends PanelContainer
## カードの吹き出し（0077・0103・0157）: レア度　名前 LvN（レア度の色）と、その Lv の効果。
## 重ねた所の右に出し、画面の右からはみ出すなら左に出す。上下にもはみ出さない。
## 一時停止の能力・図鑑のタイル・ゲームオーバーのデッキ・PRAY の結果の窓で使う。

## 効果の文の幅（px）と、重ねた所との間（px）。
const WIDTH := 200.0
const GAP := 4.0
## 説明文の中に出すカードのアイコンの大きさ（px）。
const ICON_SIZE := 14

var _name := Label.new()
var _effect := RichTextLabel.new()


func _init() -> void:
	theme_type_variation = &"Dialog"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 1
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_name)
	_effect.theme_type_variation = &"NoteRich"
	_effect.bbcode_enabled = true
	_effect.fit_content = true
	_effect.scroll_active = false
	_effect.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_effect.custom_minimum_size = Vector2(WIDTH, 0)
	_effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_effect)
	hide()


## id のカードの lv の吹き出しを、画面の上の rect（global）の横に出す。
func show_card(id: String, lv: int, rect: Rect2) -> void:
	var card := Cards.find(id)
	_name.text = "%s　%s %s" % [card.rarity, card.name, Cards.level_text(id, lv)]
	_name.add_theme_color_override("font_color", Pray.RARITY_COLORS[card.rarity])
	_effect.text = Cards.rich_text(Cards.describe(id, lv), ICON_SIZE)
	reset_size()
	show()
	var screen := get_viewport_rect().size
	var at := Vector2(rect.end.x + GAP, rect.position.y)
	if at.x + size.x > screen.x:
		at.x = rect.position.x - GAP - size.x
	var panel := get_theme_stylebox("panel") as StyleBoxTexture
	at.y = clampf(at.y, 0.0, screen.y - size.y - panel.expand_margin_bottom)
	global_position = at
