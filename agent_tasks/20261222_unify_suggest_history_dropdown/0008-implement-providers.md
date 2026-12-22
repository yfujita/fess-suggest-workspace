# フェーズ2: Provider 化と画面の切り替え

## 変更ファイル(`modules/fess/`)

`src/main/webapp/themes/bootstrap/assets/`:
- `search-history.js`(新規): `createSearchHistoryProvider()`。URL と補足文の生成を `search.js` から移した。
- `suggest.js`: `createSuggestProvider()` と薄い `attachSuggest()`。`bindSuggestKeys` と `isImeKey` を削除。
- `search.js`: `attachSearchHistory` を削除し、コントローラーを1つにした。route:change と auth:state で閉じる(`ensureCloseListeners`)。
- `app.js`: トップを同じ構成にし、auth:state を購読。
- `auth.js`: 認証状態の更新直後、DOM 操作前に `fess:auth:state` を出す。
- `styles.css`: 履歴専用の hover 規則を削除。

`src/test/js/themes/bootstrap/`: `search-history`、`suggest`、`app`、`auth`、`logout-flow`、`logout-login-required`、`logout-optional-login`、`results-lifecycle` の各テスト。

## テスト

JS: 31ファイル、1603成功、1スキップ、失敗0。`ThemeTest` は未実行(1192行の `attachSuggest(input, homeSuggest` の検査が失敗する見込み。フェーズ4で直す)。

## 期待値を変えた既存テスト

- プラン 8.2 の範囲は予定どおり変更(`search-history.test.js`、`app.test.js`)。
- 8.2 にないもの:
  - 再クリックで履歴を開く前に欄を空にする(確定後の欄に履歴の検索語が残るため)。
  - 「見出しがない」が常に真になる箇所は「履歴の候補がない」に変えた。
  - セレクタを `.candidate-text`、`.candidate-summary`、`[data-candidate-type="history"]` に置き換えた。
  - `suggest.test.js` の HTML 候補は、子要素がないことの対象を `.candidate-text` にした(0007 のとおり)。
  - `isImeKey` の import 元を `candidates.js` にした。
- サジェストの挙動の期待値は変えていない(`search.test.js` は未変更)。

## 判断

Provider の `icon` と `labelKey` はフェーズ3で追加する。
