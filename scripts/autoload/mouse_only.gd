extends Node
## ボタン（カードを含む）とスライダーは、キーボードの選択（フォーカス）を取らない（0083）。押すのはマウスだけ。
## 選択を取ると、クリックしたあとの Enter・Space で同じボタンがまた押され、矢印で選択が動いてしまう。
## 画面ごとに付けると新しいボタンで付け忘れるので、木に入る部品をここで見る。数値設定の数字の欄は打つのに要るので残す。


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is BaseButton or node is Slider:
		node.focus_mode = Control.FOCUS_NONE
