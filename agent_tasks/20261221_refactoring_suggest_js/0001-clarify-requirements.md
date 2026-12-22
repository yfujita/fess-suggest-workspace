# 0001 要件確認

日付: 2026-12-21
工程: 要件確認(`requirements-clarifier` による洗い出し → ユーザー確認 → 再確認で `REQUIREMENTS_READY`)

## 実施した作業の概要

- `0000-requirements-definition.md` と実コード(modules/fess HEAD=`2ce50b4ca`。要件の調査対象コミットと一致)を突き合わせ、不明点・矛盾・不足を洗い出した。要件 4 章の行番号・関数対応表は実コードどおりで、大きな矛盾はなかった。
- 要件定義 6.2 で「実装前に合意」とされた D-01・D-02 と、実機確認の環境をユーザーに確認した。
- 回答を反映して再確認し、新たにユーザーへ聞くべき点がないことを確認した。

## ユーザーの回答(確定)

| ID | 質問 | 回答 |
|---|---|---|
| Q1 (D-01) | blur 後に通常候補を閉じるまでの待ち時間 | 全画面で 150 ms に統一 |
| Q2 (D-02) | 通常候補を閉じるときの DOM の扱い | 全画面で候補 DOM を削除する方式に統一 |
| Q3 | 実機確認の環境 | verify-fess で現在のソースから 8081 をビルド・起動して確認 |

## 確定した要件

要件定義 R-01〜R-08、6.1 の画面差、T-01〜T-14、9 章の完了条件をそのまま採用する。以下を確定事項として追加する。

- **D-01**: blur 後に通常候補を閉じるまでの待ち時間は全画面で 150 ms。
- **D-02**: 通常候補を閉じるとき(blur・Escape・候補 0 件・確定・送信・離脱)は全画面で候補 DOM を削除する。あわせて `aria-expanded="false"`、`aria-activedescendant` の除去、選択状態の破棄を行う。ルート変更時の閉じ処理もこの処理に一本化する。
- **D-03**: 全対象画面で、フォーム送信・画面離脱後はデバウンス中・通信中の取得を無効化する(現状はヘッダーのみ)。
- **D-04**: ラベル条件を送るのはヘッダーのみ(現状維持)。
- **R-03 補足**: blur の遅延処理が再フォーカス後の新しい候補を閉じないようにする(現状は無条件で閉じるため挙動の修正)。
- API エラーは現状どおり黙って無視し、通常の検索を妨げない。

画面差(6.1)は維持し、設定やコールバックで表す。共通処理に画面 ID による分岐を増やさない。

| 項目 | ヘッダー | トップ | 詳細検索 |
|---|---|---|---|
| 候補確定時 | 検索実行 | 検索実行 | 入力値への反映のみ |
| lang | `state.lang` | `#langSearchOption` の選択値 | 詳細検索の言語選択 |
| label | `state.fields.label` | 送らない | 送らない |
| 空欄時の検索履歴 | 対応 | 対応 | 対応しない |

条件はリクエスト送信時点の値を読む。

## 実コードから確定した事項(ユーザーへの確認は不要)

- **配信構成**: `index.html` が読み込むのは `app.js`(`type="module"`)のみで、他は相対パスの ES import。`StaticThemeResponder` は assets 配下の .js を許可リストなしで配信し(`StaticThemeResponder.java:659`)、キャッシュは ETag 再検証、CSP は `script-src 'self'`。よって `assets/suggest.js` を新設しても index.html・サーバー設定・CSP の変更は不要。
- **カバレッジ**: Vitest のカバレッジ対象は `assets/*.js` 全体(`src/test/js/vitest.config.js:27-30`、`all: true`)。新モジュールにはテストが必要。
- **Java の静的テスト**: `BundledBootstrapThemeTest` が JS のソース文字列を直接検査している。モジュール分割・名称変更時は移行が必要。
  - `test_advanceSuggestWired`(471-476 行)
  - `test_searchJs_homeSuggestSubmitsOnSelectOptIn`(1646-1654 行)
  - `test_appJs_homeSuggestEnablesSubmitOnSelect`
  - `test_advanceJs_keepsSuggestFillOnly`
