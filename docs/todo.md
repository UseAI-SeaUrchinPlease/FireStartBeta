# TODO: 仮決めと未決

決まったら行を消し、関係する [決定の記録](decisions/) の状態を「確定」にする（新しく決まったものは記録を足す）。

## 仮決め（あとで見直す）

| 内容 | 値 | 見直すきっかけ | 記録 |
|---|---|---|---|
| フェーズの長さ | 30秒 | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md) |
| 温度の始まり | 各フェーズの始めに 0（試作は 2） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md) |
| 目標に届いたとき | 制限時間を待たずにすぐ次のフェーズ | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md) |
| 目標温度 | 100 + 25(n−1) + (n−1)(n−2) | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md) |
| スクロール速度 | 24px/s ×(1 + 0.12(n−1))、上限なし（試作の 36px/s を 640 幅に合わせた）。カード「追い風」の倍率が掛かる | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md) |
| 掘る時間 | 木 0.3秒、石 0.6秒、ダイヤ 1.2秒 | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md) |
| 素材の温度 | 木 1℃、石 5℃、ダイヤ 10℃ | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md) |
| 盤面の生成 | 最初の5列は空き。各マス 3% で空き。ダイヤ率 min(0.26, 0.015+0.0018d + ダイヤの輝き 0.03l)、木率 max(0.12, 0.72−0.012d)、残りは石（d = 列 − 5） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md)、[0013](decisions/0013-盤面はフェーズをまたいでつながる.md) |
| 目標を超えた分 | 焚き火に着いた分のうち目標を超えた分は、カード「大噴火」がなければ持ち越さない。あれば min(100, 50l)% を持ち越す。目標に届いた時点で飛んでいる素材は次のフェーズに入る | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0014](decisions/0014-温度は素材が焚き火に着いたときに上がる.md)、[0038](decisions/0038-大噴火はフェーズクリアで超えた温度を持ち越す.md) |
| タイトルの文言 | ひとこと「掘って、燃やせ。」（試作から）と2行の操作説明 | チームで確認する | [0009](decisions/0009-タイトルはPLAYだけ押せてPRAYは準備中.md) |
| 灰 | max(1, floor(((n−1)×8 + 集めた温度 ÷ 12 + 2) × 灰の倍率))。灰の倍率はカード「灰拾い」「灰の恵み」から | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md) |
| 新しいセーブの灰 | 50（10連が1回引ける） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0015](decisions/0015-灰と最高フェーズだけを保存し新しいセーブは灰50から.md) |
| キャラの移動速度 | 100px/s（試作の 150px/s を 640 幅に合わせた）。カード「軽い足取り」の倍率が掛かる | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md) |
| ガチャ | 1回 灰×5、排出の重み N 60 / R 28 / SR 10 / SSR 2、払い戻し N 1 / R 3 / SR 8 / SSR 20（試作の値） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0032](decisions/0032-PRAYは今あるカードから引き10枚ごとにR以上を保証する.md) |
| 100連・1000連 | 作りは対応しているが、ボタンはまだ出さない。値段は 灰×5×回数 の予定 | 出すときに決める | [0032](decisions/0032-PRAYは今あるカードから引き10枚ごとにR以上を保証する.md) |
| カードの効果 | 試作のコードの値と振る舞い（石砕きは −12l%、採掘範囲は Lv5 まで、錬金術で金はダイヤの温度）。祝福・火の粉・連続採掘・連鎖・SR・SSR の細かい動きも試作どおり（黄金時代は周期ごとに始まるよう直した） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0027](decisions/0027-カードの効果は試作のコードどおりにする.md)、[0035](decisions/0035-SRの8枚は試作のコードどおりにする.md)、[0037](decisions/0037-SSRの6枚は試作のコードどおりにする.md) |
| 見た目 | 色の四角。木 #7d4e22・石 #737a85 は試作の地の色。ダイヤは試作の地が灰色で石と見分けにくいので、試作の宝石の色 #27bcd6 | ドット絵の素材が届いたら差し替える | [0007](decisions/0007-画面は640x360で下に32pxのマスを6段.md) |
| 公開のきっかけ | push に加えて main・dev への PR のマージ（push のイベントが作られないため。Issue #11） | GitHub で push のイベントが出るようになったら `deploy-on-merge.yml` を消す | [0022](decisions/0022-公開ワークフローはPRのマージでも動かす.md) |

## 未決

| 内容 | 分かっていること |
|---|---|
| 横スクロール版を FireStartAlpha の仕様にするかどうか | 今は案の段階（[0001](decisions/0001-横スクロール版の案を別リポジトリFireStartBetaで試す.md)） |
| カード図鑑、金色・虹色の炎と火の粉、データ初期化 | 共有会話に案がある。この順に取り組む: [#6](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/6) 図鑑、[#7](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/7) データ初期化、[#8](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/8) 炎（[0002](decisions/0002-最初のPRは遊びの芯だけ.md)、[0024](decisions/0024-カードはNとRの15枚から入れSRとSSRは別のissueにする.md)） |
| スマホ操作、ドット絵の本番素材、BGM | まだ何も決めていない。[#9](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/9) スマホ操作、[#10](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/10) ドット絵と BGM |
| push で公開が動かない | GitHub が push のイベントを作っていないように見える。原因はまだ分からない。直るまでの回避策は仮決めの「公開のきっかけ」（[#11](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/11)） |
