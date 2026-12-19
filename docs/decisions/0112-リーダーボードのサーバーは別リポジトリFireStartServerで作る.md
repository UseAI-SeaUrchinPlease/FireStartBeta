# 0112 リーダーボードのサーバーは別リポジトリ FireStartServer で作る

- 日付: 2026-12-18
- 状態: 確定
- 決めた人・場: naoto-anzai（Claude Code との相談）
- 出典: [#154](https://github.com/UseAI-SeaUrchinPlease/FireStartBeta/issues/154)

## 決めたこと

- リーダーボードの記録を受け取って保存するサーバーは、このリポジトリではなく、別のリポジトリ [naoto-anzai/FireStartServer](https://github.com/naoto-anzai/FireStartServer) で作る
- サーバーは naoto-anzai の Cloudflare アカウントで、Workers（API）と D1（データベース）を使って動かす
- リーダーボードの仕様（API の形、守り方、ログインするか、順位の付け方、記録の分け方など）は、FireStartServer で決める。そこまでの話し合いの引き継ぎは、FireStartServer の README にある
- このリポジトリの側（ゲームオーバーの登録の欄、リーダーボードの画面、通信）は、サーバーの API が決まってから #154 で作る

## 理由

GitHub Pages は静的なファイルを置くだけなので、記録を受け取るサーバーをここには置けない。サーバーのコードとゲームのコードは、公開の流れも、決めることも違うので、リポジトリを分けた方が進めやすい。Cloudflare Workers と D1 は無料の範囲で足り、順位の並べ替えを SQL で書け、naoto-anzai が使ったことがある。

## 選ばなかった案

- Supabase: サーバーのコードを持たずに済むが、無料の project は使われない日が続くと止まる
- Firebase Firestore: REST の形がやや面倒
- Godot 向けのリーダーボードのサービス（SilentWolf・Talo など）: サービスがいつまで続くか分からない
