# 0020 mainとdevへのマージにはレビューを1件要る

- 日付: 2026-12-05
- 状態: 確定
- 決めた人・場: parsley001（Claude Code との相談）
- 出典: [共有会話](https://claude.ai/share/8d72f6ec-97d9-4235-8f4a-cc5afcedb992)、FireStartAlpha のルールセット「PRをマージするにはレビューが必要です」

## 決めたこと

FireStartAlpha と同じルールセットを main と dev にかける。

- PR をマージするには承認が1件要る
- ブランチの削除と force push はできない

## 理由

リポジトリを作ったときにルールを写し忘れ、dev → main の PR がレビューなしでマージできてしまった。チームで同じ流れにするため、Alpha にそろえる。
