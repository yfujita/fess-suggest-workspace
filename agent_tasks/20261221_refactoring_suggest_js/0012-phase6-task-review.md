# 0012 フェーズ 6: タスクレビュー(task-reviewer)と完了処理

日付: 2026-12-21
担当: task-reviewer(レビュー)、メイン(指摘への対応、完了処理)

## レビューの結果: Critical 0 / Important 0 / Suggestion 2 / Nitpick 3

総合判定: **完了としてよい。** 作業記録の数値は、`task-reviewer` が再実行して一致を確認した。

- HEAD は `2ce50b4ca` のまま。`git log` に新しいコミットはなく、コミットなしの制約を守っている。
- 本番 JS の総行数: 9992 行(基準 10002、-10)。Vitest: 29 ファイル、1400 件成功、1 件スキップ(終了コード 0)。`BundledBootstrapThemeTest`: 136 件、Failures 0 / Errors 0 / Skipped 0。カバレッジ: 全体 Stmts 92 / Branch 81.76 / Funcs 91.98 / Lines 93.8、`suggest.js` は 99.02 / 95.32 / 100 / 100。
- `pom.xml`・`fess_config.properties` のハッシュは 0005 の記録と一致(本タスクでは未変更)。
- 旧名の grep は assets 配下で 0 件。`suggest.js` の export は `attachSuggest` と `isImeKey` のみで、画面 ID による分岐はなく、import は `./api.js` のみ。
- 8081 は停止中。8080(ユーザーの Fess)は稼働中で、停止・再起動の記録はない。
- 0000(要件定義)は未改変。作業記録 0001、0005〜0011 に欠番・重複はない。

9 章の完了条件はすべて「充足」。ただし「検索処理・IME・履歴・アクセシビリティの退行がない」は、IME の実機確認が未了のため「一部」。承認済みプラン(0002 + 0003 + 0004)のフェーズ 0〜5 は実施済みで、設計判断 P-01〜P-12(P-09 廃止)と実装は整合している。完了チェックリストは、STATUS.md の更新(S-2)を除いて充足。

プランからの乖離として記録済みの判断(WeakMap の廃止、`destroyed` フラグの省略、`app.js` の `?.` を残した判断)は、いずれも妥当と判定された。

## 指摘と対応

| 指摘 | 内容 | 判断・対応 |
|---|---|---|
| Suggestion S-1 | ウィンドウ・タブ切り替え時に候補が閉じない差が、ユーザー未承認のまま「意図した差」とされている(0005 で承認された挙動変更 5 件に含まれない) | **ユーザーの了承を得る。** 完了報告で明示し、了承の可否を確認する。希望があれば、`!document.hasFocus()` を閉じる条件に加える小さな追加フェーズを行う(jsdom での `hasFocus()` の挙動とテストへの影響を確認したうえで) |
| Suggestion S-2 | STATUS.md の「未解決事項」に、`label` 未確認、詳細検索の実リンク遷移の代用、管理者以外のユーザーでの履歴確認の未実施、ウィンドウ切り替え差、`admin-password` の書き換えが入っていない | **採用。** STATUS.md の「未解決事項」に追記した |
| Nitpick N-1 | 0010 に、ユーザーの「A」がどの選択肢だったかが書かれていない | **採用(この記録で補足)。** 「A」は、`.fess-dev/admin-password` を `admin:admin1234` から `admin1234` だけに書き換える案(もう一方の B は、`verify-fess` の `SKILL.md` の手順を `cut -d: -f2- …` で直す案)。ユーザーは A を選び、書き換えた(0010 に記載の対応のとおり) |
| Nitpick N-2 | `BundledBootstrapThemeTest.java` の `test_searchJs_homeSuggestSubmitsOnSelectOptIn` のコメントが、処理の場所を `search.js` としていた(実際は `suggest.js` の `choose()`) | **採用。** コメントのみを直した。`BundledBootstrapThemeTest` は 136 件成功のまま |
| Nitpick N-3 | 8080 の扱い(閲覧とサジェスト入力のみで、プランの範囲内) | 対応不要 |

## 変更したファイル(フェーズ 6 での追加分)

- `modules/fess/src/test/java/org/codelibs/fess/theme/BundledBootstrapThemeTest.java`(コメントのみ)
- `agent_tasks/20261221_refactoring_suggest_js/STATUS.md`

## タスクの最終状態

### 変更の概要(`modules/fess/`)
- 新規: `src/main/webapp/themes/bootstrap/assets/suggest.js`(共通のサジェスト処理。`attachSuggest` が `{ close, destroy }` を返す)、`src/test/js/themes/bootstrap/suggest.test.js`
- 変更: `assets/search.js`(ヘッダー専用実装の廃止、履歴の世代番号)、`assets/app.js`、`assets/advance.js`、`README.md`、テスト 8 ファイル(JS 7 + Java 1)
- コミットはしていない(`CLAUDE.md` の制約どおり)。着手前から未コミットの `pom.xml`・`fess_config.properties` は変更していない。

### ユーザーに伝える事項(完了報告)
1. **要判断**: ウィンドウ・タブ切り替え時に、入力欄の blur は発火するが `document.activeElement` は入力欄のままなので、候補が開いたまま残る。変更前は閉じていた。再フォーカスで閉じない(R-03)実装の帰結で、検索履歴は変更前から同じ。了承を得る(必要なら `!document.hasFocus()` を加える)。
2. IME 変換中の実機確認は未実施(ユーザーの手動確認待ち)。自動テスト(T-05)は合格。
3. 実機で未確認: `label`(ラベル未登録)、詳細検索への実リンク遷移(`pushState` で代用)、管理者以外のユーザーでの検索履歴。いずれも自動テストでは確認済み。
4. 環境要因: 環境変数なしの `npm test` は、Node v25.2.1 の `localStorage` で 9 件失敗する(`NODE_OPTIONS=--no-experimental-webstorage` で回避。着手前から)。`--sequence.shuffle` での既存テストの順序依存も着手前から。
5. `.fess-dev/admin-password` を `admin1234` だけに書き換えた(ユーザー指示。Git 管理外)。0009 の「ファイルが古い」という推測は誤りで、0010 で訂正済み。
6. D-04(ラベル条件の全画面統一)は範囲外。

## 未対応事項・次にやること

- ユーザーの了承(上の 1)と、IME 変換中の手動確認(上の 2)。
- ユーザーが `hasFocus()` の追加を希望した場合は、STATUS.md を `in_progress` に戻し、小さな追加フェーズ(実装・テスト・実機確認・レビュー)を行う。
