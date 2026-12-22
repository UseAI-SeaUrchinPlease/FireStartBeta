# AGENTS.md

今の仕様は [DEVELOPMENT.md](DEVELOPMENT.md) を正とする。

## 決定と仮決めの記録

仕様や進め方を決めたら、その PR の中で次を更新する。

- **決定**: [docs/decisions/](docs/decisions/) に1決定1ファイルを足す（書き方は [docs/decisions/README.md](docs/decisions/README.md)）。あわせて DEVELOPMENT.md を最新の決定に書き換える。
- **仮決めと未決**: [docs/todo.md](docs/todo.md) の表に1行ずつ足す。決まったら行を消し、決定ファイルの状態を「確定」にする。

PR を出す前に、その PR で決めたこと・仮にしたことが、すべてどちらかに載っているか確かめる。

## 文の中にアイコンを入れる

画面の文に絵（カードのアイコンなど）を混ぜるときは、DEVELOPMENT.md の「文の中のアイコン」のやり方（RichTextLabel と `Cards.rich_text`）にそろえる。
