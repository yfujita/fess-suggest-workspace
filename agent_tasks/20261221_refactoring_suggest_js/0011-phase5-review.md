# 0011 フェーズ 5: レビュー(code-reviewer / test-reviewer)と指摘への対応

日付: 2026-12-21
担当: code-reviewer(本番コード)、test-reviewer(テスト)、code-implementer(テストの修正)、メイン(本番コードの軽微な修正、再確認)

## レビューの条件

- 比較基準: `modules/fess` HEAD `2ce50b4ca56c43ecd6095b9294993f46d4caeceb`。レビュー対象のファイル一覧を明示し、作業ツリー全体の差分は渡していない(着手前から未コミットの `pom.xml`・`src/main/resources/fess_config.properties` を対象外とした)。
- code-reviewer の対象: `assets/suggest.js`(新規)、`search.js`、`app.js`、`advance.js`、`README.md`、(参考)`BundledBootstrapThemeTest.java` の静的テスト。
- test-reviewer の対象: `suggest.test.js`(新規)、`search.test.js`、`search-history.test.js`、`app.test.js`、`advance.test.js`、`logout-*.test.js` 3 件、`BundledBootstrapThemeTest.java`。
- 渡した文書: 0000、0001、0002〜0004、0006〜0010、STATUS.md。

## code-reviewer の結果: Critical 0 / Important 0 / Suggestion 2 / Nitpick 2

R-01〜R-08 はすべて「充足」。HEAD の `bindSuggestKeys` / `attachSuggest` / `isImeKey` との比較で、差分は確定事項だけ(`bindSuggestKeys` は `{ signal }` の追加のみ、`isImeKey` は同一)。意図しない回帰なし。本番 JS の総行数は 10002 → 9987 行(レビュー時点)。判定: 次工程に進んでよい。

| 指摘 | 内容 | 判断・対応 |
|---|---|---|
| Suggestion 1 | `suggest.js:300-304`: ウィンドウやタブを切り替えると、blur は発火するが `document.activeElement` は入力欄のままなので、150 ms 後の判定で閉じず、候補が開いたまま残る。変更前は無条件で閉じていた(ヘッダー 150 ms、attachSuggest 120 ms) | **意図した差として記録し、変更しない。** 設計判断 P-06(「タイマー発火時に `document.activeElement === input` なら閉じない」)のとおりで、R-03「過去の blur に伴う遅延処理が再フォーカス後の新しい候補を誤って閉じない」を満たす実装の帰結。検索履歴の blur は変更前から同じ判定。blur で選択状態と保留中の取得は破棄されるため不正な状態にはならず、戻ってくればそのまま使える。`!document.hasFocus()` を条件に加える案は、jsdom での `hasFocus()` の挙動が不明でテストへの影響が読めず、確定外の挙動変更になるため採用しない。完了報告でユーザーに伝える |
| Suggestion 2 | `suggest.js:296,302`・`search.js:1705`: 150 ms が 3 か所にリテラルである。D-01 でそろえた値が、片方だけの変更でずれるおそれ | **採用(suggest.js のみ)。** `DEBOUNCE_MS = 150` と `BLUR_CLOSE_DELAY_MS = 150` を `suggest.js` に定数化した(値は不変)。`search.js` の履歴の blur は既存コードで任意とされたため、変更しない(履歴の閉じ処理は、定数のコメントで「同じ遅延」と明記) |
| Nitpick 1 | `search.js:1637-1638`: 履歴項目の `stopPropagation` のコメントが、削除済みの委譲 mousedown を前提にしている | **採用。** 「Defensive: … (the dropdown has none today)」に書き直した |
| Nitpick 2 | `app.js:265-266`: `suggest?.close()`・`searchHistory?.close()` の `?.` が不要で、ヘッダーの書き方とも不一致 | **見送り。** `attachSuggest` の戻り値は `{ close, destroy } | undefined` と宣言されている(入力・dropdown がないとき `undefined`)。`app.test.js` の `suggest.js` モックは `undefined` を返し、`?.` を外すと送信時に例外になる |

## test-reviewer の結果: Critical 0 / Important 0 / Suggestion 3 / Nitpick 3

T-01〜T-14 はすべて「充足」。0008 の対応一覧どおりのテストが実在し、アサーションは具体的。既存テストの削除・弱体化はなく、`git diff HEAD` の削除行を全件確認して、期待値の変更はすべて確定変更(P-11 の ID、D-01 の 150 ms、D-02 の DOM 削除、import とモックの付け替え)に起因すると確認。要件 8 章の「ヘッダー用テストを削除して共通関数の単体テストのみで代替しない」を満たす。`BundledBootstrapThemeTest` の検査の意図は薄まっていない。

実行結果: Vitest は 29 ファイル、1399 件成功、1 件スキップ。`BundledBootstrapThemeTest` は 136 件成功。`--sequence.shuffle`(seed 1〜3)では、`admin.test.js`・`cache.test.js`・`router-logout.test.js`・`logout-login-required.test.js`・`app.test.js` の 1 件・`search.test.js`「attach — wiring」が落ちるが、HEAD を `git archive` で取り出したスクラッチでも同じ seed で同じテストが落ちる。**本タスク以前からの順序依存で範囲外**。`suggest.test.js` と、新規・変更した describe は 1 件も落ちない。

変異テスト(スクラッチの複製で約 62 通り): 検出できなかったのは 11 通り。うち 8 通りは等価変異(挙動が変わらない、または別の防御に補われる)。実質的な穴は 3 通り(下記)。実装担当が挙げた「blur 開始時と focus 時の `clearTimeout`(互いに補う。両方外すと落ちる)」の主張は妥当。

