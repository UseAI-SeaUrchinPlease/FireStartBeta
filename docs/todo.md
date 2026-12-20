# TODO: 仮決めと未決

決まったら行を消し、関係する [決定の記録](decisions/) の状態を「確定」にする（新しく決まったものは記録を足す）。

## 仮決め（あとで見直す）

| 内容 | 値 | 見直すきっかけ | 記録 |
|---|---|---|---|
| PRAY のめくり | 横につぶして表に替えた瞬間に音と光を出す | 遊んで見直す | [0142](decisions/0142-PRAYで引いたら裏向きのカードを震わせてからめくる.md) |
| PRAY のSSR の順 | 震え → 裏で光る → めくり。表に替えて 0.55秒後に次へ | 遊んで見直す | [0142](decisions/0142-PRAYで引いたら裏向きのカードを震わせてからめくる.md) |
| PRAY の震え | 毎秒約30回左右に振り、幅を 0〜3px に増やして中央に戻す | 遊んで見直す | [0142](decisions/0142-PRAYで引いたら裏向きのカードを震わせてからめくる.md) |
| PRAY の溜めの音 | pray_charge を 0.4秒、「もう一度」は高さ2倍で 0.2秒 | 遊んで見直す | [0142](decisions/0142-PRAYで引いたら裏向きのカードを震わせてからめくる.md) |
| PRAY のカードの裏の仮の絵 | N の枠を焦げ茶にし、中央に炎を置く | #229 で差し替える | [0142](decisions/0142-PRAYで引いたら裏向きのカードを震わせてからめくる.md) |
| PRAY の枠の中身の更新 | ぶつかるまで引く前の中身を出す | 遊んで見直す | [0141](decisions/0141-PRAYで引いたカードは入る枠へ飛んでぶつかりLvが上がったら上がる前と後を出す.md) |
| PRAY の上がった Lv・回数の文字 | 枠の上端の 2px 上に中央揃え、黄色 12px、黒い縁取り。左右は画面内に寄せる | 遊んで見直す | [0141](decisions/0141-PRAYで引いたカードは入る枠へ飛んでぶつかりLvが上がったら上がる前と後を出す.md) |
| PRAY のカードの飛び方 | 中心を枠の中心へ直線で加速させ、縦横比を保って 0.25倍に縮める | 遊んで見直す | [0141](decisions/0141-PRAYで引いたカードは入る枠へ飛んでぶつかりLvが上がったら上がる前と後を出す.md) |
| PRAY の枠の弾みと音 | 1.25倍から 0.15秒で戻し、card_select を高さ 1.3 で鳴らす | 遊んで見直す | [0141](decisions/0141-PRAYで引いたカードは入る枠へ飛んでぶつかりLvが上がったら上がる前と後を出す.md) |
| PRAY の飛ぶ前と途中の操作 | ぶつかるまで全枠のドラッグを止め、飛ばす操作と閉じる操作は従来どおり | 遊んで見直す | [0141](decisions/0141-PRAYで引いたカードは入る枠へ飛んでぶつかりLvが上がったら上がる前と後を出す.md) |
| ドラッグ中の影 | 右下 2px、黒の不透明度 0.4 | 遊んで見直す | [0129](decisions/0129-PRAYの結果の窓のドラッグはつかんだ点をマウスの下にして元の枠を薄く残す.md) |
| つまんだ元の枠の薄さ | 不透明度 0.35 | 遊んで見直す | [0129](decisions/0129-PRAYの結果の窓のドラッグはつかんだ点をマウスの下にして元の枠を薄く残す.md) |
| PRAY の結果で開いた直後・引き直し・大写し終了時 | マウスを動かすまで吹き出しを出さない | #208 の操作確認 | [0128](decisions/0128-PRAYの結果の窓ではカードの説明を吹き出しで出し帯は枠の説明に使う.md) |
| PRAY の結果で並べる途中のカード | 表が見え始めてから吹き出しを出す | #208 の操作確認 | [0128](decisions/0128-PRAYの結果の窓ではカードの説明を吹き出しで出し帯は枠の説明に使う.md) |
| PRAY の結果で並びをスクロールしたとき | 吹き出しを消す | #208 の操作確認 | [0128](decisions/0128-PRAYの結果の窓ではカードの説明を吹き出しで出し帯は枠の説明に使う.md) |
| 着火前の暗さ | 黒60%、着火から0.5秒で消す | 遊んで見直す | [0132](decisions/0132-ランは火種のブロックを掘って焚き火に火をつけてから始める.md) |
| 火種の明滅 | 明るさ0.8〜1.2を1秒で往復 | 遊んで見直す | [0132](decisions/0132-ランは火種のブロックを掘って焚き火に火をつけてから始める.md) |
| 着火前の焚き火 | 丸太と熾火だけを残す | 遊んで見直す | [0132](decisions/0132-ランは火種のブロックを掘って焚き火に火をつけてから始める.md) |
| 火種の数値設定 | 2秒・10℃を Rules の定数にし、設定には出さない | 遊んで見直す | [0132](decisions/0132-ランは火種のブロックを掘って焚き火に火をつけてから始める.md) |
| 着火の演出 | 炎を大きくし、虹と同じ白い輪と音。揺れなし | 遊んで見直す | [0132](decisions/0132-ランは火種のブロックを掘って焚き火に火をつけてから始める.md) |
| 火種の音 | 破壊・到着とも石の音を使う | 遊んで見直す | [0132](decisions/0132-ランは火種のブロックを掘って焚き火に火をつけてから始める.md) |
| 火種の仮絵 | 石を赤〜橙に塗り替えた ember.png | 本物の絵が届いたら差し替える | [0132](decisions/0132-ランは火種のブロックを掘って焚き火に火をつけてから始める.md) |
| フェーズの長さ | 30秒 | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md) |
| 温度の始まり | 各フェーズの始めに 0（試作は 2） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md) |
| 目標に届いたとき | 制限時間を待たずにすぐ次のフェーズ | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md) |
| 目標温度 | 100 + 25(n−1) + (n−1)(n−2) | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md) |
| スクロール速度 | 24px/s ×(1 + 0.12(n−1))、上限なし（試作の 36px/s を 640 幅に合わせた）。カード「追い風」の倍率が掛かる | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md) |
| 掘る時間 | 木 0.3秒、石 0.6秒、銅 0.8秒、金 1.0秒、ダイヤ 1.2秒 | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md)、[0043](decisions/0043-素材に銅を足し値は石と銅と金とダイヤの順にする.md) |
| 掘るのをやめたマスが戻り始めるまで | 0.5秒。戻る速さは1秒で掘る1秒分（カードでは変わらない） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。掘る時間が今のままで硬いブロックを掘り切るのが難しすぎないか | [0082](decisions/0082-掘るのをやめたブロックは少しおいて元に戻る.md) |
| 素材の温度 | 木 1℃、石 5℃、銅 7℃、金 8℃、ダイヤ 10℃ | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md)、[0043](decisions/0043-素材に銅を足し値は石と銅と金とダイヤの順にする.md) |
| 盤面の生成 | 最初の5列は空き。各マス 3% で空き。ダイヤ率 min(0.26, 0.015+0.0018d + ダイヤの輝き 0.03l)、木率 max(0.12, 0.72−0.012d)、銅率 min(0.18, 0.02+0.002d)、残りは石（d = 列 − 5） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md)、[0013](decisions/0013-盤面はフェーズをまたいでつながる.md) |
| 目標を超えた分 | 焚き火に着いた分のうち目標を超えた分は、カード「大噴火」がなければ持ち越さない。あれば min(100, 50l)% を持ち越す。目標に届いた時点で飛んでいる素材は次のフェーズに入る | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0014](decisions/0014-温度は素材が焚き火に着いたときに上がる.md)、[0038](decisions/0038-大噴火はフェーズクリアで超えた温度を持ち越す.md) |
| タイトルの文言 | 操作と目的の2行の説明 | チームで確認する | [0009](decisions/0009-タイトルはPLAYだけ押せてPRAYは準備中.md) |
| タイトルのロゴ | キービジュアルどおり「FIRE STARTING」。変えるのはタイトル画面だけで、ウィンドウ名・プロジェクト名は FireStartBeta のまま | チームで確認する | [0055](decisions/0055-タイトルにキービジュアルの場面を組みロゴをFIRE_STARTINGにする.md) |
| ランの灰 | 始め 10、フェーズクリアで max(1, round((2 + 残り秒数×0.5 + クリアしたフェーズ×0.5) × 灰の倍率))、PRAY 1回 5（試作の値。数値設定で直せる） | 遊んで決める（[#123](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/123)） | [0091](decisions/0091-ラン中に灰でPRAYを1回ずつ引き結果を見ている間は止める.md) |
| デッキの枠 | 最初 5 つ（モックの値）、10フェーズごとに1つ増やし上限 10（数値設定で直せる）。枠 34px・間 4px、光る 0.6秒（`DeckView` の定数） | 遊んで決める | [0092](decisions/0092-ランに効くのはデッキの枠に入れたカードだけにし空き枠へ自動で入れる.md)、[0094](decisions/0094-10フェーズごとにデッキの枠を1つ増やし増えた枠だけ光らせる.md) |
| キャラの移動速度 | 100px/s（試作の 150px/s を 640 幅に合わせた）。カード「軽い足取り」の倍率が掛かる | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0008](decisions/0008-数値は試作の値を仮決めにする.md) |
| ガチャ | 1回 灰×5（数値設定で直せる）、排出の重み N 60 / R 28 / SR 10 / SSR 2（試作の値） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0032](decisions/0032-PRAYは今あるカードから引き10枚ごとにR以上を保証する.md) |
| 炎の金・虹 | 勢いが一定のペースの 2倍で金、3倍で虹。勢いは直近2秒で測る | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0042](decisions/0042-炎は温度の入る勢いで金と虹になり火花を上げる.md) |
| カードの効果 | 試作のコードの値と振る舞い（N の11枚は Lv1 で前の Lv2 の値: [0119](decisions/0119-Nの11枚はLv1で前のLv2の値にしてLvごとの伸びはそのままにする.md)。素材ごとの砕きは −12l%（N の3枚は −12(l+1)%）、採掘範囲は Lv5 まで、錬金術は 木→石→銅→金→ダイヤ→15℃）。祝福・火の粉・連続採掘・連鎖・SR・SSR の細かい動きも試作どおり（黄金時代は周期ごとに始まるよう直した。氷結は画面のブロックの割合で止まる・解ける条件を足した: [0052](decisions/0052-氷結は画面のブロックが一定割合あるときだけ発動し減ったらすぐ解く.md)） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0027](decisions/0027-カードの効果は試作のコードどおりにする.md)、[0035](decisions/0035-SRの8枚は試作のコードどおりにする.md)、[0037](decisions/0037-SSRの6枚は試作のコードどおりにする.md)、[0045](decisions/0045-素材ごとの砕きのカードを足し高い素材ほどレアにする.md)、[0119](decisions/0119-Nの11枚はLv1で前のLv2の値にしてLvごとの伸びはそのままにする.md) |
| ドリルラッシュの道の形 | Lv l で採掘範囲 Lv(l−1) の形（1・5・9・13・21マス）。採掘範囲と貫通掘りでは広げない | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。採掘範囲を育てた人が引いて弱く感じないか | [0056](decisions/0056-ドリルラッシュの幅は採掘範囲カードで広げない.md) |
| カードのアイコンの代用 | 木砕き・銅砕き・金砕き・ダイヤ砕き → 石砕きの絵を借りる（`CardView.ICON_STAND_IN`） | 4枚の絵が届いたら art_src/cards/icons に置いて tools/make_card_art.gd を走らせ、代用を消す | [0061](decisions/0061-カードは届いた枠とアイコンの絵で出しPRAYの結果は画面いっぱいの窓に出す.md) |
| 銅の目利きのアイコン | `tools/make_copper_icon.gd` で石の目利きの絵を銅の色に塗り替える。石の明るさを銅の3色のグラデーションに対応させる方法は仮決め | 本物の絵が届いたら `art_src/cards/icons/30_N_copperb.png` に置いて `tools/make_card_art.gd` を走らせ、`tools/make_copper_icon.gd` と石との色の違いを見るテストを消し、`cards.md` の30番と0131の状態を直す | [0131](decisions/0131-銅の目利きは絵が届くまで石の目利きの絵を銅の色に塗り替えて使う.md) |
| SSR・SR の演出 | SSR は前ぶれ 0.45秒・光 0.55秒・フラッシュ 50%・揺れ 4px、SR はフラッシュ 25% | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。長すぎて待たされないか | [0063](decisions/0063-PRAYでSSRは前ぶれと光と揺れで出しSRは輪で出す.md) |
| 初めてのカードの大写し | 演出 0.7秒（0.2秒で真ん中に着き、0.3秒で NEW、0.5秒から 0.2秒で左へ寄る）、説明が出たらすぐ閉じられる、閉じる 0.15秒、後ろの暗さ 80% | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。短すぎて初めてのカードが出たことを見落とさないか | [0084](decisions/0084-PRAYで初めてのカードは真ん中に大きく出す.md)、[0096](decisions/0096-PRAYの結果は速く出しNEWの大写しを短くし出し終えたらSpaceとEnterで閉じる.md) |
| PRAY の結果の速さ | めくり 0.25秒（裏 0.1秒・表 0.15秒、0142）、結果の窓を閉じてから次を引けるまで 0.3秒（`Mining.PRAY_AGAIN_SECONDS`）、出し終えてから Space の「もう一度」を受けるまで 0.3秒（`Pray.AGAIN_SECONDS`。[0112](decisions/0112-ラン中のPRAYの結果の窓からもう一度で閉じずに続けて引く.md)） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。続けて引きたいときに待たされる感じがしないか | [0096](decisions/0096-PRAYの結果は速く出しNEWの大写しを短くし出し終えたらSpaceとEnterで閉じる.md) |
| パーフェクトの演出 | 白い光 0.6 から 0.25秒、金の輪 半径 180・0.7秒、揺れ 6、文字は PHASE の 40px 下（`Hud.FLASH_*`・`PERFECT_Y`、`Mining.PERFECT_*`） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。白い光がまぶしすぎないか、揺れで掘っている手元が見にくくならないか | [0101](decisions/0101-画面のブロックを全部掘りきったらパーフェクトの演出を出す.md) |
| 温度の数え上げと弾み | 差を毎秒 12 の割合で詰める、弾み 1.15倍・0.15秒（`Hud.HEAT_CATCH_UP`・`HEAT_BOUNCE`・`HEAT_BOUNCE_SECONDS`） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。数え上げが遅く感じないか、弾みがうるさくないか | [0102](decisions/0102-焚き火を画面の真ん中に置き温度をその下で数え上げる.md) |
| 流星群の隕石の絵 | Claude が描いた 12×12px の代わりの絵（`tools/make_meteor.gd`）を 2倍。尾は 3px の点 8つ（頭に近い3つは 6px）、着弾は 3px の点 16個が 48px まで 0.35秒 | 絵が届いたら差し替える。見た目の値は遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0106](decisions/0106-流星群の隕石をドット絵と3pxの点で描き直す.md) |
| フェーズクリアの音 | 2声の短いファンファーレ（約 0.74秒、`tools/make_sounds.gd` の `phase_clear`） | 指摘した人に聞いてもらい、チープに聞こえないか確かめる（[#139](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/139)） | [0105](decisions/0105-フェーズクリアの音を2声のファンファーレに作り直す.md) |
| 時の砂 | 残りが警告の秒数（10秒）以下のとき、壊すたび +0.1l秒、1フェーズで合計 3l秒まで | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。時間切れの緊張が残るか、効いている手応えがあるか | [0098](decisions/0098-時の砂は残りが少ないときだけ効かせ1フェーズで足せる秒数を止める.md) |
| 焚き火へ飛ぶ片の濃さ | 不透明度 0.7 で出て、飛ぶ時間の半分から薄くし、着くとき 0.2（`Shards.START_ALPHA`・`FADE_FROM`・`END_ALPHA`） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。薄すぎて飛んでいくのが見えにくくないか、まだモザイクっぽくないか | [0100](decisions/0100-焚き火へ飛ぶ片は薄く出して着くまでにさらに薄くする.md) |
| 発動のアイコン | 30px、1秒で 12px 上がって消える（7割から薄く）。頭の 6px 上から積む | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。連鎖や火の粉、残りが少ないときの時の砂が多いときにうるさくないか | [0066](decisions/0066-カードが発動したらキャラの頭の上にアイコンを出す.md) |
| つるはしの絵 | Claude が描いた 12×12px の代わりの絵。持つときは前へ 30°、掘る間は 0.32秒で、振りかぶり −35°（0.12秒）・途中 30°（0.04秒）・当たり 95°（0.10秒）・戻り 30°（0.06秒）のコマを切り替える（[0104](decisions/0104-つるはしは振りかぶりと打ち下ろしをコマで切り替えて振る.md)） | 絵が届いたら差し替える。振りの速さと角度は遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0069](decisions/0069-鉱夫につるはしを持たせ掘っている間は振り下ろす.md)、[0104](decisions/0104-つるはしは振りかぶりと打ち下ろしをコマで切り替えて振る.md) |
| マスの格子 | 白 1px、不透明度 6%（`Board.GRID_COLOR`）。空きマスの左と上の辺に描く | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。目立ちすぎ・見えなさすぎがないか | [0070](decisions/0070-盤面の空きマスに薄いマスの格子を描く.md) |
| ボタンの音 | 乗った音は前から 0.05秒あける。押した音は三角波2音、カードは紙の音 | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。なぞったときにうるさくないか、ラン中に HUD の上を通ると気にならないか | [0099](decisions/0099-ボタンとカードの押した音と乗った音をAudioが1か所でつなぐ.md) |
| 文字の段と色 | 32・24・16・12px。本文 #e8e0d0、数値 #ffe27a、補足 白 60%（`assets/theme.tres`） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。HUD の黄色がうるさくないか、補足が薄すぎないか | [0072](decisions/0072-文字は4段の大きさと3つの色に分けテーマの型で当てる.md) |
| 遊び方の文の色 | タイトルの遊び方の文だけ、12px のまま本文の色（ブロックの絵の上で白 60% だと読みにくい） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。#72 の指摘（ルールが分かりにくい）と合わせて見る | [0072](decisions/0072-文字は4段の大きさと3つの色に分けテーマの型で当てる.md) |
| 数値の色を当てる所 | HUD の温度・残り秒数・フェーズ・倍率、図鑑の発見の数、タイトルの最高フェーズ、ゲームオーバーの値、灰の数。一時停止の「持っている能力」と図鑑のレア度の見出しは本文の 16px | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0072](decisions/0072-文字は4段の大きさと3つの色に分けテーマの型で当てる.md) |
| 音量の大きさ | 振幅に比例。初期値 全体 100%・BGM 50%・効果音 50% で今までの大きさ、BGM・効果音の 100% は約 +6dB（`Audio.DEFAULT_VOLUMES`） | Web 版で、バスの音量がサンプル再生でも効くか、100% で音が割れないか（効果音が重なったとき）を聞いて確かめる | [0073](decisions/0073-全体とBGMと効果音の音量を設定で決めsettings.jsonに残す.md) |
| 焚き火の手応え | 火花 3つ、数字は 0.6秒待って浮く、着く音の高さ 木 0.8〜ダイヤ 1.3、金 揺れ 2px、虹 揺れ 4px、段を下りる境 1.5・2.5（`Campfire`・`Mining` の定数） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。Web 版で演出が増えても重くならないか、着く音がうるさくないか | [0076](decisions/0076-焚き火の手応えを勢いで盛り上げ素材が着くたびに返す.md) |
| ドット炎 | 火の大きさ = 0.1 + 0.35 × 割合 + 0.3 × 勢いの伸び、寄せる速さ 4/秒、1ドット 2px・12fps、はね +0.05・0.25秒、入った瞬間 +0.15・0.5秒、金・虹の切り替え 0.5秒、金の帯 #ffc628・#fff6d8・#e0961a、火花は 0.35 から、タイトルは 0.6、「+12℃」は画面の上端から 8px で止める（`Campfire`・`TitleScene` の定数） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。Web 版でシェーダーが重くないか、金と虹の違いが分かるか、炎が盤面を隠して掘りにくくないか | [0087](decisions/0087-焚き火の炎は参考のドット炎の描き方でシェーダーで描く.md) |
| 飛ぶ粒の片 | 1ブロック 24 片・3px、0.018 秒ずつ遅れて出る、弧の持ち上げ 40〜80px、1片 0.5 秒、火の粉は 9 片（`Shards` の定数） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。Web 版で片が多いとき（隕石・連鎖・ドリル）に重くないか、素材の色が読めるか（`get_image`） | [0088](decisions/0088-焚き火へ飛ぶ粒は3pxの片に砕いて弧で流れ込ませる.md) |
| タイトルの鉱夫 | 3回振り下ろして壊れる、通り過ぎて 0.6 秒で落ち始め 0.5 秒で落ちる、歩く 100px/秒、弾み 0.25 秒で一歩・2px、壊れる音と着いた音は −10dB（`TitleScene` の定数） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。鉱夫が画面の外を歩く間が長すぎないか、音がうるさくないか | [0089](decisions/0089-タイトルの鉱夫は右へ歩きながら積んだブロックを掘って壊す.md) |
| 一時停止の小窓 | 480×300、幕は黒 50%、アイコンは1行 8個、吹き出しの文の幅 200px（図鑑とゲームオーバーの吹き出しも同じ。0103）、開くとき 90% から 0.1秒 | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。盤面がどのくらい見えるとよいか | [0077](decisions/0077-一時停止を盤面の上に浮かぶ小窓にし能力はアイコンと吹き出しで出す.md) |
| 遊び方の文 | 遊び方の7行（PRAY の行を含む。`IntroSheet.LINES`） | 初めて遊ぶ人に遊んでもらい、説明を読まずに1ラン遊んで、何をすれば温度が上がり何で負けたかを言えるか確かめる（#72 の完了条件） | [0081](decisions/0081-初めてのランで遊び方を見せ負けた理由とガチャを伝える.md)、[0095](decisions/0095-タイトルとセーブと図鑑とゲームオーバーをデッキ方式に合わせる.md) |
| Web の全画面の Esc | 一時停止は Esc だけ。全画面では Esc を先にブラウザが受けて全画面が解けるだけのことがあり、もう一度 Esc で止まる | Web 版の全画面で、1回目・2回目の Esc がどうなるかを確かめる | [0078](decisions/0078-一時停止のキーはEscだけにする.md) |
| 大きな文字の流れ方 | PHASE は 入る 0.25秒・止まる 0.8秒・出る 0.25秒。カードの発動は 1.6秒（真ん中の 1/3 は半分の速さ）、重なったら空いている段へ（2段、28px ずつ。`Hud` の定数） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。3つ重なったときに読めるか | [0075](decisions/0075-フェーズや発動の大きな文字を右から左へ流す.md) |
| 素材の絵の読み込み | 届いた 1000×1000 の PNG（ブロック5枚とキャラ）をそのまま読み、描かれた範囲を切り出して描く（VRAM でおよそ 24MB） | Web 版で重さを確かめる。重ければ 32px に縮めた版を作る | [0046](decisions/0046-盤面のブロックとキャラと飛ぶ粒を届いたドット絵にする.md) |
| 効果音の音色 | Claude が計算で作ったレトロなチップ音（16音。壊す音は素材ごと） | 聞いて直す。マージ後に GitHub Pages の /dev/ で16音が鳴るかも確かめる | [0048](decisions/0048-効果音はwavファイルにし壊す音を素材ごとに変える.md) |
| BGM の音量と入れ替え | 全体の大きさ −28 LUFS（曲ごとに 目標 − 測った LUFS を足す: mining −9.4dB、miningdopa −10.7dB、pray −6.5dB、pray2 −1.6dB、theme −7.7dB、gameover −11.4dB）。入れ替えと止めるとき 0.5秒、虹が消えてから dopa を続けるのは 2秒、一時停止で −10dB（0.2秒で変える） | 聞いて直す（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。0.2秒のほかは数値設定で直せる。効果音より小さく聞こえるかを Web 版で確かめる（音量が初期値のとき。0073） | [0060](decisions/0060-BGMはランと虹とガチャで鳴らしタイトルは無音にする.md)、[0079](decisions/0079-タイトルとタイトルから開いた図鑑で届いたthemeを鳴らす.md) |
| ゲームオーバーの曲 | 効果音 game_over は鳴らさず、ラン中の曲を消す秒数（0.5秒）だけ待って、頭から（フェードなしで）1回鳴らす。途中で離れたら 0.5秒で消す | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。効果音なしで負けた瞬間が分かるか。Web 版で、繰り返さない曲の鳴り終わり（`finished`）が届いて無音に戻るか | [0114](decisions/0114-ゲームオーバーの画面で効果音をやめ専用の曲を1回だけ鳴らす.md) |
| BGM の読み込み | 届いた 44.1kHz・ステレオの WAV を QOA で取り込む（ダウンロードはおよそ 7MB 増、Web はサンプル再生でメモリをおよそ 65MB 使う見込み。theme を足して5曲になり、メモリはおよそ 80MB の見込み。gameover（10秒）を足して6曲） | Web 版で重さを確かめる。重ければ 22kHz かモノラルにする | [0060](decisions/0060-BGMはランと虹とガチャで鳴らしタイトルは無音にする.md) |
| 挟まれの点滅 | 赤 #ff4040 と元の色を 0.15 秒ごとに切り替える | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。時間切れの警告も同じ赤にした（[0053](decisions/0053-時間切れが近いと文字と音と画面の縁で知らせる.md)） | [0050](decisions/0050-前が空いていれば画面の左端がキャラを押して進める.md) |
| 急スクロール | 倍率 ×6、×1 とのあいだを 0.3秒で上げ下げ。素材の割合は列の番号で決まるので、掘り切るほど先の列に早く着き、同じフェーズでも木が減って石・銅・ダイヤが増える | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0051](decisions/0051-画面にブロックがなければ次のブロックが入るまでスクロールを速くする.md) |
| 氷結のボーダー | 起動 50%、解く 20%（画面に全部見えている列のブロックの割合）。起動 ≥ 解く でないと、止める・解くが毎フレーム入れ替わる | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0052](decisions/0052-氷結は画面のブロックが一定割合あるときだけ発動し減ったらすぐ解く.md) |
| 時間切れの警告 | 残り10秒から文字と音、5秒から画面の縁。カチカチの間隔は 1秒 → 0.25秒 | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0053](decisions/0053-時間切れが近いと文字と音と画面の縁で知らせる.md) |
| 時間切れの警告の見た目 | 赤 #ff4040。文字はカチカチで赤くなり 0.3秒で元の色へ戻る。温度の文字の揺れ ±1.5px。画面の縁は太さ 48px、外側の不透明度 0.15（鳴った瞬間 0.45） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0053](decisions/0053-時間切れが近いと文字と音と画面の縁で知らせる.md) |
| ボタンの枠 | 枠 2px。ふだん 枠 #b8b0c0・塗り 明るさ 20% の灰を不透明度 80%、ホバー 枠 白・塗り 明るさ 35% の灰を 80%、押している間 枠 白・塗り 黒を 60%、押せない 枠 #6b6470 を 40%・塗り 明るさ 10% の灰を 30% | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0058](decisions/0058-ボタンの枠はふだん灰でホバーは白で選択は点滅にする.md)、[0068](decisions/0068-ボタンのふだんの枠を明るい灰にし塗りも明るくする.md) |
| ヒビの形と色 | 8通り・4段階。枝は3本から始まり、段階ごとに 3・3・3・4 ドット伸び、3段階目と4段階目で1本ずつ分かれる。色は素材の絵の平均の色の明るさ ×0.55・鮮やかさ ×1.4・不透明度 90%、ふちの明るさ 白 22%。素材ごとには変えない | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。素材ごとに変えたくなったら | [0090](decisions/0090-ヒビはブロックの絵のドットに合わせてコードで生成し4段階で伸ばす.md) |
| ホールドとデッキの入れ替えの回数 | 1フェーズに 1回（`Rules.hold_swaps`。数値設定で変えられる） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。空き枠を通せば回数を使わずに入れ替えられるので、回数の制限が効いているか | [0127](decisions/0127-PRAYの結果の窓はホールドとデッキと捨てる枠のあいだをドラッグで入れ替え閉じたときに効かせる.md)、[0125](decisions/0125-引いたカードを1枚ホールドしPRAYの結果の窓でデッキと入れ替える.md) |
| ホールドの枠の見た目 | デッキの並びとのあいだ 8px（`DeckView.HOLD_GAP`。結果の窓では見出しとの間にも使う）、入れ替えを使い切ったときに重ねる黒 55%（`DeckView.DIM_COLOR`） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。暗いホールドでも空き枠とのやりとりはできるので、押せないと誤解されないか | [0126](decisions/0126-ホールドの枠をデッキの左に置きHUDのデッキは1段6枠のままにする.md)、[0127](decisions/0127-PRAYの結果の窓はホールドとデッキと捨てる枠のあいだをドラッグで入れ替え閉じたときに効かせる.md) |
| 1フレームの時間の上限 | 0.1秒（これより長いフレームは 0.1秒として進める） | 遊んで重いと感じたら（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)） | [0057](decisions/0057-ゲームから離れたら一時停止しフレームの時間に上限を掛ける.md) |
| 採掘範囲の線の見た目 | 白・不透明度 50%・太さ 2px（形の内側に引く） | 遊んで決める（[#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)）。ブロックの上で見えにくくないか、ドリルの水色と見分けられるか | [0116](decisions/0116-カーソルの周りの採掘範囲を外周の白い線で囲む.md) |
| デッキが 3 段以上のときの PRAY のボタン | 最後の段の下へずらす（数値設定だけで起きる） | 枠の上限を 10 より上げるとき | [0130](decisions/0130-PRAYのボタンをデッキの枠の下に置く.md) |

## 未決

| 内容 | 分かっていること |
|---|---|
| 数値設定を正式公開の前に外すか | 今はチームの調整用に、公開版でも隠しコマンドで開ける（[0059](decisions/0059-数値設定は隠しコマンドで開きRulesの数値を遊びながら直す.md)）。外すなら、開く入口を消すか、開発版だけに出す仕組みが要る |
| 横スクロール版を FireStartAlpha の仕様にするかどうか | 今は案の段階（[0001](decisions/0001-横スクロール版の案を別リポジトリFireStartBetaで試す.md)） |
