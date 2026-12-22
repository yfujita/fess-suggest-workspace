# 0006 フェーズ 1: `suggest.js` へ移す(挙動は変えない)

日付: 2026-12-21
担当: code-implementer(実装)、メイン(結果の再確認)
プラン: `0002-work-plan.md` フェーズ 1、`0003-work-plan-revision.md` の I-1

## 実施した作業の概要

`attachSuggest`・`bindSuggestKeys`・`isImeKey` を search.js から新規 `assets/suggest.js` に移した。ロジックは変えていない。ヘッダーの専用実装(`showSuggest` など)と、全画面の挙動はそのまま。

- `suggest.js` が import するのは `./api.js` だけ。`./search.js` は import しない(循環なし)。
- `attachSuggest`・`isImeKey` は export。`bindSuggestKeys` は、ヘッダー専用実装が直接使うため、フェーズ 1 では一時的に export した(JSDoc に「ヘッダーが `attachSuggest()` を使うようになったら非公開に戻す」と明記)。**フェーズ 2 で非公開に戻す。**
- search.js からの再 export はしない。search.js は `import { bindSuggestKeys, isImeKey } from "./suggest.js"`。
- `bindSuggestKeys`・`attachSuggest` だけが使う補助関数・定数はなく(すべて関数内のローカル)、search.js に残したものはない。`isImeKey` は `attachSearchHistory` も使うため、suggest.js から import している。

## 変更したファイル(`modules/fess/` 配下)

本体:
- `src/main/webapp/themes/bootstrap/assets/suggest.js`(新規、293 行)
- `src/main/webapp/themes/bootstrap/assets/search.js`(3297 → 3014 行)
- `src/main/webapp/themes/bootstrap/assets/app.js`(`attachSuggest` を `./suggest.js` から import。`search.attachSuggest(...)` を `attachSuggest(...)` に変更。737 → 738 行)
- `src/main/webapp/themes/bootstrap/assets/advance.js`(import 元を `./suggest.js` に変更)

テスト(import とモックの差し替えのみ。`it` / `expect` は変えていない):
- `search.test.js`、`search-history.test.js`: `attachSuggest` の import 元を suggest.js に変更
- `advance.test.js`: モックの対象を search.js から suggest.js に変更
- `app.test.js`: search.js のモックから `attachSuggest` を外し、suggest.js のモックを新設。`expect(search.attachSuggest)` を `expect(attachSuggest)` に変更
- `logout-flow.test.js`、`logout-login-required.test.js`、`logout-optional-login.test.js`: search.js のモックから `attachSuggest` を外し、suggest.js のモック(`attachSuggest: vi.fn()`)を追加

Java(`BundledBootstrapThemeTest.java`。検査先と検査文字列の変更のみ):
- `test_advanceSuggestWired`: `export function attachSuggest` の検査先を suggest.js に、advance.js の import 元の検査を `./suggest.js` に変更
- `test_homeSuggestWired`: 検査文字列を `search.attachSuggest(input, homeSuggest` から `attachSuggest(input, homeSuggest` に変更
- `test_searchJs_homeSuggestSubmitsOnSelectOptIn`: 読むファイルを suggest.js に変更(検査する文字列 `submitOnSelect`・`opts.submitOnSelect`・`input.form` は同じ)
- 変更なし: `test_appJs_homeSuggestEnablesSubmitOnSelect`、`test_advanceJs_keepsSuggestFillOnly`(フェーズ 1 でも成立)、`test_searchJs_suggestForwardsLangAndLabel`(ヘッダー専用実装を検査。フェーズ 2 で扱う)

変更していないもの: `pom.xml`、`src/main/resources/fess_config.properties`(ハッシュが 0005 の記録と一致することを確認)。

## 検証結果(実装担当の報告に加え、メインが再実行して確認)

- Vitest(`NODE_OPTIONS=--no-experimental-webstorage npm test`): 28 ファイル成功、1214 件成功、1 件スキップ、終了コード 0。ベースラインの 1213 件に対して 1 件増えたのは、`wire-error-codes.contract.test.js` が assets 配下の全ファイルから自動生成するケース(`suggest.js pairs every uppercase wire code with its lowercase form`)で、新規に書いたテストではない。実装担当が HEAD の一時 worktree と全テストの結果を突き合わせ、この 1 件以外に、消えた・状態が変わったテストがないことを確認した(worktree は削除済み。`git worktree list` は `modules/fess` のみ)。
- カバレッジ: 全体 Stmts 91.52 / Branch 80.87 / Funcs 90.72 / Lines 93.48(閾値を満たす。ベースラインと同じ)。`suggest.js` 単体は Stmts 98.91 / Branch 93.13 / Funcs 100 / Lines 100。
- `BundledBootstrapThemeTest`: Tests run 136、Failures 0、Errors 0、Skipped 0。
- 既存テストの期待値は変わっていない(import とモックの差し替えのみ)。

## コード量(S-1)

本番 JS の総行数: 10002 → 10013 行(+11)。内訳は suggest.js の先頭コメントと import など。移動に伴う分で、フェーズ 2 の完了時に再計測して比較する。

## 未対応事項・次にやること

- フェーズ 2 で `bindSuggestKeys` の export を外し、「suggest.js から `bindSuggestKeys` が export されていない」ことを確認する。
- `src/main/webapp/themes/bootstrap/README.md` の assets 一覧(20〜21 行付近)と、モジュールごとの API 表(58 行付近の `search.js` の行で `GET /suggest-words` を挙げている)に suggest.js がない。フェーズ 3 の終わりまでに、既存の構成・文体に合わせて追記する(`document-writer` または直接)。
- search.js の `attachSearchHistory` のコメントや、ヘッダーの `showSuggest` まわりにある「attachSuggest」「suggestSeq of the header」への言及は、フェーズ 2 でヘッダーを移すときに整理する。
- 次: フェーズ 2(共通処理の拡張とヘッダーの移行)。