| 指摘 | 内容 | 判断・対応 |
|---|---|---|
| Suggestion S-1 | `suggest.test.js:849-859`: `destroy()` から `clearTimeout(blurTimer)` を外しても通る。blur → `destroy()` → 同じ入力欄へ再 attach すると、古いタイマーが新しい attach の候補を閉じうる | **採用。** 新テスト「the blur that was waiting when the box was destroyed does not close the list of the next attach」を追加(既存テストは残した)。ArrowDown で即時表示する(通常の入力ではデバウンスが 150 ms で blur タイマーと同時刻になるため)。スクラッチの複製で `clearTimeout(blurTimer)` を外した変異では、86 件中この 1 件だけが `expected [] to deeply equal ['a']` で失敗することを確認 |
| Suggestion S-2 | `advance.test.js:548`: 詳細検索のルート変更リスナーの重複登録を観測できない(ガードを外しても全件成功) | **見送り。** `close()` が冪等で、リスナーが重複しても観測可能な挙動が変わらないため、テストでは検出できない。ガードの存在は code-reviewer が実コードで確認済み |
| Suggestion S-3 | `not.toBe("true")` が弱い(4 か所) | **一部採用。** `search.test.js` の 2 か所を `toBe("false")` に変更した。`search-history.test.js` の 2 か所(357 行付近「stays closed for an empty history」、398 行付近 `expectDroppedThenReopenable`)は、履歴が一度も開かない状況で `aria-expanded` 属性が付かず(null)、`toBe("false")` にすると 4 テストが落ちるため、元のままとした |
| Nitpick N-1 | (a)`destroy()` 後の `close()` が `not.toThrow` のみ (b)閉じ方 8 通りの `it.each` 内の分岐 | (a)**採用。** `destroy()` 後の `close()` のあと、閉じた状態(`expectClosed`)が 1000 ms 後も保たれることを検証する。(b)見送り(読みやすさの好みの範囲) |
| Nitpick N-2 | `typeIn`・`pressKey` などのヘルパーが複数ファイルに重複 | **見送り。** 各ファイルのモックの形が異なり、本タスクの範囲外 |
| Nitpick N-3 | `vi.resetModules()` で読み込んだモジュールが `document` にルート変更リスナーを残す | **見送り。** 古いモジュールのリスナーは切り離された古い DOM に `close()` を呼ぶだけで、判定に影響しない。既存の `mountSuggestBox` と同じ流儀で、シャッフル 3 seed でも安定 |

## 変更したファイル(フェーズ 5 での追加分。`modules/fess/` 配下)

- `src/main/webapp/themes/bootstrap/assets/suggest.js`(定数 `DEBOUNCE_MS`・`BLUR_CLOSE_DELAY_MS` の追加、`attachSuggest` 内の重複コメントの削除)
- `src/main/webapp/themes/bootstrap/assets/search.js`(コメントのみ)
- `src/test/js/themes/bootstrap/suggest.test.js`(S-1 の新テスト、N-1(a) の強化)
- `src/test/js/themes/bootstrap/search.test.js`(`toBe("false")` に 2 か所)

## 検証結果(メインが再実行して確認)

- Vitest(`NODE_OPTIONS=--no-experimental-webstorage npm test`): 29 ファイル成功、1400 件成功、1 件スキップ、終了コード 0(+1 件は S-1 の新テスト)。実装担当が 2 回実行して同じ結果。カバレッジ: 全体 Stmts 92 / Branch 81.76 / Funcs 91.98 / Lines 93.8(閾値を満たす)。`suggest.js` は Stmts 99.02 / Branch 95.32 / Funcs 100 / Lines 100。
- `BundledBootstrapThemeTest`: Tests run 136、Failures 0、Errors 0、Skipped 0。
- 旧名の grep(`suggestTimer|suggestSeq|headerSuggestKeys|showSuggest|hideSuggest|renderSuggestItems|cancelHeaderSuggest|suggest-item-`、assets 配下): 0 件。
- `pom.xml`・`fess_config.properties` のハッシュは 0005 の記録と一致(変更なし)。
- 本番 JS の総行数: **9992 行**(基準 10002、フェーズ 1 後 10013、フェーズ 2 後 9987。定数化で +5)。基準比 -10 行で、完了条件(原則減。増える場合は理由を説明)を満たす。

## 再レビューの要否

Critical / Important はなかったため、再レビューは行わない(プラン 6 章: 「指摘なし」または Critical / Important がなくなればフェーズ 5 は完了)。本番コードの変更は、値が不変の定数化とコメントのみで、挙動は変わらない。

## 未対応事項・次にやること

- フェーズ 6: `task-reviewer` でタスク全体をレビューする(要件・確定事項・プラン・作業記録・実際の差分の整合、完了チェックリスト)。
- IME 変換中の実機確認をユーザーに依頼する(未確認として完了報告に記載)。
- 完了報告でユーザーに伝える事項: ① 環境変数なしの `npm test` は Node 25 の `localStorage` で 9 件失敗する(本タスク以前から) ② `--sequence.shuffle` での既存テストの順序依存(本タスク以前から) ③ ウィンドウ・タブ切り替え時に候補が閉じない差(意図した差) ④ `label` と詳細検索の実リンク遷移は実機未確認 ⑤ `.fess-dev/admin-password` を `admin1234` のみに書き換えた(ユーザー指示)。
