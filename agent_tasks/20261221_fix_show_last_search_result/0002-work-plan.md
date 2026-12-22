# 0002 作業プラン: 検索結果画面に前回の検索結果が再表示される問題の修正

作成: planner(2026-12-21)。メインエージェントが保存。状態: **ユーザー承認待ち**

## 1. 目的とゴール

新しい検索を始めたら、新しい応答を受け取るまで前回の結果を一瞬も表示・操作させない。あわせて、古い検索の非同期処理(本検索・補助 API・catch / finally)が、新しい検索や離脱後の画面を変えないようにする。

受け入れ基準(要件 §9 と同じ):
- 再現手順 1〜5 で、新しい検索結果画面に前回の結果が一瞬も表示されない(実機でレスポンスを遅延させて確認)。
- 検索中・成功・0件・部分結果・失敗・離脱の各状態の表示が §6 の表どおりになる。
- R-01〜R-07 をすべて満たし、T-01〜T-11 の結果を作業記録に残している。
- `npm test`(カバレッジのしきい値を含む)と BundledBootstrapThemeTest が成功する。

## 2. 確定事項・前提

### 確定事項(0001)
- Q1: 同じ画面内の再検索を含め、すべての検索で、検索中は前回の結果を隠してローディングだけを表示する。初期化は `runSearch()` 冒頭で一括して行う。
- Q2: ローディングを消すタイミングは今のまま(本検索 + `loadLabels` + ファセット描画の後)。関連検索・関連コンテンツ・人気語・お気に入り同期は待たない。
- Q3: モバイルのファセット(オフキャンバス)は開いたままにして中身だけを空にし、結果が届いたら描き直す。開閉には手を入れない。
- 検索の有効性は「検索世代」で判定する。1437 行目の pathname 判定は置き換える。
- 失敗時も `restoreLostFocus` を呼ぶ。新しい UI は追加しない。
- `fess:search:after` の発火タイミングは今のまま。無効化した検索からは発火させない。
- REPEAT_SUBMIT_MS などの二重送信対策は維持する。

### プランで置いた前提(A-1〜A-8。承認時に確認)
- **A-1**: 離脱時の無効化は、`search.js` の新規エクスポート関数 `cancelSearch()` で行う。呼び出し元は `app.js` の `showView(id)` だけで、`id !== "results-view"` のときに呼ぶ。どの画面へ移るときも必ず `showView` を通るため取りこぼしがない。`runFromUrl` が条件なしでトップへリダイレクトする場合も、ホームのルートの `showView("home-view")` を通る。`fess:route:change` はリスナーが `attach()` 後にしか登録されないため採らない。
- **A-2**: `cancelSearch()` で結果の DOM は消さない。古い結果が表示されないことは、再入場時の `runSearch()` 冒頭の同期初期化で保証する(結果画面のルートでは必ず `runFromUrl()` → `runSearch()` かトップへのリダイレクトが走る)。
- **A-3**: `#options-bar` は R-02 の一覧にないので隠さない。初期化の中で `renderOptionsBar()` を同期的に呼び、現在の検索条件で描き直す。
- **A-4**: `#search-loading`・`#results-notification`・`#results-heading`・オフキャンバスの枠(`#facetOffcanvas`)、および既存のイベントリスナーは初期化の対象外。
- **A-5**: `state.offset` は次のリクエストで使うため初期化しない。初期化する内部状態は `state.highlightParams` と、隠し入力 `#queryId`・`#rt` だけ。
- **A-6**: 補助 API の有効性確認は引数を増やさず、呼び出した時点の検索世代をモジュール変数から取り、await 後に比べる。`renderResults` から呼ばれる補助 API は `runSearch` の同期区間で呼ばれるため、取得した世代は正しい。
- **A-7**: index.html は変更しない見込み。ただし BundledBootstrapThemeTest は search.js・app.js の文字列を静的に検査している(`showSearchLoading(true/false)`、`loadRelated(state.q` など)ため、必ず実行する。
- **A-8**: 既存テスト search.test.js:1659「leaves another view's URL alone when the response lands after the user navigated away」は、`setLocation` だけで離脱を表している。pathname 判定をなくすと失敗するため、実際の離脱経路と同じく `cancelSearch()` を呼んでから応答を返す形に直す(意図は保つ)。

