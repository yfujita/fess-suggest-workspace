# 作業プラン: トップページの表示崩れ対策

原因は `0001-investigate-top-page-flash.md` を参照。

## 対策

初期化が終わるまで、ナビバーの中身・本文・フッターを隠す(黒いナビバーは表示したまま)。

- `<head>` で同期実行される `theme-init.js` が、`<html>` に `data-fess-loading` を付ける。
- `styles.css` で、その属性がある間は `header .navbar > .container`、`main`、`footer` を `visibility: hidden` にする。
- `app.js` の `main()` を `try` / `finally` で囲み、初回ルーティング(`dispatchOrGate()`)の直後に同期で属性を外す。
  同期で外すのは、直後の microtask で実行される検索ボックスへの `focus()` を効かせるため。
- `app.js` を読み込めない場合や処理が止まった場合に備え、`theme-init.js` で5000ms後にも外す。

`index.html` の初期状態をトップ画面の形にする案は採らない。`/search` などが逆に崩れ、
英語から日本語への切り替えとログインリンクの後出しも残る。

## 受け入れ基準

- `/` を開くと、ナビバーだけが表示された後、トップ画面が完成した状態で表示される。
- `/search?q=...`、`/help` なども完成した状態で表示される。
- トップ画面で検索ボックス(`#contentQuery`)にフォーカスが当たる。
- `app.js` の読み込み失敗や `main()` の例外があっても、画面が隠れたままにならない。
- vitest が全件成功する。

## フェーズ

1. **反映経路の確認**: 静的ファイルの編集が `localhost:8080` に反映されることを curl で確かめる
   (配信元は `src/main/webapp` の想定)。反映されなければ止めてユーザーに確認する。
2. **実装**: `themes/bootstrap/` の `assets/theme-init.js`、`assets/styles.css`、`assets/app.js`、`README.md`。
3. **テスト**: `src/test/js/themes/bootstrap/` の `theme-init.test.js`、`app.test.js`、`styles.test.js` に追加し、
   `cd modules/fess/src/test/js && npx vitest run` で全件実行する。
4. **実機確認**: ブラウザ側で `/api/v2/ui/config` を遅らせ、`/`・`/search?q=fess`・`/help` の初期化前後を撮影する。
   フォーカス、console のエラー、`app.js` を遮断した場合の表示回復も確かめる。Fess の再起動・停止はしない。
5. **レビュー**: `code-reviewer` と `test-reviewer`。比較基準は `modules/fess` の実装開始時点の HEAD との差分。
   `pom.xml` と `fess_config.properties` の既存のローカル変更は対象外。

タスクレビューは省略する(静的な JS・CSS の小規模な変更のみ)。
Java テストは実行しない(Java と `index.html` を変えず、実行中の Fess が使う `target/classes` の再コンパイルを避ける)。

## リスク

- 初期化に5000msを超える環境では、従来の崩れた表示が出る(機能は損なわれない)。
- 初期化までの間は、ナビバー以外が空白になる。
