# 0011 指摘 1 の修正(開く途中のパネル)と実機確認

## 実施内容

0010 の指摘 1(パネルが開く途中の `showing` 状態で検索を始めると閉じない)を修正し、実機で確認した。0008 の仕様(検索開始時にパネルを閉じる)の取りこぼしの修正で、仕様の変更ではないため、ユーザー確認なしで対応した。

## 変更

- `modules/fess/src/main/webapp/themes/bootstrap/assets/search.js:1435`(メインエージェントが修正): `closeMobileFacetPanel()` の判定を `show` のみから `show` または `showing` に変更。コメントに「`showing` は開いてから約 0.3 秒間で、`show` はアニメーション終了時に付く」旨を追記。
- `modules/fess/src/test/js/themes/bootstrap/search.test.js`(`code-implementer`): `installOffcanvasMock()` の `hide` が `show` と `showing` の両方を外すようにした(実物の Bootstrap の動作に合わせた)。テスト `T-02: a panel still sliding in (class "showing", not yet "show") counts as open: a search started then closes it` を追加(最初の await の前に hide が 1 回呼ばれる、`showing` と `show` が外れる、応答後も hide は 1 回のまま `show()` は呼ばれない)。

## 検証結果

- `NODE_OPTIONS=--no-webstorage npm test`(メインエージェントが再実行): 30 ファイル成功、**1494 件成功 / 1 件スキップ**。カバレッジ Statements 92.23 / Branches 82.16 / Functions 92.36 / Lines 94.07(しきい値を通過)。
- `mvn -q test -Dtest=BundledBootstrapThemeTest`(メインエージェントが再実行): 136 件、失敗 0 / エラー 0 / スキップ 0。
- 退行検出: `|| panel.classList.contains("showing")` を一時的に外すと、新テストだけが `expected "vi.fn()" to be called 1 times, but got 0 times` で失敗した(search.test.js 437 件中 436 件成功・1 件失敗)。復元は `cmp` と `grep` で確認済み。
- 実機確認: 再ビルド(ビルド後の search.js はソースと md5 `2b64970c…` で一致)して 8081(pid 10281)で起動し、`fess-verifier` が確認した。確認後に停止(OpenSearch は起動のまま)。スクリーンショットは `.playwright-cli/r3-*.png`。

## 実機確認の結果(375px、`/api/v2/search` を page.route で保留・500)

| 項目 | 結果 | 判定 |
|---|---|---|
| 開く途中の検索 9 通り(約 32 / 83 / 152 / 261 / 302ms の JS click、約 275 / 303ms の実マウス)で保留 | どの時刻でも、保留 1.1 秒後と release 後に `show`・`showing`・`hiding` なし、backdrop 0、body の `overflow`・`padding-right` と modal-open 相当は残らない。ローディングが最前面。release 後も開き直さず、results=2、`#facet-body-mobile` は復元。Bootstrap の show 完了コールバックが hide の後にパネルを開き直すことはなかった | OK |
| 開く途中の検索が 500(約 83ms の JS click、約 269ms の実マウス) | `#search-error` が `elementFromPoint` で最前面。ローディング非表示、results=0。パネルは開き直さず、backdrop 0 | OK |
| フォーカストラップの残留 | 保留中にヘッダーの `#query` をクリックでき、release 後に入力できた。Tab はパネル内に入らず、ページ内の要素(`searchButton`・`searchOptionsButton`・`headerNavToggle` …)へ移った(7 通りすべて) | OK |
| 回帰: 開き切って約 1 秒後に選択(375px) | 閉じる・ローディング最前面・開き直さない・backdrop 0 | OK |
| 回帰: 1280px | `#facetOffcanvas` に `show`・`showing` が一度も付かず、backdrop 0。保留中 results=0・`#facet-body`=0・ローディング表示、release 後 results=2 | OK |
| 再検索 | 1280px・375px ともヘッダーから再検索できた(375px の `未登録語` は 0 件表示。パネルは閉じたまま、backdrop 0) | OK |

### 軽微な観察(NG ではない)

- 開く途中に検索を始めると、`showing hiding` の間(開くボタン押下から約 300ms まで)パネルが見えたままで、ローディングがパネルとバックドロップの背後になる。0010 の「閉じるアニメーション中の覆い」と同種の過渡状態で、保留後と release 後には残らない。`showing` が付いている間は Bootstrap の CSS で `transform: none` が効き続けるためと推測される(コードは未確認)。
- `showing hiding` が終わる時点(約 306〜325ms)で、`document.activeElement` が一瞬 `#facetOffcanvas` になり、次のフレームで BODY に戻る。Bootstrap の show 完了コールバックが `focus()` するためと推測。残らず、保留中にヘッダーの入力欄へフォーカスできた。

## 未確認の項目

- 実機のモバイル端末(タッチ操作・ソフトウェアキーボード)。375px はビューポートの縮小のみ。
- WebKit・Firefox(Chromium のみ)。
- スクリーンリーダーでの聞こえ方。
- 8080 の旧挙動との対比(8080 が停止中)。
- 実機で再現できなかった項目(`#results-export`、関連検索・関連コンテンツ・人気語、部分結果・権限警告)は、単体テストで確認(0007)。
- 終了時のコンソールエラー確認は、ページ遷移後に履歴が切れた可能性があり不十分(0007・0010 の V-10 では新しい JS エラーなし)。

## 次にやること

- レビュー(code-reviewer / test-reviewer)→ タスクレビュー(task-reviewer)。
