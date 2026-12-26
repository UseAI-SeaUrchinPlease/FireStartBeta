# 0036 SRとSSRの演出は試作に近づけ音を足しHUDには状態を出さない

- 日付: 2026-12-06
- 状態: 置き換え: 0066（発動したカードのアイコンを頭の上に足すことだけ）、0075（大きな文字は PHASE n と同じ場所で上書きする、だけ）、0227（次の発動までの溜まりを HUD に出さない部分）。ほかは確定のまま
- 決めた人・場: parsley001（Claude Code との grilling）
- 出典: [#16](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/16)、[#17](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/17)、[試作](https://claude.ai/artifact/TLMXLhn3uJQqaa6GP3Udey) の banner・ring・sfx

## 決めたこと

- 爆裂と大噴火は光の輪と画面の揺れ、ダイヤの雨は小さな輪、氷結は大きな輪。流星は線と着弾予告の輪、ドリル中は範囲を水色の枠で囲み、黄金時代はブロックに金の薄い色を重ねる
- 発動のときに大きな文字と副題を出す（試作の文言）: 「FREEZE／スクロール停止」「DRILL RUSH!／カーソルでなぞって掘りまくれ」「GOLDEN AGE／全ブロックが10℃に！」「METEOR SHOWER」「不死鳥の炎／復活！」。「PHASE n」と同じ場所で、後から出たもので上書きする
- 0018 に足す: 爆発（爆裂・流星・大噴火）・発動（ドリルラッシュ・黄金時代）・復活の音
- コンボの数・氷結の残り・ドリルのゲージ・復活の残りは HUD に出さない

## 理由

試作の手触りに寄せる。HUD は温度と時間に集中させ、カードの状態は発動の瞬間に知らせるだけにする。