## 3. 影響範囲

| ファイル | 変更内容 |
|---|---|
| `modules/fess/src/main/webapp/themes/bootstrap/assets/search.js` | 検索世代、初期化関数、`cancelSearch()` の追加。`runSearch()`(1403-1504)の修正。`loadPopularWords`(2560)・`loadResultsPopularWords`(2578)・`loadRelated`(2657)・`syncFavorites`(2685)に有効性確認 |
| `modules/fess/src/main/webapp/themes/bootstrap/assets/app.js` | `showView()`(17-52)から `search.cancelSearch()` を呼ぶ |
| `modules/fess/src/test/js/themes/bootstrap/search.test.js` | T-02〜T-09・T-11 を追加、1659 のテストを直す(A-8) |
| `modules/fess/src/test/js/themes/bootstrap/app.test.js` | search.js のモック(54-63)に `cancelSearch` を追加。`showView` からの呼び出しを確認するテストを追加 |
| `modules/fess/src/test/js/themes/bootstrap/results-lifecycle.test.js`(新規) | 本物の app.js(`registerRoutes`)と本物の search.js を組み合わせて T-01・T-10 を確認 |
| `modules/fess/src/main/webapp/themes/bootstrap/index.html` | 変更しない見込み |

## 4. 調査フェーズ

設けない。判断はすべてリポジトリ内のコードで決まり、外部仕様に依存しない。実機でのレスポンス遅延は playwright-cli の `run-code`(`page.route`)で行え、実機確認フェーズの中で扱う。

## 5. 実装フェーズ

開始時に `modules/fess` の `git rev-parse HEAD` と `git status --short` を作業記録に残し、レビューの比較基準にする(`pom.xml`・`fess_config.properties` は既存の未コミット変更)。

### フェーズ 1: 本体の修正(担当: code-implementer)

依存: なし。

1-1. 検索世代(R-05, R-06)
- `search.js` 冒頭(11-14 行目付近)に `let searchGeneration = 0;` と `isCurrentSearch(gen)`(`gen === searchGeneration`)を置く。

1-2. 結果画面の初期化関数 `resetResultsView()`(R-01, R-02, R-03)。非公開。要素がなければ何もしない。
- `#results`: 子要素を消す。
- `#results-status`・`#results-meta`: 文字を空にする。
- `#results-popular-words`: 子要素を消して `d-none`。
- `#results-export`: `renderExportMenu(false)` で隠す。
- `#pagination`: 子要素を消す。`#subfooter`: `d-none`。
- `#facet-body`: 子要素を消して `d-md-block` を外す(基底の `d-none` は残す)。
- `#facet-body-mobile`: 子要素を消す。オフキャンバスの開閉には触らない(Q3)。
- `#facet-toggle-wrap`: `d-none`。
- `#active-chips`・`#current-filters`: 子要素を消して `d-none`。
- `#similar-doc-banner`: `renderSimilarDocBanner()` が隠すときと同じクラス操作で隠す。
- `#related-queries`・`#related-content`: `renderRelatedQueries([])`・`renderRelatedContent("")` で隠す。
- `#empty-state`: `d-none`。中の `#popular-words` は子要素を消す。
- `#results-warning`・`#search-error`: 文字を空にして `d-none`。
- `#queryId`・`#rt`: 値を空にする。`state.highlightParams = ""`。
- `renderOptionsBar()` を呼ぶ(A-3)。
- 検索語・検索条件(`state` のその他)・入力欄・URL・検索オプションには触らない。

