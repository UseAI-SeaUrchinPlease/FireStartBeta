# カードの表

カードのレア度・名前・アイコン・説明文（Lv1）を、カードの id で1行に結ぶ（[0074](decisions/0074-カードの名前と説明文はdocs_cards.mdを正にする.md)）。名前と説明文はこの表を正とし、変えるときは先にこの表を直す。

- ゲームに出す文は `scripts/core/cards.gd` の `ALL`（名前・レア度）と `describe()`（説明文）で作る。Lv2 以上は数だけが変わる
- 数値は今の式（`Rules`・`Cards`）を正とする。数値の見直しは [#12](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/12)
- 表とゲームがずれると、テスト（`tests/test_rules.gd` の `_run_card_table`）が落ちる。テストはこのファイルを読むので、列の並びと `|` の区切りを変えない
- 全カードの絵を並べた一覧は [cards.png](cards.png)（開発者向け。[0148](decisions/0148-全カードの一覧の画像をdocs_cards.pngに置き作り直し忘れをテストで落とす.md)）。カードを足したときや、名前・レア度・アイコン・枠の絵を変えたときは、`godot --path . res://tools/make_card_sheet.tscn` を走らせて（headless では動かない）、`cards.png` と `cards_sheet.txt` を一緒にコミットする。作り直し忘れは `tests/test_rules.gd` の `_run_card_sheet` が落とす
- アイコンは `art_src/cards/icons/` のファイル名。これから Claude が描く絵は、描く道具 `tools/icons/make_icon_<id>.gd` のファイル名を書く（描き方は [icon-style.md](icon-style.md)、0174）。砕きの5枚は、石砕きのハンマーの後ろに素材のブロックを置いて作る（0136）。銅・金の目利きは石の目利きの絵をそれぞれ銅・金の色に塗り替えて使う（0131、0146）
- 説明文の `{id}` は、その id のカードのアイコンを文の中に出す（例: 貫通掘りの `{range}` は採掘範囲のアイコン。[0152](decisions/0152-連鎖と貫通掘りの説明文で広がり方と重なりを書く.md)）
- 説明文の数は、テストでは数値設定を初期値にして比べる（氷結の 50% は `Rules.freeze_start_ratio`）
- 不死鳥は Lv の代わりに残りの回数を持つ（[0120](decisions/0120-不死鳥はLvをなくし残りの回数を使い切ったらデッキから外す.md)）。説明（Lv1）は回数が 1 のときの文

| 番号 | id | レア度 | 名前 | アイコン | 説明（Lv1） |
|---|---|---|---|---|---|
| 1 | meteor | SSR | 流星群 | 01_SSR_meteor.png | ときどき隕石が降り、広範囲のブロックを破壊する |
| 2 | drill | SSR | ドリルラッシュ | 02_SSR_drill.png | 19マス掘るごとに6秒間、カーソルが通った所を即時に掘る |
| 3 | erupt | SSR | 大噴火 | 03_SSR_erupt.png | フェーズクリア時、余った温度の50%を次へ持ち越し＋大噴火 |
| 4 | golden | SSR | 黄金時代 | 04_SSR_golden.png | ときどき、全ブロックの破壊時温度が10℃以上になる |
| 5 | magnet | SSR | 磁石 | 05_SSR_magnet.png | 近くのブロックが自動的に焚き火に送られる |
| 6 | phoenix | SSR | 不死鳥 | 06_SSR_phoenix.png | ゲームオーバーから1回復活 |
| 7 | blast | SR | 爆裂採掘 | 07_SR_blast.png | 5%で周囲3×3を一斉に破壊 |
| 8 | range | SR | 採掘範囲 | 08_SR_range.png | 一度に掘る範囲 3マス |
| 9 | goldw | SR | 黄金の木 | 09_SR_goldw.png | 木の10%が金ブロック（8℃） |
| 10 | alch | SR | 錬金術 | 10_SR_alch.png | 掘るたび5%で上位素材との温度の差ぶん上がる |
| 11 | combo | SR | コンボ炎 | 11_SR_combo.png | コンボ1つにつき温度 +5%（最大×3） |
| 12 | sand | SR | 時の砂 | 12_SR_sand.png | 残り10秒以下のとき、掘るたび制限時間 +0.1秒（1フェーズ3秒まで） |
| 13 | rain | SR | ダイヤの雨 | 13_SR_rain.png | フェーズ開始時にダイヤが3個出現 |
| 14 | freeze | SR | 氷結 | 14_SR_freeze.png | ピンチのときにスクロールを停止する |
| 15 | bless | R | 祝福 | 15_R_bless.png | ブロックを壊した時、温度が2倍上がる |
| 16 | spark | R | 火の粉 | 16_R_spark.png | 掘るたび10%で焚き火に+3℃ |
| 17 | streak | R | 連続採掘 | 17_R_streak.png | 掘り続けるほど採掘速度UP（20秒で最大+100%） |
| 18 | dia | R | ダイヤの輝き | 18_R_dia.png | ダイヤの出現率 +3% |
| 19 | pierce | R | 貫通掘り | 19_R_pierce.png | カーソルから右へ2マスも掘る（{range}採掘範囲と重なるマスは増えない） |
| 20 | ashr | R | 灰の恵み | 20_R_ashr.png | 獲得する灰 +25% |
| 21 | mspd | N | 採掘速度 | 21_N_mspd.png | 採掘速度 +40% |
| 22 | chain | N | 連鎖 | 22_N_chain.png | 隣の同じブロックを10%で連鎖して掘る |
| 23 | move | N | 軽い足取り | 23_N_move.png | 移動速度 +20% |
| 24 | wood | N | 木の目利き | 24_N_wood.png | 木の温度 3℃ |
| 25 | stoneb | N | 石の目利き | 25_N_stoneb.png | 石の温度 7℃ |
| 26 | time | N | 延長 | 26_N_time.png | 制限時間 +2秒 |
| 27 | wind | N | 追い風 | 27_N_wind.png | スクロール速度 -6% |
| 28 | ash | N | 灰拾い | 28_N_ash.png | 獲得する灰 +20% |
| 29 | crush | N | 石砕き | 29_N_crush.png | 石の採掘時間 -24% |
| 30 | copperb | N | 銅の目利き | 未着（石の目利きの絵を銅の色に塗り替えて使う。0131） | 銅の温度 9℃ |
| 31 | crushw | N | 木砕き | 未着（石砕きのハンマーの後ろに木のブロックを置く。0136） | 木の採掘時間 -24% |
| 32 | crushc | N | 銅砕き | 未着（石砕きのハンマーの後ろに銅のブロックを置く。0136） | 銅の採掘時間 -24% |
| 33 | crushg | R | 金砕き | 未着（石砕きのハンマーの後ろに金のブロックを置く。0136） | 金の採掘時間 -12% |
| 34 | crushd | SR | ダイヤ砕き | 未着（石砕きのハンマーの後ろにダイヤのブロックを置く。0136） | ダイヤの採掘時間 -12% |
| 35 | goldb | R | 金の目利き | 未着（石の目利きの絵を金の色に塗り替えて使う。0146） | 金の温度 10℃ |
