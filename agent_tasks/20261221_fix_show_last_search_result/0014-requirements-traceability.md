# 0014 要件・テスト・実機確認の対応表(完了時点の記録)

task-reviewer の指摘 I-1(STATUS.md の不一致)・I-2(R-01〜R-07 と T-01〜T-11 の対応・結果をまとめた記録がない)、S-2〜S-4、N-1 に対応する。0006・0012・0013 は書き換えない。**0006 の T-02 の説明(「保留中もオフキャンバスの `show` が維持される」)は、0008・0009 で置換されて古い。T-02・T-11 のモバイルパネルに関する内容は、本書の表を正とする。** 実装・テスト・確認の根拠は、0005〜0013 を参照する。

## 現行プランと承認

- 現行プランは **0002 + 0003 + 0004 + 0008**(食い違いは後の番号を優先)。0003・0004 の本文の「状態: ユーザー承認待ち」は、作成時点の記述で、**2026-12-22 にユーザーが 0002 + 0003 + 0004 を承認した**(V-12b の補足「既存データで作りにくければ、ヒットしない検索語と有効なフィルターを含む URL、または Playwright のレスポンス制御で再現する。プランの再改訂は不要」を含む)。
- 0008(Q3 の変更: 検索開始時にモバイルのファセットパネルを閉じる)は、実機確認(0007)の指摘を受けて、ユーザーに選択式で確認し、「検索開始時にパネルを閉じる(Recommended)」の回答を得て確定した。
- 0010・0011 の `showing` 状態の修正は、0008 の仕様の取りこぼしの修正で、仕様の変更ではないため、ユーザー確認なしで行った(理由は 0010)。

## 要件 R-01〜R-07 の対応

| 要件 | 実装(modules/fess/src/main/webapp/themes/bootstrap/assets) | 単体・結合テスト | 実機確認 |
|---|---|---|---|
| R-01 検索開始時の表示の初期化 | `runSearch()` の最初の await より前に `resetResultsView()`(search.js 1516 行付近)。同じ条件の再実行も同じ初期化 | T-01〜T-04 | V-1・V-3(結果画面が可視になった最初の記録で `#results`=0)・V-4・V-6 |
| R-02 初期化・非表示の対象 | `resetResultsView()` が R-02 の ID を網羅。検索条件・入力欄・URL・`state.offset`・`#search-loading`・通知・パネルの枠・イベントリスナーは対象外 | T-02・T-03(前提確認付き)、0013 の T-3(`#current-filters`)・T-4(保たれるもの) | V-1・V-4。実機で再現できなかった項目(`#results-export`、関連検索・関連コンテンツ・人気語、部分結果・権限警告)は単体テストで確認 |
| R-03 ローディングと完了時の表示 | 既存の `#search-loading` を利用。ローディングを消すタイミング、`fess:search:after` の発火位置は不変。補助 API は待たず世代確認のみ追加 | T-02〜T-04、T-08 | V-1・V-9(DOM の変化順: ローディング → 件数。聞こえ方は未確認) |
| R-04 検索失敗時の表示 | 既存のエラー分類・メッセージを維持。失敗時に `restoreLostFocus(focusBefore)` を追加 | T-05(500 / NetworkError / invalid_request / auth_required) | V-2・V-11'・V-8(失敗時のフォーカスは `results-view`) |
| R-05 画面離脱時の無効化 | `cancelSearch()`(世代を進め abort)を `showView()` から結果画面以外へ移るときに呼ぶ。pathname 判定を廃止 | T-07・T-10、app.test の `showView` → `cancelSearch`、0013 の T-2(abort)・T-5(`redirect_url`) | V-5 |
| R-06 検索間の競合防止 | 検索世代(`searchGeneration`)。本検索の await 後・`loadLabels` 後・catch・finally・補助 API 4 種・`addFavorite`・タグエディタで確認 | T-06・T-08・T-09、X-01〜X-03、0013 の T-1(補助 API の遅延した失敗) | V-5(`/api/v2/labels` を保留して世代チェックを確認)・お気に入りの 401 → トップでモーダルなし |
| R-07 既存機能・アクセシビリティ | 既存の挙動・既存テストを維持(`git diff` の既存テスト削除は import 1 行と user-tags の 1 行のみ) | 既存テスト全件 + T-10・T-11 | V-6(戻る・進む・直接 URL)・V-8(キーボード)・V-13'(フォーカス)。スクリーンリーダーの聞こえ方は未確認 |

## テスト要件 T-01〜T-11 の対応と結果

単体・結合は `modules/fess/src/test/js/themes/bootstrap/` 配下。最終結果は `NODE_OPTIONS=--no-webstorage npm test` で 30 ファイル成功、**1504 件成功 / 1 件スキップ**(既存)。