1-3. `runSearch()` の修正(R-01, R-03, R-04, R-06, R-07)
- 冒頭で `focusBefore` を取り、既存の abort の後に `const gen = ++searchGeneration;`。
- `document.title` 設定と既存の `#search-error` を隠す処理の位置で `resetResultsView()` → `showSearchLoading(true)`。最初の await より前に同期的に終える。
- `await api.get("/search")` の直後に `if (!isCurrentSearch(gen)) return;`(`redirect_url` 処理より前)。
- 1437 行目の `location.pathname === searchPath` を `isCurrentSearch(gen)` に置換。不要になった `searchPath` は削除。
- `await loadLabels()` の直後に `if (!isCurrentSearch(gen)) return;`(後続の `renderFacets`・chips・options bar・`restoreLostFocus`・`loadRelated`・`fess:search:after` を有効な検索だけにする)。
- catch の先頭に `if (!isCurrentSearch(gen)) return;`。既存の AbortError 処理は残す。
- エラー表示後、各分岐(invalid_request と、ネットワーク・サーバー・認証)で `restoreLostFocus(focusBefore)` を呼ぶ(R-07)。
- finally の条件 `currentSearchAbort.signal === signal` を `isCurrentSearch(gen)` に置換。`showSearchLoading(false)` の文字列は残す。

1-4. 補助 API の有効性確認(R-03, R-06)
- `loadPopularWords` / `loadResultsPopularWords` / `syncFavorites` / `loadRelated`: 冒頭で `const gen = searchGeneration;`。await 後、DOM を変える前(try 内と catch 内)で `if (!isCurrentSearch(gen)) return;`。
- `loadRelated` は signal による中断も残す。
- `loadLabels` は描画しないので変えない(確認は `runSearch` 側)。
- 取得順序と待つ・待たないは変えない(Q2)。

1-5. `export function cancelSearch()`(R-05)
- `searchGeneration++`、`currentSearchAbort` / `currentRelatedAbort` を abort、`showSearchLoading(false)`。結果の DOM は消さない(A-2)。

1-6. `app.js` の `showView()`(R-05)
- ループの前に `if (id !== "results-view") search.cancelSearch();`。`clearSearchState()` には手を入れない(責務分離、要件 §7)。

完了条件: 上記の変更がある。既存 `npm test` が A-8 のテスト以外すべて通る。`fess:search:after` の発火位置とローディング終了タイミングが変わっていない。
成果物: search.js / app.js の差分。

### フェーズ 2: テストの追加・更新(担当: code-implementer)

依存: フェーズ 1。方式: search.test.js の保留 Promise パターン(1661-1670 行目)で `api.get` を止め、応答前と応答後を分けて確認する。

| ID | ファイル | 方式・確認内容 |
|---|---|---|
| T-01 | results-lifecycle.test.js(新規) | 本物の `registerRoutes()` と search.js、index.html の home-view / results-view を mount。api.js はモック、router.js は jsdom で動けば本物、動かなければ register を捕まえて dispatch 相当で呼ぶ。`/?q=A` → `/` → `/?q=B`(保留)。B の結果画面が可視になった直後に `#results` が空、件数・ファセット・ページネーション・チップが空または非表示、`#search-loading` が表示。B 応答後は B だけ |
| T-02 | search.test.js | 初回検索・同画面再検索・ページネーション・ファセット(デスクトップ・モバイルのクローン)で応答を保留。保留中は前回の結果・件数・ページャー・ファセットが空。応答後は新結果のみ |
| T-03 | search.test.js | 前回が 0件(`#empty-state`)・部分結果(`#results-warning`)・失敗(`#search-error`)の状態から再検索し、保留中にそれぞれが非表示・空 |
| T-04 | search.test.js | 結果がある状態で新検索が正常 0件/部分結果。既存仕様どおりの表示で、前回のカード・ページャー・ファセットが残らない |
| T-05 | search.test.js | 結果がある状態で新検索が失敗(500 / NetworkError / invalid_request / auth_required)。現在のエラーのみ、`#results` は空、ローディング非表示、フォーカスが `#results-view` に移る、再検索が成功 |
| T-06 | search.test.js | A 保留 → B 開始 → B 返却 → A 返却(abort を無視するモック)。A が B の DOM・`state.offset`・URL・タイトルを変えない。`fess:search:after` は B の分だけ |
| T-07 | search.test.js + results-lifecycle.test.js | A 保留のまま `cancelSearch()`(結合ではトップのルート)→ A 返却。state・URL(1659 を A-8 のとおり修正)・タイトル・DOM・ローディング・エラーが変わらない。再入場時に古い結果が出ない |
| T-08 | search.test.js | 本検索返却後、`/labels`・`/related-queries`・`/related-content`・`/popular-words`・`/favorites` を保留したまま再検索または `cancelSearch()`。後から補助 API を返しても、古い関連検索・人気語・お気に入り・ファセット・`fess:search:after`・フォーカス移動が反映されない |
| T-09 | search.test.js | 古い検索の成功・失敗・finally が新検索の実行中/完了後どちらで起きても、ローディング・`#search-error`・結果を変えない(古い方を reject させる場合を含む) |
| T-10 | results-lifecycle.test.js | (1) 戻る・進む(popstate 相当)で別 q の結果 URL へ移ったとき前回分が同期的に消える (2) 直接 URL(初期 dispatch) (3) 同じ pathname で `/?q=A` 保留中に `/` のホームへ移り、A 応答後も `/` の URL に start・offset が書かれずホームのまま。条件なし `/search?num=10` からのトップリダイレクトも維持 |
| T-11 | search.test.js | 保留中は `#results` 内のリンク/ボタン、`#pagination`、`#facet-body`・`#facet-body-mobile` のアンカー、チップのボタンが存在せず、`#results-export` が非表示。完了後はファセットクリック・ページ送り・お気に入りが従来どおり動く |
| R-07 補足 | app.test.js | `showView` で results-view 以外を表示したとき `search.cancelSearch` が呼ばれ、results-view では呼ばれない |

