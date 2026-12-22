# 0007 フェーズ 2: 共通処理の拡張とヘッダーの移行

日付: 2026-12-21
担当: code-implementer(実装)、メイン(結果の再確認)
プラン: `0002-work-plan.md` フェーズ 2、`0003-work-plan-revision.md`、`0004-work-plan-revision-2.md`

## 実施した作業の概要

P-01〜P-12(P-09 は廃止)のとおりに実装した。逸脱はない。

### suggest.js(共通処理)
- `attachSuggest(input, dropdown, { submitOnSelect?, lang?, label? })` が `{ close, destroy }` を返す(P-02)。
  - `lang`・`label` は配列、関数(getter)のいずれも可。リクエストのたびに読み直し、配列でない値と空配列は送らない。基本パラメーター(`q`、`num: 10`、`fn`)は共通処理で固定。
  - `submitOnSelect: true` は、値を入れて `close()` し、`input.form` に submit イベントを 1 回送る。`false` は、値を入れて `close()` し、入力欄にフォーカスを戻す(P-03)。
  - 候補 li ごとの mousedown で確定する。候補 ID は `input.id + "-suggest-" + i`(P-04、P-11)。
- `close()`: タイマー停止、seq 加算、dropdown の子要素の全削除、`d-none`、`aria-expanded=false`、`aria-activedescendant` の除去、選択状態の破棄(P-05、D-02)。
- blur は入力欄ごとのタイマーで 150 ms 後に `close()`。focus でタイマーを止め、発火時に `document.activeElement === input` なら閉じない(P-06、D-01、R-03)。
- レスポンスは、seq の不一致、`isCurrent()` が false、`!input.isConnected` のいずれかで破棄する(P-07)。
- `destroy()`: blur タイマーを止め、`close()` し、`AbortController.abort()` で、input と dropdown に付けたすべてのリスナー(`bindSuggestKeys` の分を含む)を外す(P-08)。jsdom 29 は `addEventListener` の `{ signal }` に対応しているため、この方式を採用した。
- `bindSuggestKeys` は非公開に戻し、第 4 引数に `signal` を追加した。suggest.js の export は `attachSuggest` と `isImeKey` のみ。
- 呼び出し規約(同じ入力欄に `destroy()` なしで 2 回 attach しない)を JSDoc に記載。`WeakMap` は使わない(P-09 廃止)。
- 画面 ID による分岐はない(suggest.js に `#query`・`getElementById` 等なし)。

### 判断: `destroyed` フラグを置かなかった
`destroy()` は `close()` で seq を進めるため、destroy 済みのレスポンスは seq の不一致で破棄される。destroy 後はリスナーが外れており新しい要求も出ない。独立したフラグは、コード量削減のため置かなかった(P-07 の「destroy 済み」の判定は seq で満たす)。

### ヘッダー(search.js)
- `attachSuggest(input, dropdown, { submitOnSelect: true, lang: () => state.lang, label: () => state.fields?.label })` に移行した。
- 旧実装は「`Array.isArray(state.lang)` かつ長さ 1 以上のときだけ lang を送り、`state.fields.label || []` が空でないときだけ label を送る」だった。新しい `readFilter` は「配列で長さ 1 以上のときだけ送る」で、実質同じ(`state.fields.label` は常に配列)。
- 廃止: `suggestTimer`、`suggestSeq`、`headerSuggestKeys`、`renderSuggestItems`、`showSuggest`、`hideSuggest`、`cancelHeaderSuggest`、ヘッダーの input/blur ハンドラー、dropdown の委譲 mousedown。候補 li の `dataset.idx`・`dataset.text` も、参照元がなく消えた。
- `closeHeaderSuggest()` がサジェストと履歴の `close()` をまとめて呼ぶ。呼び出し元はフォーム送信と `fess:route:change`。`ensureRouteListener` の `inSearch` のパス判定は廃止(P-10、0003 の I-2)。`routeListenerAttached` はガードとして残した。

### トップ(app.js)・詳細検索(advance.js)(D-03、P-10)
- トップ: `dataset.suggestAttached` のガード内で、既存の submit ハンドラーには触らず、同じ form に submit リスナーを追加し、`fess:route:change` のリスナーも 1 回だけ登録した。どちらもサジェストと履歴の `close()` を呼ぶ。既存の送信処理と URL 構築は変えていない。
- 詳細検索: `attach()` の冒頭で前回のコントローラーを `destroy()`。ルート変更リスナーはモジュール変数のガードで 1 回だけ登録し、`close()` のみ呼ぶ(`destroy()` は再生成時だけ)。送信ハンドラーの先頭にも `close()` を追加した。

### 検索履歴(`attachSearchHistory`)(P-12、0003 の I-3、0004)
- 世代番号 `generation` を追加し、`{ close }` を返す。レスポンス受信時に世代が一致しなければ表示しない。
- `close()` は、DOM の有無を見る早期 return より前に世代を進める。keydown の Escape は、履歴が開いていない(通信中・未表示)ときも世代を進める(`preventDefault` はしない)。input・blur での `close()` でも世代が進む。
- 世代を進めるときに `loading=false` にし、`finally` では世代が一致するときだけ `loading` を戻す。無効にした直後の `open()` が前のリクエストに妨げられない。
- `stopPropagation` は残し、委譲 mousedown 前提のコメントを書き直した。

