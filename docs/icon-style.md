# カードのアイコンを描く

原画は透明な 30×30。絵は 24〜28 ドットに収め、左上から光を当てる。外側に #1a0e0a のふちを1ドット付ける。小さい表示にはこの原画を使う。

## 素材の色（暗い順）

```gdscript
const RAMPS := {
	"stone": ["4f5457", "666d70", "878481", "968f89", "ada197", "beafa2"],
	"wood": ["7a4a36", "a0654c", "ad7156", "c78454", "e09f52", "f2ba6e"],
	"iron": ["1f2430", "2d3444", "3e4759", "55617a", "7b8aa6", "a9b8d0"],
	"fire": ["c2321c", "e8542a", "ff8a2a", "ffb444", "ffd26a", "fff4d0"],
	"leaf": ["3f6e12", "5e9819", "7ab323", "8ec32c", "97cf2f", "bed545"],
}
```

## 新しい1枚を作る

1. `tools/icons/make_icon_<id>.gd` を作り、`extends "res://tools/icon_painter.gd"` と書く。`_initialize()` を上書きし、見本の岩と同じように奥から順に多角形（`_poly`）、楕円（`_ellipse`）、星（`_star`）を置く。素材名を渡すと左上ほど明るい段になる。
2. 最後に `_outline()` を呼び、`img.save_png("res://images/cards/icon_<id>.png")` で保存して終了する。道具を実行し、[カード表](cards.md) のアイコン欄に `make_icon_<id>.gd` と書く。
3. `tools/make_card_icons60.gd` の素材の表に id を足す。木目は WOOD、くぼみは PITS、金属の光は METAL、色の境目の光は FACETS、きらめきは SPARKLE。炎には境目の光を使う。流星群だけは尾に沿う斜めの筋を残す。
4. 同じ道具で EPX 拡大した 60×60 に陰影と模様を付け、外側に #0d0a14 を1ドット足す。元のふちと合わせて3ドットになる。[生成手順](../DEVELOPMENT.md) に沿って取り込み、一覧を作り直す。`docs/cards.png` で届いた絵と並べて利用者に見てもらってから採用する。