完了条件:
- 上記のテストがある。
- `cd modules/fess/src/test/js && npm test` がカバレッジしきい値を含めて成功。
- 修正前のコード(フェーズ 1 を一時的に戻した状態)で T-01・T-02・T-06・T-07・T-08 の主要なものが失敗し、退行検出できることを1回確かめて記録する(差分は必ず元に戻す)。

### フェーズ 3: 静的テスト(担当: メインエージェント)

- `cd modules/fess && mvn test -Dtest=BundledBootstrapThemeTest` が成功すること。Java は変えないので `mvn formatter:format` は不要。

## 6. 実機確認フェーズ

ビルド・起動・停止はメインエージェントが `verify-fess` の手順で行う(`fess-dev.sh status` → `build` → `start`、ポート 8081、確認後に `stop`)。画面操作と観察は `fess-verifier` に依頼。8080 の Fess には触らない。データを変える操作(クロール等)は行わない。検索は既存の一般的な語を少数に絞り、同じ語を何度も検索しない。

遅延: playwright-cli の `run-code` で `page.route("**/api/v2/search**", …)` により保留・遅延・失敗(500 / 中断)させる。サーバー側は変えない。

| # | 操作 | 期待結果 |
|---|---|---|
| V-1 | 再現手順 1〜4: トップで A → トップへ → B(`/search` 保留) | 保留中はローディングのみ。A の結果・件数・ファセット・ページャー・関連検索・エクスポートが見えない(スクリーンショットと DOM 子要素数)。B 返却後は B だけ |
| V-2 | 再現手順 5: B を 500 / ネットワーク断 | エラーバナーのみ。A の結果なし。ローディング消滅。再検索が成功 |
| V-3 | 一瞬の表示の検出: MutationObserver か rAF ループで `#results` の子要素数を記録 | 結果画面が表示されている間、B 応答前に子要素 1 以上の記録がない |
| V-4 | 同画面内の再検索(ページ送り・ファセット・チップ削除)を遅延 | 検索中は前回結果が消えローディングのみ(Q1) |
| V-5 | A 保留のままトップへ戻り A を返す | トップの URL・タイトル・画面が変わらない。再検索で古い結果が出ない |
| V-6 | 戻る・進む、直接 URL | URL と結果が一致し、前回分が一時表示されない |
| V-7 | モバイル幅(375px)でオフキャンバスを開いたままファセット選択(遅延あり) | 開いたまま中身が空になり、結果到着で描き直し(Q3)。フォーカス喪失時にページ先頭へ飛ばない(従来との違いを記録) |
| V-8 | キーボード: ページャー・ファセットを Enter で操作 | 完了後フォーカスが件数行(0件のときは結果画面)へ。失敗時は結果画面へ |
| V-9 | 読み上げ順序: `aria-live` 領域(`#search-loading`・`#results-status`・`#search-error`・`#results-warning`)の変化を MutationObserver で時系列記録 | ローディング → 件数(またはエラー)の順。実スクリーンリーダーでの聞こえ方は自動確認できないため「未確認」とし、必要ならユーザーに依頼 |
| V-10 | コンソール | 新しいエラーなし |

