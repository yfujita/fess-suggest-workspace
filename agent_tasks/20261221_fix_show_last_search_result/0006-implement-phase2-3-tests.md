# 0006 フェーズ 2・3: テストの追加・更新と静的テスト

## 実施内容

- フェーズ 2: `code-implementer` がテストを追加・更新した(本番コードは変更していない)。メインエージェントが、本番コードがフェーズ 1 の差分と完全に一致すること(`cmp` で一致)と、`npm test` の結果を自分で再確認した。
- フェーズ 3: メインエージェントが `BundledBootstrapThemeTest` を実行した。

## 変更・追加したファイル

すべて `modules/fess/src/test/js/themes/bootstrap/` 配下(8 ファイル、挿入 1012 / 削除 17 + 新規 1 ファイル)。
- `app.test.js`(+43): モックに `cancelSearch` を追加。`describe("registerRoutes: leaving the results view")` を追加
- `logout-flow.test.js` / `logout-login-required.test.js` / `logout-optional-login.test.js`(各 +1): モックに `cancelSearch: vi.fn()` を追加(search.js をモックするため、`showView` からの呼び出しで例外になっていた 37 件の原因)
- `search.test.js`(+742): A-8 の修正、T-02〜T-09・T-11、X-01・X-03 の describe を追加
- `user-tags.test.js`(+111/-): X-02 を追加
- `results-lifecycle.test.js`(新規): T-01・T-07 結合・T-10。本物の `app.js`(registerRoutes)・`router.js`・`search.js` と index.html の `<body>` を使い、`api.js` は `/search` だけを保留する

## T/X ID とテストの対応表

| ID | ファイル > describe(要旨) |
|---|---|
| T-01 | results-lifecycle「top → search A → top → search B」(2件: 成功・失敗)。ホームのフォーム送信で B を検索し、結果画面が可視になった直後から応答前まで A の内容がなくスピナーのみ。B 応答後は B だけ。search.test「a new search from the results page…」(同一画面版) |
| T-02 | search.test「a search in flight shows nothing of an earlier one」。初回・同じ検索の再実行・ページ送り・デスクトップのファセット・モバイルのクローンのファセット・チップ削除。保留中もオフキャンバスの `show` が維持されることを確認 |
| T-03 | search.test「what follows an earlier search…」。前回が 0件 / 部分結果 / 失敗から再検索(`it.each` 3件) |
| T-04 | 同 describe。結果あり→正常 0件、→部分結果、→ヒットなしの部分結果 |
| T-05 | 同 describe。結果あり→500 / NetworkError / invalid_request / auth_required。現在のエラーのみ、ローディング消滅、フォーカスが `#results-view`、その後の再検索が成功 |
| T-06 | search.test「a search that is no longer wanted」。A が B より後に応答、B 保留中に A が応答。DOM・`state.offset`・URL・`fess:search:after` が B のものだけ |
| T-07 | search.test: `cancelSearch` 後の A の応答(3件。失敗後もエラーなし・イベントなし、再入場でも前の結果なし)。results-lifecycle「T-07」(4件: ホーム・別画面への遷移後に A が応答しても画面・URL・タイトル・DOM が変わらない) |
| T-08 | search.test「T-08: the steps after the main answer」(8件: labels 保留+再検索、labels 保留+離脱、labels 保留中のフォーカス、related ×2、popular-words ×2、favorites) |
| T-09 | search.test「T-09」(5件: B の実行中に A が失敗、B の完了後に A が失敗(3種)、A・B とも失敗) |
| T-10 | results-lifecycle「T-10」(5件: 本物の `history.back()` / `forward()`、トップへ戻る、直接 URL、同じ pathname(`/?q=A&start=10` → `/`)での A の応答、条件なし `/search?num=10` のトップリダイレクト維持) |
| T-11 | search.test「nothing of the earlier search to click」(保留中は結果・ページャー・ファセット・チップのリンク/ボタンなし、エクスポート非表示)、「once the answer is in, paging, facets and favorites work」 |
| X-01 | search.test「the login modal after a result-card action」。(a) 再検索後 (b) `cancelSearch` 後(`btn.isConnected === true` も確認) (c) 検索継続中は従来どおりモーダル。401 / 403 の `it.each` |
| X-02 | user-tags.test「tag editor — the login modal after the search moved on」。write と load の両方で (a)(b)(c) × 401/403。(b) はエディタが DOM に残ることも確認 |
| X-03 | search.test「X-03: fess:auth:required」。再検索で置き換えられた A は未発火、現在の B は発火、`cancelSearch` 後の検索も未発火 |
| A-8 | search.test「leaves another view's URL alone…」。`setLocation` の直後に `cancelSearch()` を呼ぶ1行を追加。意図・アサーションは不変 |
| R-07 補足 | app.test「registerRoutes: leaving the results view」。home / profile / advance / help / chat / cache / error / fallback の各ルートで `cancelSearch` が1回、results ルートでは呼ばれない。ログインゲート(`fess:auth:required` → `showView("")`)でも呼ばれる |