- **ヘッダー候補 ID**: 現状 `suggest-item-N` 固定(`search.js:1525`)で、入力欄ごとの一意性(R-08)を満たさない。共通化で `input.id + "-suggest-" + i` 形式(例 `query-suggest-N`)になる見込み。期待値の更新が必要: `search.test.js:2156, 3172, 3181`、`search-history.test.js:606, 654`。この ID を参照する CSS はない。
- **D-03 の現状**: フォーム送信時の無効化はヘッダーのみ(`search.js:2377-2378`)。トップ(`app.js:207-227`)・詳細検索(`advance.js:685` 以降)は何もしない。画面離脱時の無効化もヘッダーのみ(`ensureRouteListener`、`search.js:2045-2057`)。
- **重複登録の防止**: ヘッダーは `attached` / `routeListenerAttached`、トップは `input.dataset.suggestAttached`(`app.js:246`)。詳細検索は `attach()` のたびに DOM を再生成するため(`advance.js:309-314`)、古い入力欄のタイマー・レスポンスが切り離された DOM を更新しうる(R-07 の対象)。
- **検索履歴との境界**(共通化後も維持): 履歴項目は `mousedown` で `stopPropagation`(`search.js:1971-1973`)、`bindSuggestKeys` は `.search-history-item` がある間は履歴側に処理を譲る(`search.js:1648-1652`)、`isImeKey` は履歴と共通キー処理で共用(`search.js:1912`)。
- **blur 遅延**: ヘッダー 150 ms(`search.js:2498`)、`attachSuggest` 120 ms(`search.js:1868`)、履歴 150 ms(`search.js:2035`、`activeElement` を確認してから閉じる)。

## 設計上の前提(関数名・API 形状は設計・プランで決定)

- `assets/suggest.js` を新設し、`attachSuggest` と `bindSuggestKeys` の責務を集約する。`api.js` などの下位モジュールのみを import し、`search.js` は import しない(循環回避)。
- `isImeKey` は suggest.js から export し、検索履歴と共用する。
- search.js からの再 export はしない。app.js・advance.js・search.js の import を移行する。
- `attachSearchHistory` は search.js に残し、共通リストを安全に使うための調整のみ行う。
- `submitOnSelect` は利用側の設定またはコールバックで表す(名称は設計で決定)。
- ヘッダー専用の `showSuggest`・`hideSuggest`・`renderSuggestItems`・`cancelHeaderSuggest`・`suggestTimer`・`suggestSeq`・`headerSuggestKeys` と、ドロップダウンの委譲 mousedown 処理を廃止する。

## 検証方針

- 既存の JS テストを維持し、T-01〜T-14 に対応するテストを追加・更新する。組み込み先ごとのテスト(`search.test.js` の `describe.each(["attachSuggest","header"])` など)は残して広げる。共通関数の単体テストのみでの置き換えはしない。
- タイマー・到着順依存のテストは fake timer と制御可能な Promise で書く。
- 実行: `src/test/js` の Vitest(カバレッジ閾値を含む)、`mvn test -Dtest=BundledBootstrapThemeTest`。
- 実機確認: verify-fess で現在のソースから 8081 をビルド・起動し、playwright-cli で確認する(ビルド・起動・停止はメインエージェントが行い、画面を含む確認は `fess-verifier` に依頼可)。ユーザーの 8080 は変更前挙動の比較参照のみで、停止・再起動しない。検索履歴の確認は admin でログイン(パスワードは `.fess-dev/admin-password`)し、意味のある語で数回の検索を行う。IME 変換中の挙動は自動テストで確認し、実機ではユーザーに手動確認を依頼する。確認後は 8081 を停止する。

## 未対応事項・次にやること

- 利用側に解除(destroy)API を出すかは設計段階で判断する(R-07 は「必要に応じて」)。
- 8081 での確認時に、8081 の空きと `.fess-dev/admin-password` の存在を確認する(後者は確認済みとの報告があるが、実施時に再確認する)。
- 次: `planner` で作業プランを作成し、ユーザーの承認を得る。
