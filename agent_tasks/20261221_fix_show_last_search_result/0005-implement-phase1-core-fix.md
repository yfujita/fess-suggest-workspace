# 0005 フェーズ 1: 本体の修正(search.js / app.js)

## 実施内容

`code-implementer` が、現行プラン(0002 + 0003 + 0004)のフェーズ 1(1-1〜1-7)を実装した。メインエージェントが差分(`git diff`)を確認した。テスト・api.js・index.html は変更していない。コミットしていない。

比較基準(レビュー用): `modules/fess` HEAD = `fda6bca258715af0749e72b247fc6dacba5aa440`、開始時の作業ツリーはクリーン。

## 変更ファイル

`modules/fess/src/main/webapp/themes/bootstrap/assets/`
- `search.js`(`git diff --stat`: 128 行変更、挿入約 112 / 削除約 16。変更前 2936 行)
- `app.js`(+2 行。変更前 746 行)

## 変更の要点(プラン項目との対応)

| 項目 | 内容 |
|---|---|
| 1-1 検索世代 | `searchGeneration` と `isCurrentSearch(gen)` を追加。直上のコメントに、世代で無効化する範囲・しない範囲を記載(I-03・S-02) |
| 1-2 `resetResultsView()` | 非公開。R-02 の DOM を初期化し、`#queryId`・`#rt`・`state.highlightParams` を空にし、`renderOptionsBar()` を呼ぶ。検索条件・入力欄・URL・`#search-loading`・オフキャンバスの枠には触れない。`#similar-doc-banner` は `renderSimilarDocBanner()` を使わず、クラス操作で直接隠す(同関数は新しい検索の collapse group で表示してしまうため) |
| 1-3 `runSearch()` | `const gen = ++searchGeneration;`。冒頭の `#search-error` を隠す処理を `resetResultsView()` に置換し、最初の await より前の同期区間で実行。`api.get` 直後と `loadLabels` 直後に世代確認。catch 先頭に世代確認(AbortError 処理はその後)。finally は `isCurrentSearch(gen)`。pathname 判定と `searchPath` を削除。エラー表示後に `restoreLostFocus(focusBefore)`。完了時の `renderOptionsBar()` と、成功時の `#search-error` を隠す処理を削除(S-01。開始時の reset で必ず隠れるため) |
| 1-4 補助 API | `loadPopularWords`・`loadResultsPopularWords`・`loadRelated`・`syncFavorites` で、冒頭に世代を取得し、await 後(`loadRelated` は catch 内も)の描画前に確認。`loadRelated` の signal 中断は残す |
| 1-5 `cancelSearch()` | export。世代を進め、`currentSearchAbort`・`currentRelatedAbort` を abort し、`showSearchLoading(false)`。結果の DOM は消さない |
| 1-6 `showView()` | `if (id !== "results-view") search.cancelSearch();` を先頭に追加 |
| 1-7 カード由来のモーダル | `addFavorite` は `isAuthError(e) && isCurrentSearch(gen)` のときだけ `showLoginModal()`。`buildTagEditor` は冒頭で世代を取得し、`fail` を `isCurrentSearch(gen)` のときだけ `error.set(tagFailMessage(e))` にする。`isConnected` は使っていない(0004) |

## メインエージェントの確認

- `git diff` を読み、プランどおりの変更であることを確認した。
- 初期化で付ける `d-none` は、HTML の初期状態(`#results-popular-words`・`#active-chips`・`#current-filters`・`#results-warning`・`#similar-doc-banner`・`#empty-state`・`#subfooter` はいずれも初期から `d-none`)と同じで、描き直す側(`renderPopularWords` が `d-none` を外す、など)が従来どおり再表示する。
- `#current-filters` は HTML で常に `d-none`、`renderCurrentFilters()` も外さないため、実質は子要素を消すだけ(実装者の報告どおり)。

## `npm test` の結果

`cd modules/fess/src/test/js && npm test`: 46 件失敗 / 1360 件成功 / 1 件スキップ。内訳:

1. **環境起因の 9 件(本変更と無関係)**: admin.test.js「Logout from the header」3 件、router-logout.test.js 6 件。`localStorage.clear is not a function`。Node v25.2.1 の標準 `localStorage` が jsdom のものを覆うため。変更前(stash)でも同じ 9 件が落ちる。メインエージェントが `NODE_OPTIONS=--no-webstorage` を付けて router-logout.test.js を実行し、6 件が通ることを確認した。**以降の `npm test` はこの指定付きで実行する。**
2. **想定した 1 件(A-8)**: search.test.js:1659「leaves another view's URL alone when the response lands after the user navigated away」。pathname 判定の廃止による。フェーズ 2 で `cancelSearch()` を呼ぶ形に直す。
3. **想定外の 37 件**: search.js をモックするテストのモックに `cancelSearch` がなく、`showView` が `search.cancelSearch()` を呼んだ時点で例外になる。app.test.js 32 件、logout-login-required.test.js 3 件、logout-optional-login.test.js 1 件。実装者が 4 ファイル(上記 3 つと logout-flow.test.js)のモックに `cancelSearch: vi.fn()` を一時追加して再実行し、失敗が上記 1・2 の計 10 件だけになることを確認した(追加は戻してある)。これらのテストが完了時の `renderOptionsBar()` 呼び出しや、切り離された DOM の操作に依存している様子はなかった。

カバレッジしきい値の判定は、失敗があるため出力から確認できていない。フェーズ 2 で確認する。

## 判断・理由

- 成功時の `#search-error` を隠す処理を削除した: 開始時の reset で必ず隠れ、古い検索は世代で止まるため(プランの「重複は reset に寄せる」)。
- `renderOptionsBar()` の完了時削除(S-01)は、既存テストに影響がなかった。

## 未対応事項・次にやること

- フェーズ 2: テストの追加・更新(T-01〜T-11、X-01〜X-03、app.test.js の `showView` → `cancelSearch` のテスト)。search.js をモックする 4 ファイル(app.test.js、logout-login-required.test.js、logout-optional-login.test.js、logout-flow.test.js)のモックに `cancelSearch: vi.fn()` を追加する。search.test.js:1659 を直す(A-8)。
- フェーズ 3: BundledBootstrapThemeTest(mvn は未実行)。
- 実機確認、レビュー、タスクレビュー。
