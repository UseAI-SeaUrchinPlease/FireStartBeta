# 0005 devとmainの両方をPagesに公開する

- 日付: 2026-12-05
- 状態: 確定
- 決めた人・場: parsley001（Claude Code との grilling）
- 出典: [共有会話](https://claude.ai/share/8d72f6ec-97d9-4235-8f4a-cc5afcedb992)

## 決めたこと

- main か dev への push で両方を Web に書き出し、main をサイトのトップ、dev を /dev/ に置く
- 片方でも書き出しに失敗したら公開しない
- ワークフローは土台に入れる。そのため土台にも「準備中」だけの仮タイトルを main_scene として入れる
- Pages の有効化と、github-pages 環境で dev と main を許す設定は parsley001 が行う

## 理由

dev の変更をすぐ遊んで確かめたい。片方だけ公開すると、もう片方が消えてしまう（Pages は1回の公開でサイト全体を置き換える）。
