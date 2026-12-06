# 0024 カードはNとRの15枚から入れSRとSSRは別のissueにする

- 日付: 2026-12-05
- 状態: 置き換え: 0054（#9 スマホ操作はやらない。ほかは確定のまま）
- 決めた人・場: parsley001（Claude Code との grilling）
- 出典: [#4](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/4)、[共有会話](https://claude.ai/share/8d72f6ec-97d9-4235-8f4a-cc5afcedb992)、[試作](https://claude.ai/artifact/TLMXLhn3uJQqaa6GP3Udey) の CARDS・calcStats

## 決めたこと

- #4 で入れるのは N 9枚と R 6枚の15枚
- SR 8枚は [#16](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/16)、SSR 6枚は [#17](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/17) に分ける
- 取り組む順は #4 カード → #5 ガチャ → #16 SR → #17 SSR → #6 図鑑 → #7 データ初期化 → #8 炎 → #9 スマホ操作 → #10 ドット絵と BGM
- まだ作っていない SR・SSR をガチャでどう扱うかは #5 で決める

## 理由

N と R は能力や数値を変えるだけのカードがほとんどで、演出がほぼ要らない。SR は金ブロックや周りを一度に壊す仕組み、SSR は隕石・ドリル・噴火・復活の演出が要るので、PR を分ける。ガチャを先にすると、灰に使い道ができるのが早い。
