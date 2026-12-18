class_name TuningBand
extends CanvasLayer
## 初期値と違う数値で遊んでいる間と、数値設定でデッキを直したランの間、画面の上端に出す赤い帯（0059、0111）。タイトルとラン（一時停止を含む）に置く。
## 数値設定の画面より下、一時停止の暗幕より上に重ねる。

## 帯が出たり消えたりした。タイトルと HUD はこれで上の文字を帯の下へずらす。
signal toggled(shown: bool)

const LAYER := 10
const HEIGHT := 20.0
const COLOR := Color("c8202c")

var shown := false
## 数値設定でデッキを直したラン（0111）。ランの間ずっと帯を出す。
var picked := false
var _label: Label


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bar := ColorRect.new()
	bar.color = COLOR
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_right = 1.0
	bar.offset_bottom = HEIGHT
	add_child(bar)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 12)
	bar.add_child(_label)
	visible = false


## 違う値の数は 20 あまりの比べなので、毎フレーム数える。
func _process(_delta: float) -> void:
	refresh()


func refresh() -> void:
	var count := Tuning.changed_keys().size() if not Tuning.defaults.is_empty() else 0
	var parts: Array[String] = []
	if count > 0:
		parts.append("数値を変更中（初期値と違う: %d個）" % count)
	if picked:
		parts.append("カードを選んだラン")
	_label.text = "・".join(parts)
	if (count > 0 or picked) != shown:
		shown = count > 0 or picked
		visible = shown
		toggled.emit(shown)