| ID | 単体・結合テスト(ファイル > describe) | 実機確認 | 結果 |
|---|---|---|---|
| T-01 | results-lifecycle「T-01: top → search A → top → search B」(成功・失敗の 2 件)、search.test「a new search from the results page…」 | V-1・V-3 | OK |
| T-02 | search.test「a search in flight shows nothing of an earlier one」(初回・再実行・ページ送り・デスクトップのファセット・モバイルのクローンのファセット・チップ削除)。**0009 の置換後: モバイルのファセットは「検索開始時にパネルが閉じる(hide 1 回)・結果到着後に再び開かない」を確認する**。0013 の T-4 で、保留中に検索条件・入力欄・URL・オプションバーが保たれることを追加 | V-4・V-7' | OK |
| T-03 | search.test「what follows an earlier search…」(前回 0 件 / 部分結果 / 失敗から再検索) | — | OK(部分結果は実機未再現) |
| T-04 | 同(結果あり → 正常 0 件、→ 部分結果、→ ヒットなしの部分結果) | V-12a・V-12b'(0 件) | OK |
| T-05 | 同(結果あり → 500 / NetworkError / invalid_request / auth_required) | V-2・V-11' | OK |
| T-06 | search.test「a search that is no longer wanted」(A が B より後に応答、B 保留中に A が応答) | — | OK |
| T-07 | search.test(`cancelSearch` 後の A の応答)、results-lifecycle「T-07」 | V-5 | OK |
| T-08 | search.test「T-08: the steps after the main answer」(8 件)+ 0013 の遅延した失敗(`/related-queries`・`/related-content`・`/labels`)と abort | V-5(`/api/v2/labels` を保留) | OK |
| T-09 | search.test「T-09」(5 件) | — | OK |
| T-10 | results-lifecycle「T-10」(本物の `history.back()` / `forward()`、トップへ戻る、直接 URL、同じ pathname、条件なし URL のリダイレクト) | V-6 | OK |
| T-11 | search.test「nothing of the earlier search to click」「once the answer is in, paging, facets and favorites work」+ モバイルパネルの describe(`showing` を含む)。**キーボード操作は jsdom で再現できない** | V-7'・V-8(Enter)・V-11'・V-12b'・V-13'・連続操作 | OK(キーボードは実機 V-8 で確認) |
| X-01〜X-03 | search.test「the login modal after a result-card action」、user-tags.test「tag editor — the login modal after the search moved on」、search.test「X-03: fess:auth:required」 | お気に入り → トップ → 401 でモーダルなし | OK |

## 未確認・未対応事項(完了時点)

- スクリーンリーダーでの聞こえ方(V-9。DOM の変化順のみ確認)、実機のモバイル端末(タッチ操作・ソフトウェアキーボード)、WebKit・Firefox(実機は Chromium のみ)、8080 の旧挙動との対比(8080 が停止中。修正前相当でのテスト失敗 68 件で補っている)。
- 0008 の「閉じるとき、開くボタンは隠れているためフォーカスは戻らない」は、**応答が閉じるアニメーション(約 0.3 秒)より速いときは成り立たない**(0012 の指摘 1)。そのとき Bootstrap の標準の戻り先として、フォーカスが開くボタンへ戻る(0010 の連続操作で、応答が速い回に開くボタンがフォーカスを持つ観察がある)。害は小さく、許容。利用者が 0.3 秒以内に検索欄へ入力し始めた場合の影響は推測で未確認。
- 0008 の 1-8 の後に再実施していない実機確認: V-6(戻る・進む)・V-8(キーボード)・V-9(読み上げ順序)。`closeMobileFacetPanel()` はデスクトップ幅ではパネルに `show` / `showing` がなく何もしないため影響は小さいと判断した(推測)。モバイル幅でのフォーカスは V-13'(0010・0011)で確認済み。
- ユーザー判断待ち(完了には影響せず、既定は「対応しない」。0012): (1) パネルを開いたまま結果画面を離れた場合のバックドロップ・スクロール禁止の残留の可能性(変更前からある問題。推測で実機未確認。`cancelSearch()` で `closeMobileFacetPanel()` を 1 行呼べば直せる)、(2) 検索失敗時に、チップ・ファセットなどのフィルター解除操作を出すか(要件 §6・R-04 には合致)。
- 既存の順序依存テスト(`--sequence.shuffle` で失敗する `attach — wiring…`、app.test.js の `errorMetaConsumed`)は HEAD にもあり、今回の変更で悪化していない。本タスクの対象外。
- `npm test` は Node 25 の標準 `localStorage` の問題で `NODE_OPTIONS=--no-webstorage` が要る(本変更とは無関係)。
- `#current-filters` は `index.html` で最初から `d-none` で、`renderCurrentFilters()` も外さないため、実画面では常に非表示(既存の挙動)。

## 作業記録の細部の訂正(N-1)

- 0012 の「0011 の実機でも、応答が速い回に開くボタンがフォーカスを持つ観察」は、正しくは 0010 の連続操作の観察。
- 0013 の「search.test.js 累計 +1090 行」は、実測 +1092 行(`git diff --numstat`)。
- 検証値(最終): `npm test` 1504 件成功 / 1 件スキップ、カバレッジ Statements 92.34 / Branches 82.34 / Functions 92.36 / Lines 94.18。`BundledBootstrapThemeTest` 136 件成功(0013 時点)。本番コードの差分は search.js +128/−16 と app.js +2(`git diff --numstat`)。api.js・index.html は変更していない。コミットはしていない(HEAD は fda6bca25 のまま)。

## 次にやること

- ユーザーに完了を報告する(上記のユーザー判断待ち 2 点を添える)。
