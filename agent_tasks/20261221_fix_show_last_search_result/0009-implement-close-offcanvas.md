# 0009 実装 1-8: 検索開始時にモバイルのファセットパネルを閉じる

## 実施内容

0008 の確定(Q3 の変更)に従い、`code-implementer` が実装とテスト更新を行った。メインエージェントが差分を確認し、`npm test` と `BundledBootstrapThemeTest` を再実行した。コミットしていない。

## 変更ファイル

- `modules/fess/src/main/webapp/themes/bootstrap/assets/search.js`(今回の増分は約 +15 行。0005 からの累計 143 行変更)
- `modules/fess/src/test/js/themes/bootstrap/search.test.js`(累計 +849 行)

## 変更の要点

- 新関数 `closeMobileFacetPanel()`(search.js:1432)を追加し、`resetResultsView()` から呼ぶ(`runSearch()` の最初の await より前、`#facet-toggle-wrap` を隠す行の直後)。
  - `#facetOffcanvas` が無い、`show` クラスが無い(デスクトップ幅を含む)、`window.bootstrap` / `bootstrap.Offcanvas` が無い、のいずれかなら何もしない。
  - それ以外では `bootstrap.Offcanvas.getOrCreateInstance(panel).hide()` を呼ぶ。
  - パネルを再び開く処理、フォーカス移動、タイマー、新 UI は足していない。`#facet-body-mobile` を空にする処理と `#facet-toggle-wrap` を隠す処理は不変。
- `resetResultsView()` の doc コメントを新方針に合わせて更新した。

## テスト

- **置換(要件変更に伴う意図的な修正)**: 旧「`T-02/T-11: choosing %s empties the page until the narrowed results arrive; the mobile panel stays open`」(it.each 2 件。デスクトップのファセットとモバイルのクローン。検索開始直後に `show` が true であることを確認)を、新「`T-02/T-11: choosing %s empties the page and closes the mobile panel at once; the panel stays closed when the narrowed results arrive`」に置換した。検索開始直後に hide が 1 回呼ばれ `show` が外れること、結果到着後に `show()` が呼ばれず `show` が付かないこと、`#facet-body-mobile` の描き直しは従来どおりであることを確認する。判定を反転させたもので、アサーションを弱めてはいない。補助に `installOffcanvasMock()`(hide が `show` クラスを外す)を追加し、同 describe に `afterEach` で `delete window.bootstrap` を追加した。
- **追加(新 describe「runSearch — the mobile facet panel when a search starts」、8 ケース)**: パネルが開いているとき最初の await より前に閉じる / パネルが閉じているときは Bootstrap に触れない / Bootstrap 未ロード・`Offcanvas` なし・パネル要素なしでも例外にならない(3 件)/ 500・0 件・離脱後の応答でパネルが再び開かず、検索がフォーカスをパネルに入れない(3 件)/ 失敗が覆われない結果画面に表示される。
- T-11 の既存テスト(results-lifecycle.test.js を含む)は変更不要だった。

## 検証結果

- `NODE_OPTIONS=--no-webstorage npm test`(メインエージェントが再実行): 30 ファイル成功、**1493 件成功 / 1 件スキップ**(前回 1484)。カバレッジ All files: Statements 92.23 / Branches 82.15 / Functions 92.36 / Lines 94.07(しきい値 78 / 60 / 78 / 80 を通過)。
- `mvn -q test -Dtest=BundledBootstrapThemeTest`(メインエージェントが再実行): 136 件、失敗 0 / エラー 0 / スキップ 0。
- 退行検出: `closeMobileFacetPanel();` の 1 行を一時的に外すと、`search.test.js` で 7 件が AssertionError で失敗した(置換した 2 件と新 describe の 5 件)。例外にならないことを確認する「何も起きない」系 3 件は元から成立するため前後とも成功(想定どおり)。確認後に退避コピーから復元し、`diff` 一致と、呼び出しが 1 箇所であることを確認した。

## 判断・理由

- 0008 の記述は `getInstance` だったが、インスタンス未作成だと null で例外の恐れがあるため `getOrCreateInstance` にした。既存コードの Collapse / Modal の書き方に合わせ、`hide()` は既に閉じている・閉じつつあるときは Bootstrap 側で何もしないため、挙動は同じ。
- 表示中の判定は `show` クラス。閉じるアニメーション中も `show` が残るが、Bootstrap の `hide()` が早期 return するので二重に閉じない。
- 閉じるとき Bootstrap は開くボタンへフォーカスを戻そうとするが、開くボタン(`#facet-toggle-wrap`)は同じ初期化で隠れているため戻らない。完了時の既存の `restoreLostFocus` に任せる。jsdom では再現できないため、テストでは「パネル内にフォーカスが無い」ことだけ確認した。

## 未対応事項・次にやること

- 実機確認のやり直し(実 Bootstrap の `hide()`、バックドロップ解除、フォーカス復帰は、単体テストでは `window.bootstrap` のモックでしか確認できていない): V-7・V-11・V-12b・V-13 と、デスクトップ幅の主要項目(V-1・V-4 など)。
- レビュー(code-reviewer / test-reviewer)、タスクレビュー(task-reviewer)。