## 変更したファイル(`modules/fess/` 配下)

- `src/main/webapp/themes/bootstrap/assets/suggest.js`、`search.js`、`app.js`、`advance.js`
- `src/test/js/themes/bootstrap/search.test.js`、`search-history.test.js`
- `src/test/java/org/codelibs/fess/theme/BundledBootstrapThemeTest.java`

変更していないもの: `pom.xml`、`src/main/resources/fess_config.properties`(ハッシュが 0005 の記録と一致することを確認)。

## 期待値を変えた既存テスト(旧 → 新、起因する確定変更)

| ファイル | 内容 | 起因 |
|---|---|---|
| `search.test.js` | `mountSuggestBox("header")` の `itemId`: `suggest-item-N` → `query-suggest-N`(describe.each のヘッダー側の矢印キー系ほか) | P-11 |
| `search.test.js` | 「wires the header form...」の `aria-activedescendant`(2 か所): `suggest-item-0` → `query-suggest-0` | P-11 |
| `search.test.js` | 「clears the dropdown on blur after the grace delay」: `advanceTimersByTimeAsync(120)` → `150` | D-01 |
| `search-history.test.js` | `aria-activedescendant`(2 か所): `suggest-item-0` → `query-suggest-0` | P-11 |
| `search-history.test.js` | 送信後のテスト: 名前を「opens the suggest on ArrowDown after a search submit closed the recent searches」に変更。送信後の `.search-history-item` の期待を `not.toBeNull()` → `toBeNull()` に、コメントも修正 | D-02(送信時の `close()` が DOM を削除する) |
| `search-history.test.js` | `d-none` を手で付けるテスト: コメントのみ変更(内容は維持。`isShowingHistory` の防御的な分岐の確認として有効) | — |
| `BundledBootstrapThemeTest.java` | `test_searchJs_suggestForwardsLangAndLabel`: 検査対象を新しい呼び出し形に移行。search.js に `lang: () => state.lang`・`label: () => state.fields?.label` があること、suggest.js に `params.lang = lang`・`params.label = label` があることを検査(意図は維持) | P-02 |

確定変更に起因しない期待値は変えていない。

## 検証結果(実装担当の報告に加え、メインが再実行して確認)

- Vitest(`NODE_OPTIONS=--no-experimental-webstorage npm test`): 28 ファイル成功、1214 件成功、1 件スキップ、終了コード 0。カバレッジ: 全体 Stmts 91.62 / Branch 81.2 / Funcs 90.55 / Lines 93.6(閾値を満たす)。`suggest.js` は Stmts 97.04 / Branch 91.58 / Funcs 96.96 / Lines 98.17(未カバー: 240-242 行=`destroy()`)。
- `BundledBootstrapThemeTest`: Tests run 136、Failures 0、Errors 0、Skipped 0。
- grep `suggestTimer|suggestSeq|headerSuggestKeys|showSuggest|hideSuggest|renderSuggestItems|cancelHeaderSuggest|suggest-item-`(assets 配下): 0 件(メインが再確認)。
- 実装担当は、`destroy` 後の再 attach、`destroy` 後のリスナー解除、blur 後 150 ms 内の再フォーカス、履歴の世代番号(close・Escape・input のそれぞれで通信中の履歴が表示されない。その後に開き直せる。Escape が `defaultPrevented` にならない)を、使い捨てテストで確認した(削除済み)。恒久的なテストはフェーズ 3 で書く。

## コード量(S-1)

本番 JS の総行数(assets/*.js、vendor 除く): **10002(基準)→ 10013(フェーズ 1 後)→ 9987(現在)**。基準比 -15 行で、原則(減少)を満たす。

| ファイル | フェーズ 1 後 | 現在 | 差 |
|---|---|---|---|
| suggest.js | 293 | 325 | +32(destroy、label の読み直し、blur タイマー、signal) |
| search.js | 3014 | 2933 | -81(ヘッダー専用実装の廃止。履歴の世代番号とヘッダーの close 処理を含む) |
| app.js | 738 | 746 | +8(D-03 のリスナー) |
| advance.js | 738 | 753 | +15(destroy、ルートリスナー、送信時の close) |

## 未対応事項・次にやること

- フェーズ 3 で追加するテスト(T-01〜T-14)。既存テストが通る範囲を超えて検証が必要な箇所:
  - `destroy` 後の再 attach、`destroy` 後のリスナー解除(`destroy()` 本体は未カバー)
  - blur 150 ms 内の再フォーカス、2 つの入力欄のタイマーの独立
  - 履歴の世代番号(close・Escape・input・送信・ルート変更の各ケース、無効化直後の再オープン)
  - ヘッダー・トップ・詳細検索それぞれの、送信時とルート変更時の `close()`(検索結果画面からトップへの遷移、`/search/advance` を含む)
  - 詳細検索の再生成時に、古い入力欄への応答が無視されること(`isConnected`、`destroy`)
- `README.md`(`src/main/webapp/themes/bootstrap/README.md`)に suggest.js を追記する(assets 一覧 20〜21 行付近、API 表 58 行付近)。フェーズ 3 の終わりまでに行う。
- 次: フェーズ 3(T-01〜T-14 のテストをそろえる)。
