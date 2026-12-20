class_name SkillPopups
extends Node2D
## カードが発動したら、キャラの頭の上にそのカードのアイコン（角に LvN）を出し、少し上がって消す（0066）。
## 違うカードが続いたら上へ積む。同じカードのアイコンがまだ出ている間にまた起きたら、新しく出さず「×N」にまとめる。
## 時間は Mining が step でゲームの時間を渡す（一時停止中は止まる）。

const SECONDS := 1.0
const SIZE := 30.0
const GAP := 4.0
const RISE := 12.0
## 消え始める割合（これより後で薄くなる）。
const FADE_FROM := 0.7

## 出ているアイコン（カードの id → ノード）。足した順に下から積む。
var shown: Dictionary[String, Node2D] = {}


func popup(id: String, level: int) -> void:
	var icon: Node2D = shown.get(id)
	if icon:
		var count: int = icon.get_meta("count") + 1
		icon.set_meta("count", count)
		icon.set_meta("age", 0.0)
		(icon.get_node("Count") as Label).text = "×%d" % count
		return
	icon = Node2D.new()
	icon.set_meta("count", 1)
	icon.set_meta("age", 0.0)
	var sprite := Sprite2D.new()
	sprite.texture = CardView.icon_for(id)
	icon.add_child(sprite)
	# 不死鳥は残りの回数を持つが、「×N」はまとめた数と紛らわしいので出さない（0120）。
	icon.add_child(_label("Level", "" if id == "phoenix" else "Lv%d" % level, Vector2(-2, 4)))
	icon.add_child(_label("Count", "", Vector2(SIZE / 2.0, -8)))
	add_child(icon)
	shown[id] = icon
	_place()


func step(delta: float) -> void:
	for id in shown.keys():
		var icon := shown[id]
		var age: float = icon.get_meta("age") + delta
		icon.set_meta("age", age)
		if age >= SECONDS:
			shown.erase(id)
			icon.queue_free()
	_place()


## 下から順に積み、年をとるほど少し上がって薄くなる。
func _place() -> void:
	var index := 0
	for id in shown:
		var icon := shown[id]
		var t: float = icon.get_meta("age") / SECONDS
		icon.position = Vector2(0, -index * (SIZE + GAP) - RISE * t)
		icon.modulate.a = 1.0 if t < FADE_FROM else (1.0 - t) / (1.0 - FADE_FROM)
		index += 1


func _label(node_name: String, text: String, at: Vector2) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.position = at
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", CardView.ART_TEXT)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 3)
	return label
