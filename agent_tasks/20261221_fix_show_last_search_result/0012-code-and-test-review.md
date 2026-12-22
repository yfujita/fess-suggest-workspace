# 0012 レビュー(code-reviewer / test-reviewer)の結果と対応

## 実施内容

`code-reviewer`(search.js・app.js)と `test-reviewer`(テスト 8 ファイル)を並列で実施した。比較基準は `modules/fess` HEAD `fda6bca258715af0749e72b247fc6dacba5aa440` に対する作業ツリー(未コミット)。参照文書は 0000〜0011。レビュアーはコード・テストを修正していない。

## code-reviewer の結果: 承認可(Critical 0 / Important 0)

確認済みで問題なしとされた主な項目:
- 検索世代の確認が、本検索の await 直後(`redirect_url` より前)、`loadLabels` の後、catch の先頭(`fess:auth:required` より前)、finally、`loadRelated`(成功・失敗の両方)・`loadPopularWords`・`loadResultsPopularWords`・`syncFavorites`、`addFavorite`、タグエディタのすべてに入っている。
- `resetResultsView()` は R-02 の ID を網羅し、検索条件・入力欄・URL・`state.offset`・`#search-loading`・通知・パネルの枠・イベントリスナーに触れない。`d-none` を付けた要素はすべて再表示の経路がある。
- `cancelSearch()` は `showView()` のみから呼ばれ、ホーム・プロフィール・詳細検索・ヘルプ・チャット・キャッシュ・エラー・error-meta・ログインゲート(`showView("")`)・ログアウトのすべてで呼ばれる。結果画面に入る経路では呼ばれない。
- `closeMobileFacetPanel()` は、パネルなし・閉じている・Bootstrap なしで安全。`showing` でも hide() が効く。パネルを再び開く経路なし。
- 既存挙動(ローディング終了のタイミング、`fess:search:after` の発火位置、REPEAT_SUBMIT_MS、error-meta、`redirect_url`)は不変。完了時の `renderOptionsBar()` 削除(S-01)は妥当。保証範囲(0003 I-03・0004 S-02)はコメントと一致し、api.js は不変。
- 差分の規模: search.js +128/−16(その後 +1)、app.js +2。複雑さは変更に見合う。

### 指摘と対応

| 指摘 | 重要度 | 対応 |
|---|---|---|
| 1. パネルを閉じる途中(約 0.3 秒)に応答が届くと、Bootstrap 5.3.9 が閉じ終わりに「開くボタンが見えていればフォーカスを戻す」処理(vendor/bootstrap/bootstrap.min.js)で、`restoreLostFocus()` が `#results-status` へ移したフォーカスを開くボタン(`renderFacets()` が再表示済み)へ移し直す。0008 の「開くボタンは隠れているため戻らない」は、応答が 0.3 秒より遅いときにしか成り立たない | Suggestion | **許容(コードは変更しない)。** Bootstrap 標準の戻り先で害は小さく、キーボード操作は続けられる(0011 の実機でも、応答が速い回に開くボタンがフォーカスを持つ観察があった)。0008 の記述を、「応答が閉じるアニメーション(約 0.3 秒)より速ければ、フォーカスは開くボタンへ戻る。遅ければ `results-status`(失敗・0 件は `results-view`)」と読み替える。利用者が 0.3 秒以内に検索欄へ入力し始めた場合にフォーカスを奪う可能性は推測で、実機では未確認 |
| 2. パネルを開いたまま結果画面を離れる(例: ブラウザの戻るでトップへ)と、`#facetOffcanvas` が `show` のまま残り、バックドロップと body のスクロール禁止が残るおそれ。変更前からある問題(推測。実機では未確認) | Suggestion | **本タスクでは対応しない。** 本タスクが原因ではなく、要件(§4.3 対象外・「要件にない機能を追加しない」)の範囲外。対応するなら `cancelSearch()` で `closeMobileFacetPanel()` を 1 行呼ぶだけ(関数は用意済み)。**別タスクの候補としてユーザーに報告し、範囲に入れるかの判断を仰ぐ** |
| 3. 失敗時は、現在の条件で決まるフィルター解除の操作(`#active-chips`・`#facet-body`・`#facet-toggle-wrap`)も隠れたままになり、ファセットの選択が原因で失敗した場合、その画面では選択を外せない。チップは `state` だけから作られ、応答に依存しない | Suggestion | **対応しない。** 要件 §6(失敗時は前回分を非表示、現在のエラーのみ)・R-04 に合致し、ヘッダーからの再検索もできる。チップを失敗時にも出すのは仕様の追加になるため、必要ならユーザー判断。後述の報告に載せる |
| 4. `#similar-doc-banner` の隠し方が `renderSimilarDocBanner()` の隠す処理と重複(search.js:1472-1478、重複元 1029-1032) | Nitpick | 対応しない(`renderSimilarDocBanner()` は新しい検索の collapse group で表示してしまうため、reset では使えない。0005 の判断)。小関数への切り出しは任意で、今回は見送る |
| 5. `closeMobileFacetPanel` のコメント「always the case on desktop widths」が厳密でない(モバイル幅で開いたまま広げた場合) | Nitpick | **対応する**(コメントの語を「normally」に弱める。動作は不変) |

## test-reviewer の結果: 承認可(Critical 0 / Important 1)

