# 0005 プラン承認とフェーズ 0(ベースライン取得)

日付: 2026-12-21

## プランの承認

ユーザーが、`0002-work-plan.md` + `0003-work-plan-revision.md` + `0004-work-plan-revision-2.md` を合わせたプランを承認した(「プランを承認する」)。承認対象には、設計判断 P-01〜P-12(P-09 は廃止)と、次の 5 つの挙動変更を含む。
1. ヘッダーの候補 ID が `query-suggest-N` に変わる
2. ヘッダーで送信・画面離脱したとき、表示中の履歴の DOM も削除される(今のトップと同じ挙動)
3. トップと詳細検索で、送信・画面離脱時に取得を無効にする
4. 再フォーカス時は blur による閉じ処理を行わない
5. 検索履歴の通信中リクエストも、送信・ルート変更時に無効になる

## フェーズ 0: ベースライン(担当: メイン)

### 比較基準

- `modules/fess` HEAD: `2ce50b4ca56c43ecd6095b9294993f46d4caeceb`(要件の調査コミットと同一。差分なし)
- `modules/fess` の `git status --short`: `pom.xml`、`src/main/resources/fess_config.properties` の 2 件のみ(着手前から未コミット。ローカル起動用の設定)
- 本タスクで変更するパス(`src/main/webapp`、`src/test/js`、`src/test/java/org/codelibs/fess/theme`)の未コミット変更: 0 件(クリーン)
- 着手前から変更済みの 2 ファイル(本タスクでは変更も `checkout` もしない):

| ファイル | diff stat | sha256 |
|---|---|---|
| `pom.xml` | 6 行(+3 / -3) | `484228aeb695e91cfb2d57eecaf6861ee0666c49ee1611eb0f9dcf4de533c506` |
| `src/main/resources/fess_config.properties` | 2 行(+1 / -1) | `0737ea3cc23d2c8c01a0544722f3a43044a0cab3aaccdb98d565d5393aa12fbe` |

  2 ファイルをあわせた `git diff` のハッシュ: `0bb232d576db3cb93f0c238cf150d2c0a55ad42764a25b5f99ade0b54c7edcb9`
- ロールバック: 本タスクで変更したファイルのみを対象にする(上の 2 ファイルは対象外)。

### 本番 JS の行数(S-1 のコード量比較の基準)

計測: `wc -l modules/fess/src/main/webapp/themes/bootstrap/assets/*.js`(`vendor/` を除く)

| ファイル | 行数 |
|---|---|
| search.js | 3297 |
| chat.js | 1566 |
| auth.js | 839 |
| advance.js | 738 |
| app.js | 737 |
| format.js | 514 |
| profile.js | 428 |
| markdown.js | 413 |
| api.js | 366 |
| cache.js | 342 |
| error.js | 213 |
| i18n.js | 206 |
| router.js | 197 |
| help.js | 110 |
| theme-init.js | 36 |
| **合計** | **10002** |

### ベースラインのテスト結果

**Vitest**(`cd modules/fess/src/test/js && npm test`)
- そのまま実行すると失敗する: 28 ファイル中 2 ファイルが失敗、9 件失敗 / 1204 件成功 / 1 件スキップ。
  - 失敗は `admin/admin.test.js`(3 件)と `themes/bootstrap/router-logout.test.js`(6 件)。いずれも `TypeError: localStorage.clear is not a function`。サジェストとは無関係。
  - 原因: 実行環境の Node が v25.2.1 で、組み込みの `localStorage`(Web Storage)が jsdom のものを隠していると推定される。リポジトリのコードやテストの問題ではなく、環境要因。
  - 失敗するとカバレッジ表が出力されない。
- 回避策: `NODE_OPTIONS=--no-experimental-webstorage` を付けて実行する。リポジトリは変更しない。
  - 結果: 28 ファイル成功 / 1213 件成功 / 1 件スキップ。カバレッジの閾値も満たす(終了コード 0)。
  - 以降のフェーズでも、この環境変数を付けて実行する: `cd modules/fess/src/test/js && NODE_OPTIONS=--no-experimental-webstorage npm test`
- 対象ファイルのカバレッジ(ベースライン、%Stmts / %Branch / %Funcs / %Lines):

| ファイル | Stmts | Branch | Funcs | Lines |
|---|---|---|---|---|
| All files | 91.52 | 80.87 | 90.72 | 93.48 |
| advance.js | 85.9 | 68.46 | 60.71 | 89.87 |
| app.js | 94.81 | 88.99 | 88.05 | 96.73 |
| search.js | 93.28 | 81.49 | 94.19 | 94.94 |

**Java**(`cd modules/fess && mvn -o -q test -Dtest=BundledBootstrapThemeTest`)
- 成功。`target/surefire-reports` の結果: Tests run 136、Failures 0、Errors 0、Skipped 0。

ログ(セッションのスクラッチ):
- `/private/tmp/claude-501/s/422979186549/scratchpad/baseline-vitest.log`(環境変数なし。9 件失敗)
- `/private/tmp/claude-501/s/422979186549/scratchpad/baseline-vitest2.log`(環境変数あり。成功)
- `/private/tmp/claude-501/s/422979186549/scratchpad/baseline-mvn.log`

### フェーズ 0 の完了条件の判定

- Vitest・`BundledBootstrapThemeTest` ともに成功した(Vitest は Node 25 の環境要因を回避する環境変数つき)。
- 環境変数なしの 9 件失敗は、作業前から存在する環境要因として記録した。本タスクの変更とは無関係。

## 未対応事項・次にやること

- 環境変数なしでの `npm test` の失敗(Node 25 の `localStorage`)は、本タスクの範囲外。ユーザーへの報告事項として残す。
- 次: フェーズ 1(`suggest.js` へ移す。挙動は変えない)を `code-implementer` に依頼する。ただし、フェーズ 1 では `bindSuggestKeys` を一時的に export する(0003 の I-1)。
