# 初期化完了まで画面を隠す対策の実装と実機確認

## 実施内容

`0002-work-plan.md` と `0003-update-work-plan.md` に沿って実装した。

## 変更ファイル(`modules/fess`、基準コミット f87aba0ca。未コミット)

- `src/main/webapp/themes/bootstrap/assets/theme-init.js`: `data-fess-loading` の付与と、`MAX_INITIAL_HIDE_MS` 経過後の解除
- `src/main/webapp/themes/bootstrap/assets/styles.css`: 属性がある間、ヘッダーの中身・`main`・`footer` を非表示
- `src/main/webapp/themes/bootstrap/assets/app.js`: `main()` を `try` / `finally` にし、ルーティング後に `syncHeaderOffset()` を呼んで解除
- `src/main/webapp/themes/bootstrap/README.md`: `theme-init.js` の説明
- `src/test/js/themes/bootstrap/` の `theme-init.test.js`、`app.test.js`、`styles.test.js`: テスト追加(9件)

`pom.xml` と `fess_config.properties` の差分は作業前からあるローカル設定で、今回の変更ではない。

## テスト

- vitest: 変更前 1168 件成功 / 変更後 1177 件成功(どちらも1件スキップ)
- Java: `mvn -o jacoco:prepare-agent surefire:test -Dtest='BundledBootstrapThemeTest,LabelMessageThemeParityTest'`
  で 143 件成功(再コンパイルなし)。`app.js` を文字列として検査するテストがあるため、プランを変えて実行した。

## 実機確認

対象はユーザーが起動している `localhost:8080`(静的ファイルの編集は即時反映された)。再起動はしていない。
ケースごとに新しいブラウザコンテキスト(キャッシュなし)を使い、描画フレームごとに表示状態を記録した
(手順は `evidence/verify.js`)。

| ケース | 結果 |
|---|---|
| `/`、`/search?q=fess`、`/help`(config を3秒遅延) | 非表示の後、完成状態へ1回で切り替わる |
| `/auth/me` を3秒遅延 | 同上 |
| モバイル幅(375px)の `/`、`/search` | ヘッダー高 56px、本文の余白 72px |
| ダークモード | 初期化中は暗い無地。白い画面は出ない |
| ログイン必須(応答を差し替え) | ログインモーダルを表示 |
| ログイン済み(応答を差し替え) | ユーザーメニューを表示 |
| 存在しないパス | エラー画面を表示 |
| `app.js` を遮断 | 約5.0秒後に表示(結果画面の形。機能は動かない) |
| SPA 内の遷移(ヘルプ、トップ、検索、戻る) | 再び非表示にならない |
| フォーカス | `/` で `#contentQuery` |

表示されるまでの時間(遅延なし、ページ遷移開始から)は 360〜450ms。
console のエラーは、意図した 404 と遮断の分だけだった。

## 未対応事項

- ログイン必須の環境では、ログインモーダルの背後にヘッダーのロゴと検索ボックスがある結果画面の形が出る
  (ルーティングをしないためで、今回の変更前と同じ)。
- ローディング表示は追加していない。

## 次にやること

コードレビューとテストレビュー。