- 既存テストの削除・弱体化・skip 追加なし(`git diff` の削除行は import 1 行のみ)。T-01〜T-11・X-01〜X-03 はキーボード操作(T-11 の一部。jsdom では不可で、実機 V-8 で確認済み)を除いて網羅。応答前(保留中)と応答後の両方を、前提(前回の画面が描かれていること)の確認付きで検証しており、空振り対策が行き届いている。results-lifecycle.test.js は本物の app.js・router.js・search.js で `history.back()` / `forward()` まで通している。
- A-8 の修正は意図を保つ。旧 T-02 の `show` 維持→「検索開始時に閉じる」への置換は、今回の差分内の未コミットテストの置換で、アサーションを弱めていない。退行検出の記録(0006・0009・0011)はすべて AssertionError。
- 実行: 追加・変更した 4 ファイルで 596 件成功 / 1 件スキップ(既存)。`--sequence.shuffle` で 15 シード実行して、今回追加したテストの失敗なし。失敗したのは既存の順序依存(search.test.js の `attach` 系、app.test.js の `errorMetaConsumed` のモジュール状態)で、HEAD でも同程度出る(悪化していない)。通常順では全件成功。

### 指摘と対応

| 指摘 | 重要度 | 対応 |
|---|---|---|
| T-1. 補助 API の「遅延した失敗」が未検証。T-08 の補助 API テストはすべて「遅れて成功する」ケースで、`fail("/related-queries" …)`・`fail("/labels" …)` がない。古い A の `/related-queries` が遅れて失敗すると、`loadRelated` の catch が B の関連表示を消す。catch 内の `if (!isCurrentSearch(gen)) return;` を外しても現行テストは通る(推測) | **Important** | **対応する(テスト追加)。** A を返し `/related-queries` を保留したまま B を開始して B の関連検索を表示 → A の `/related-queries` を失敗させ、B の内容のままであることを確認。`/labels` の失敗 ×(再検索・離脱)も追加 |
| T-2. `cancelSearch()` が進行中のリクエストを abort することを検証していない(モックは AbortSignal を無視する) | Suggestion | **対応する。** `/search` の呼び出しの `signal.aborted` が `cancelSearch()` 後に true になること、related の signal も |
| T-3. `#current-filters`(と `#results-meta`)の初期化が実質検証されていない。状態に sort 等がなく `renderCurrentFilters` がバッジを作らないため、`childNodes.length === 0` が常に真 | Suggestion | **対応する。** `showPreviousSearch` で `_state.sort` を設定し、`#current-filters` にバッジがあることを前提確認に加える。`#results-meta` は成功時に意図的に空のため、前提確認の対象外であることをコメントで明記 |
| T-4. R-02 の「初期化してはいけないもの」の確認が薄い(`#query`・`#contentQuery`・各 select の値、URL、`#search-loading`・`#facetOffcanvas` の枠、`#options-bar` が新しい条件で描かれること)。過剰に消す退行を保留中の確認で拾えない | Suggestion | **対応する。** ページ送り・ファセットの保留中に、`#query` の値、`#numSearchOption` の値、`location.search`、`#options-bar` の子要素が 0 でないことを確認 |
| T-5. 古い応答の `redirect_url` が未検証(世代確認を `location.replace` の後ろに動かしても検出できない。離脱後に古い A が外部サイトへ強制移動させるのは最悪の副作用) | Suggestion | **試みる。** jsdom の `location.replace` を差し替えて、離脱後の A の応答で `replace` が呼ばれないことを確認する。実現できなければ、本記録に「未検証」と明記する |
| T-6. モックの `hide` が `show` / `showing` を同期的に外すことを、本体の挙動の確認として使っている(`classList.contains("show")).toBe(false)` はモックの振る舞いの確認になる。実機では `hiding` のアニメーション中、約 0.3 秒パネルが残る) | Suggestion | **対応する(軽微)。** 本体の責務の確認は `hide` の呼び出し回数(1 回)と `show()` が呼ばれないことに絞り、class のアサーションは補助であることをコメントで明記 |
| T-7. ヘルパー・後始末の細かい点: `holdRequests()` の戻り値名 `api2`、T-07 の不要な即時関数、`T-11: once the answer is in…` の後始末(`api.post.mockImplementation`)を `afterEach` へ | Nitpick | `T-11` の後始末の `afterEach` への移動のみ対応。他は見送る(既存パターンの踏襲、害なし) |
| T-8. results-lifecycle.test.js:249-259 のタイトル確認は、本体が応答後にタイトルを書かないため、現状では退行を検出できない(将来の保険) | Nitpick | 許容(0006 に記載のとおり) |

## 未検証・未対応として残る事項

- スクリーンリーダーでの聞こえ方、実機のモバイル端末でのタッチ操作、WebKit・Firefox(Chromium のみ確認)、8080 の旧挙動との対比。
- 実機で再現できなかった項目(`#results-export`、関連検索・関連コンテンツ・人気語、部分結果・権限警告)は単体テストで確認。
- フォーカスの観察(上記指摘 1)、パネルを開いたまま離脱した場合のバックドロップ(上記指摘 2)は推測で、実機未確認。

## 次にやること

1. テストの追加(T-1〜T-6、T-7 の一部)と、コメントの語の修正(Nitpick 5)。
2. `npm test`・`BundledBootstrapThemeTest` の再実行(本番コードはコメントのみの変更)。
3. 指摘したレビュアー(test-reviewer)による、追加テスト部分の再レビュー(Important の解消確認)。
4. タスクレビュー(task-reviewer)。