完了条件: V-1〜V-10 の結果(スクリーンショットパス含む)と未確認項目を作業記録に残し、Fess を `stop` している。

## 7. レビューフェーズ

`code-reviewer` と `test-reviewer` を並列で実施する。
- 対象: search.js / app.js / search.test.js / app.test.js / results-lifecycle.test.js(いずれも `modules/fess` 配下の上記パス)
- 比較基準: 実装開始時に記録した `modules/fess` のコミット SHA と作業ツリーの状態
- 参照文書: 0000・0001・本プラン・フェーズ 1〜3 の作業記録
- code-reviewer の観点: すべての await・catch・finally・補助 API で世代を確認しているか / 初期化で検索条件・入力欄・URL を壊していないか / `cancelSearch` の呼び出し漏れ / 既存挙動(ローディング終了タイミング、`fess:search:after`、二重送信対策、error-meta ルート)の退行
- test-reviewer の観点: 応答前後の両方を確認しているか / T-01〜T-11 の漏れ / A-8 で直したテストの意図

## 8. レビュー指摘への対応

- Critical / Important: code-implementer に差し戻して修正し、指摘したレビュアーで再レビュー。両方が「指摘なし」か Critical / Important がすべて解消するまで完了としない。
- Suggestion / Nitpick: メインエージェントが対応要否を判断し、理由を作業記録に残す。
- 画面挙動に関わる修正は、実機確認の該当項目をやり直す。

## 9. タスクレビューフェーズ

実施する(`task-reviewer`)。理由: 実装・テスト・実機確認・レビューの複数フェーズにまたがり、R-01〜R-07 と T-01〜T-11 の対応漏れを確認する必要があるため。レビューフェーズの完了と作業記録作成の後に実行。Critical / Important は該当工程へ差し戻し、再度 `task-reviewer` でレビューする。

## 10. テスト方針

- 単体・結合: vitest + jsdom。保留 Promise で検索中と完了後を分ける。`npm test` 全体(カバレッジしきい値含む)。
- 静的: BundledBootstrapThemeTest。
- 実機: verify-fess + playwright で V-1〜V-10。
- 記録: R-01〜R-07 と T-01〜T-11 の対応表と結果を作業記録に残す。

## 11. リスクと対策

| リスク | 対策 |
|---|---|
| 初期化で静的な要素まで消す | 対象は R-02 の ID に限る。それぞれ検索後に描き直されることを code-reviewer で確認(例: `#popular-words` は `loadPopularWords` で再描画) |
| 検索中に件数行が消え、読み上げ・スクロール位置が変わる | V-8・V-9 で確認。Q1 による仕様変更として記録 |
| モバイルのオフキャンバスでクローン消去後のフォーカス | V-7 で確認。従来も描き直しでクローンを置換していたので差は小さい見込み |
| `showView` が search.js に依存し app.test.js に影響 | モックに `cancelSearch` を追加 |
| BundledBootstrapThemeTest の文字列検査が通らなくなる | `showSearchLoading(true/false)`・`loadRelated(state.q` の文字列を残し、フェーズ 3 で確認 |
| カバレッジしきい値割れ | 新分岐を通すテストを追加し `npm test` で確認 |

ロールバック: 変更は search.js・app.js とテストに閉じる。コミットしないため `git checkout -- <ファイル>`(新規テストは削除)で戻せる。

## 12. 未解決事項

- スクリーンリーダーでの実際の読み上げ(V-9)は自動では確認できない。DOM 変化の順序を確認したうえで「未確認」とし、必要ならユーザーに依頼する。
