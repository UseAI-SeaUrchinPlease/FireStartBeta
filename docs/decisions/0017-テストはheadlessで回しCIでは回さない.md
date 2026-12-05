# 0017 テストはheadlessで回しCIでは回さない

- 日付: 2026-12-05
- 状態: 確定
- 決めた人・場: parsley001（Claude Code との grilling）
- 出典: [共有会話](https://claude.ai/share/8d72f6ec-97d9-4235-8f4a-cc5afcedb992)、FireStartAlpha の README と決定 0069

## 決めたこと

- テストは headless で回す（SceneTree のものは --script、Autoload に頼るものは .tscn、終了コードで合否）
- 式（目標温度・スクロール・灰）、seed を渡した列の生成、シーンを動かしてのフェーズクリアとゲームオーバーを確かめる
- 数値はテストの中で固定値を差し込み、仮決めの数値を直してもテストが壊れないようにする
- CI では回さない

## 理由

Alpha と同じ形にする。CI でエンジンを起動するテストは、まだ割に合わない。
