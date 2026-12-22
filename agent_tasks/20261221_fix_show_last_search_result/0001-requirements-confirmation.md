# 0001 要件確認(確定した要件)

## 実施内容

- `requirements-clarifier` で 0000 を実コード(modules/fess、コミット 15902471b)と突き合わせ、不明点を洗い出した。
- 設計に影響する3点をユーザーに確認し、回答を得た。回答はすべて推奨案どおりで、新たな曖昧さは出なかったため、`requirements-clarifier` の再呼び出しは省略した(メインエージェントが回答を反映して確定とした)。
- 0000 は書き換えていない。

## 確定した回答

| ID | 論点 | 回答 |
|---|---|---|
| Q1 | ページ送り・ファセット・チップ削除など、同じ結果画面内の再検索 | すべての再検索で、検索中は前回の結果を隠してローディングのみを見せる(R-01・§6 のとおり)。`runSearch()` の冒頭で一括初期化する |
| Q2 | ローディングの終了タイミング | 現状を維持する。本検索 + `loadLabels` + ファセット描画が終わったら消す。関連検索・関連コンテンツ・人気語・お気に入り同期は待たない |
| Q3 | モバイルのファセット(オフキャンバス)を開いたままファセットを選んだ場合 | 開いたまま中身を空にし、結果到着で描き直す。オフキャンバスの開閉には手を入れない |

## 実コード調査で確定したこと(質問不要)

- 結果画面のルートでは必ず `runFromUrl()` が呼ばれ、条件なしならトップへリダイレクト、それ以外は `runSearch()` が呼ばれる(app.js:540-551, search.js:1976-1986, 2005)。`runSearch()` 冒頭の同期初期化で、入場時(T-01/T-10)もカバーできる見込み。
- `showView()` による結果画面の可視化(app.js:23)は `runFromUrl()` より前に同期的に走るが、描画は同期処理の終了まで起きないため、同じ同期処理内で初期化すれば古い結果は描画されない見込み(最終的に実機で確認)。
- 既存の無効化の仕組み: `currentSearchAbort` / `currentRelatedAbort`(search.js:1408-1413)、finally での signal 比較(1502)、AbortError の握りつぶし(1477)。
- 無効化されていない処理: `loadLabels`、`loadPopularWords`、`loadResultsPopularWords`、`syncFavorites`(search.js:2184, 2560, 2578, 2685)。signal も有効性確認も持たない。
- `clearSearchState()` は abort しない(2861-2890)。1437 行目は pathname のみで離脱判定しており、R-05 に反する。
- `fess:search:after` は本検索の直後(補助 API を待たず)に発火する(1475)。リポジトリ内に受信側はない。
- R-02 の DOM ID はすべて index.html の `#results-view` 内(196-287)。`#popular-words` は `#empty-state` の中。
- 失敗時(catch)は `restoreLostFocus` が呼ばれない。開始時に初期化するとフォーカスが body に落ちるため、R-07 の対応が必要。
- テスト基盤は vitest + jsdom(api.js・router.js をモック)。search.test.js には保留 Promise で `api.get` を待たせるパターンが既にある。T-02〜T-09・T-11 は既存基盤で実現可能。app.test.js は search.js をモックしているため、T-01/T-10 は本物の app.js ルートと search.js を組み合わせた新規テスト、またはブラウザ確認が必要。`npm test` にはカバレッジしきい値がある。JS テストは Maven ビルドに含まれない。

## 設計・プランの前提(質問しないと決めた事項)

- 初期化は `runSearch()` 冒頭に、共通の処理1つとして置く。`clearSearchState()` は検索条件のリセットに限り、離脱時の無効化(abort と検索世代の更新)は別関数に分けてトップのルート等から呼ぶ。
- 検索の有効性は「検索世代(トークン)」で判定し、await の後・catch・finally・補助 API 描画前に毎回確認する。1437 行目の pathname 判定も置き換える。
- 補助 API は有効な検索に属するときだけ描画する。取得順序と待つ・待たないは現状のまま。
- 失敗時も `restoreLostFocus` を呼び、エラー表示か `#results-view` にフォーカスを戻す。新しい UI は追加しない。
- 既存の二重送信対策(REPEAT_SUBMIT_MS 等)は維持する。
- `fess:search:after` の発火タイミングは現状どおり。無効化された検索からは発火させない。
- テスト構成: search.test.js に保留 Promise のテストを追加(T-02〜T-09, T-11)/ T-01・T-10 は本物の app.js(registerRoutes)と search.js を組み合わせた新規 vitest / 実機は verify-fess + playwright のレスポンス遅延 / `npm test` 全体(カバレッジ含む)、index.html を変えた場合は BundledBootstrapThemeTest。

## 未対応事項・次にやること

- 検索中に前回の件数行が消えることでの、スクリーンリーダーの読み上げ順序は実機確認で見る。
- planner でプランを作成し、ユーザーの承認を得る。