## 退行検出の確認(S-02)

本番コードを一時的に「修正前相当」に戻し(`cancelSearch` の export は残して本体を空にし、`isCurrentSearch` を常に true、`resetResultsView()` 呼び出しと `showView` からの呼び出しを外し、pathname 判定・finally の signal 比較・完了時の `renderOptionsBar()` を戻した)、追加テストを実行した。

- 結果: 68 件が失敗。ログに TypeError / ReferenceError は 0 件で、すべて AssertionError。
- 主な失敗: T-01・T-02 `results has no content: expected 2 to be +0`(前回の結果が見えている)/ T-03・T-04 `search-error has no text: expected 'error.server' to be ''`・`related-queries has no content: expected 3 to be +0` / T-05 フォーカスが body でなく `<a class="page-link">` / T-06 `expected ['Doc a1','Doc a2'] to deeply equal ['Doc b1']`(A が B を上書き) / T-07 ローディングが残る・`expected 'error.auth_required' to be ''` / T-08 `expected 'search.related_queries:from-a' to be ''` ほか(人気語・お気に入りの aria-pressed・フォーカス移動) / T-09 `expected 'error.server' to be 'error.network'`・スピナーが残る / T-10 戻る・進む・直接 URL・同じ pathname で同系統 / X-01・X-02 `expected "vi.fn()" to not be called at all, but actually been called 1 times`(モーダル) / X-03 `expected 1 to be +0`(`fess:auth:required` の発火) / app.test `expected "vi.fn()" to be called 1 times, but got 0 times`。
- 失敗しない追加テスト(従来動作の保証が目的のもの): X-01・X-02 の (c)、T-11 の完了後に動作する確認、T-04 の「ヒットなしの部分結果」、条件なし URL のトップリダイレクト。
- S-01 の副作用: 完了時の `renderOptionsBar()` を戻さずに確認した場合、options-bar を描画する既存テスト 2 件と user-tags の My tags パネルのテストが失敗した(開始時に移したため)。修正前相当に戻す際は、この呼び出しも戻す必要があった。
- 復元確認: 戻す前の `git diff` と、戻した後の `git diff` が `cmp` で完全一致。メインエージェントも、本番コードの差分がフェーズ 1 の保存差分と一致することを `cmp` で再確認した。

## 検証結果

- `cd modules/fess/src/test/js && NODE_OPTIONS=--no-webstorage npm test`(メインエージェントが再実行): 30 ファイル成功、**1484 件成功 / 1 件スキップ**(スキップは既存)。カバレッジ All files: Statements 92.22 / Branches 82.11 / Functions 92.35 / Lines 94.06(しきい値 78 / 60 / 78 / 80 を通過)。search.js は 93.89 / 82.46 / 94.67 / 95.69、app.js は 96.43 / 91.46 / 95.58 / 97.37。
- `cd modules/fess && mvn -q test -Dtest=BundledBootstrapThemeTest`: **136 件、失敗 0 / エラー 0 / スキップ 0**。最初に `-o`(オフライン)で実行したところ surefire プラグインを取得できず失敗したため、オンラインで再実行した。ログはスクラッチパッド `/private/tmp/claude-501/s/170641166506/scratchpad/mvn-theme-test.log`。
- Java は変更していないため `mvn formatter:format` は不要。

## 判断・理由

- 既存テストを直したのは A-8 の 1 件のみ(`cancelSearch()` の呼び出しを足した)。他の既存アサーションは削除・skip していない。4 ファイルのモックへの `cancelSearch` 追加は、失敗していた 37 件の原因(欠落)を直すもの。
- X-02 は、タグエディタとログインモーダルのフィクスチャがある user-tags.test.js に置いた(プランは search.test.js または user-tags.test.js)。
- 保留リクエストは AbortSignal を無視させた。abort 済みのリクエストでも応答が届く最悪ケースを想定するため。
- app.test に error-meta ルートは含めていない。ハンドラがモジュール内の `errorMetaConsumed` を立て、後続の既存テスト 2 件を壊すため(含めて実際に失敗し、除外した)。error ルートと fallback は含めている。
- results-lifecycle のタイトル確認は、離脱後の値が保たれることの確認(タイトルは `runSearch` の開始時にしか設定されない)。
- 本番コードの不具合は見つからなかった。

## 未対応事項・次にやること

- キーボード(Enter)操作は jsdom で再現できない。フォーカス移動は T-05・T-08 で確認済みで、V-8 で実機確認する。
- 「結果画面が可視になった瞬間」の確認は、同期処理の終了後に行っている(ブラウザーは JS タスクの終了後にしか描画しないため)。実機の V-3(MutationObserver / rAF の記録)で補う。
- 実機確認(V-1〜V-13)、レビュー(code-reviewer / test-reviewer)、タスクレビュー(task-reviewer)。
- 環境メモ: `npm test` は Node 25 の標準 localStorage の問題で、`NODE_OPTIONS=--no-webstorage` が要る(本変更とは無関係)。
