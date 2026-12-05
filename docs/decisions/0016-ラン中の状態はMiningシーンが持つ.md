# 0016 ラン中の状態はMiningシーンが持つ

- 日付: 2026-12-05
- 状態: 確定
- 決めた人・場: parsley001（Claude Code との grilling）
- 出典: grilling

## 決めたこと

フェーズ・温度・集めた温度・残り時間・スクロール位置は Mining シーンが持つ。GameState の Autoload は作らない。

## 理由

ラン中の状態を使うのは Mining だけ。ゲームオーバー画面には結果だけを渡せばよい。
