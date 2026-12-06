# FireStartBeta

強制横スクロールに追われながら素材のブロックを掘り、制限時間のうちに焚き火の温度を目標まで上げるゲーム。[FireStartAlpha](https://github.com/UseAI-SeaUrchinPlease/FireStartAlpha) とは別の仕様案を試すためのリポジトリ。仕様は [DEVELOPMENT.md](DEVELOPMENT.md) を参照してください。

## 操作方法

| 操作 | 入力 |
|---|---|
| 掘る | 掘りたいブロックにマウスを重ねる |
| 移動（上下左右） | WASD / 矢印キー |
| 一時停止 | Esc / P（ゲームから離れても止まる） |
| ボタン | マウスでクリック |

## 開発者へ向けたメモ

- Godot **4.7.2 stable** を使う
- `class_name` を持つスクリプトを足したり変えたりしたあとは、一度 `godot --headless --path . --import` を実行する（クラスキャッシュの更新のため）
- テストは `tests/` にヘッドレスで実行できる形で置く。`extends SceneTree` のものは `godot --headless --path . --script res://tests/xxx.gd`、Autoload に頼るものは `.tscn` にして `godot --headless --path . res://tests/Xxx.tscn` で実行する。終了コードが 0 なら合格
- 仮決めの数値は、タイトルで Shift を押しながらロゴをクリックすると開く「数値設定」で直せる（ラン中は一時停止の画面で Shift を押しながら見出しをクリック）。直した値は「直した値を書き出す」で issue に貼れる
- 日本語は `assets/fonts/DotGothic16-Regular.ttf`（OFL 1.1）を `gui/theme/custom_font` に設定して表示している
- `main` か `dev` に push すると GitHub Actions（`.github/workflows/deploy-web.yml`）が両方を Web 版に書き出し、GitHub Pages に公開する。`main` がトップ、`dev` が `/dev/`
