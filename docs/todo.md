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
| 掘る時間 | 木 0.3秒、石 0.6秒、銅 0.8秒、金 1.0秒、ダイヤ 1.2秒 | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md)、[0043](decisions/0043-素材に銅を足し値は石と銅と金とダイヤの順にする.md) |
| 素材の温度 | 木 1℃、石 5℃、銅 7℃、金 8℃、ダイヤ 10℃ | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md)、[0043](decisions/0043-素材に銅を足し値は石と銅と金とダイヤの順にする.md) |
| 盤面の生成 | 最初の5列は空き。各マス 3% で空き。ダイヤ率 min(0.26, 0.015+0.0018d + ダイヤの輝き 0.03l)、木率 max(0.12, 0.72−0.012d)、銅率 min(0.18, 0.02+0.002d)、残りは石（d = 列 − 5） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md)、[0013](decisions/0013-盤面はフェーズをまたいでつながる.md) |
| 目標を超えた分 | 焚き火に着いた分のうち目標を超えた分は、カード「大噴火」がなければ持ち越さない。あれば min(100, 50l)% を持ち越す。目標に届いた時点で飛んでいる素材は次のフェーズに入る | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0014](decisions/0014-温度は素材が焚き火に着いたときに上がる.md)、[0038](decisions/0038-大噴火はフェーズクリアで超えた温度を持ち越す.md) |
| タイトルの文言 | ひとこと「掘って、燃やせ。」（試作から）と2行の操作説明 | チームで確認する | [0009](decisions/0009-タイトルはPLAYだけ押せてPRAYは準備中.md) |
| 灰 | max(1, floor(((n−1)×8 + 集めた温度 ÷ 12 + 2) × 灰の倍率))。灰の倍率はカード「灰拾い」「灰の恵み」から | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md) |
| 新しいセーブの灰 | 50（10連が1回引ける） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0015](decisions/0015-灰と最高フェーズだけを保存し新しいセーブは灰50から.md) |
| キャラの移動速度 | 100px/s（試作の 150px/s を 640 幅に合わせた）。カード「軽い足取り」の倍率が掛かる | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md) |
| ガチャ | 1回 灰×5、排出の重み N 60 / R 28 / SR 10 / SSR 2、払い戻し N 1 / R 3 / SR 8 / SSR 20（試作の値） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0032](decisions/0032-PRAYは今あるカードから引き10枚ごとにR以上を保証する.md) |
| 100連・1000連 | 作りは対応しているが、ボタンはまだ出さない。値段は 灰×5×回数 の予定 | 出すときに決める | [0032](decisions/0032-PRAYは今あるカードから引き10枚ごとにR以上を保証する.md) |
| 炎の金・虹 | 勢いが一定のペースの 2倍で金、3倍で虹。勢いは直近2秒で測る | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0042](decisions/0042-炎は温度の入る勢いで金と虹になり火花を上げる.md) |
| カードの効果 | 試作のコードの値と振る舞い（石砕きなど素材ごとの砕きは −12l%、採掘範囲は Lv5 まで、錬金術は 木→石→銅→金→ダイヤ→15℃）。祝福・火の粉・連続採掘・連鎖・SR・SSR の細かい動きも試作どおり（黄金時代は周期ごとに始まるよう直した。氷結は画面のブロックの割合で止まる・解ける条件を足した: [0052](decisions/0052-氷結は画面のブロックが一定割合あるときだけ発動し減ったらすぐ解く.md)） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0027](decisions/0027-カードの効果は試作のコードどおりにする.md)、[0035](decisions/0035-SRの8枚は試作のコードどおりにする.md)、[0037](decisions/0037-SSRの6枚は試作のコードどおりにする.md)、[0045](decisions/0045-素材ごとの砕きのカードを足し高い素材ほどレアにする.md) |
| ドリルラッシュの道の形 | Lv l で採掘範囲 Lv(l−1) の形（1・5・9・13・21マス）。採掘範囲と貫通掘りでは広げない | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。採掘範囲を育てた人が引いて弱く感じないか | [0056](decisions/0056-ドリルラッシュの幅は採掘範囲カードで広げない.md) |
| 素材の絵の読み込み | 届いた 1000×1000 の PNG（ブロック5枚とキャラ）をそのまま読み、描かれた範囲を切り出して描く（VRAM でおよそ 24MB） | Web 版で重さを確かめる。重ければ 32px に縮めた版を作る | [0046](decisions/0046-盤面のブロックとキャラと飛ぶ粒を届いたドット絵にする.md) |
| 効果音の音色 | Claude が計算で作ったレトロなチップ音（15音。壊す音は素材ごと） | 聞いて直す。マージ後に GitHub Pages の /dev/ で15音が鳴るかも確かめる | [0048](decisions/0048-効果音はwavファイルにし壊す音を素材ごとに変える.md) |
| 挟まれの点滅 | 赤 #ff4040 と元の色を 0.15 秒ごとに切り替える | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。温度の警告（[#34](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/34)）と合わせて見直す | [0050](decisions/0050-前が空いていれば画面の左端がキャラを押して進める.md) |
| 急スクロール | 倍率 ×6、×1 とのあいだを 0.3秒で上げ下げ。素材の割合は列の番号で決まるので、掘り切るほど先の列に早く着き、同じフェーズでも木が減って石・銅・ダイヤが増える | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0051](decisions/0051-画面にブロックがなければ次のブロックが入るまでスクロールを速くする.md) |
| 氷結のボーダー | 起動 50%、解く 20%（画面に全部見えている列のブロックの割合）。起動 ≥ 解く でないと、止める・解くが毎フレーム入れ替わる | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0052](decisions/0052-氷結は画面のブロックが一定割合あるときだけ発動し減ったらすぐ解く.md) |

## 未決

| 内容 | 分かっていること |
|---|---|
| 横スクロール版を FireStartAlpha の仕様にするかどうか | 今は案の段階（[0001](decisions/0001-横スクロール版の案を別リポジトリFireStartBetaで試す.md)） |
| スマホ操作、BGM | スマホ操作は「試作どおり、触れている間掘り、左下の十字キーで動く」と決めたが、一旦スマホは考慮しないことにした。ブロックとキャラのドット絵は届いて差し替えた（[#25](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/25)）。焚き火の土台は Claude が描いた（[#31](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/31)）。BGM はまだ何も決めていない。[#9](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/9) スマホ操作、[#10](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/10) BGM |
