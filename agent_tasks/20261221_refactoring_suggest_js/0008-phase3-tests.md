# 0008 フェーズ 3: T-01〜T-14 のテストをそろえる

日付: 2026-12-21
担当: code-implementer(テストの追加)、メイン(結果の再確認、README の追記)
プラン: `0002-work-plan.md` フェーズ 3・7 章、`0003`(T-07/T-11/T-12)、`0004`(T-11 の追加ケース)

## 実施した作業の概要

T-01〜T-14 に対応するテストを追加・拡充した。本番 JS(assets 配下)は変更していない(メインが `git status` と総行数 9987 行で確認)。テスト中に本番コードのバグは見つからなかった。

方針:
- タイマー依存は `vi.useFakeTimers()`、レスポンスの到着順は手で resolve する Promise で制御し、実時間待ちは使わない。
- 組み込み先(ヘッダー / トップ / 詳細検索)のテストを残して広げた。共通関数の単体テスト(`suggest.test.js`)だけで置き換えていない。既存テストは削除していない。
- トップ・詳細検索の組み込みテスト(`app.test.js`・`advance.test.js`)は、`suggest.js` のモックを残したまま、新しい describe でのみ `vi.importActual` の本物に切り替える(`beforeEach` で `mockImplementation(actual.attachSuggest)`、`afterEach` で `mockReset()`)。既存テストの前提を変えずに、本物の組み込みを検証できる。
- ヘッダーの組み込みテストは、`vi.resetModules()` で新しい search.js を読み込む(`attach()` はモジュールごとに 1 回だけ実行されるため)。
- トップの履歴の組み込みは、search.js も本物を使う `search-history.test.js` に置いた(`app.test.js` は search.js をモックしている)。`app.test.js` 側は `attachSearchHistory` を `{ close }` のスタブにして、送信とルート変更で `close()` が呼ばれることだけを確認する。

## 変更したファイル(`modules/fess/` 配下)

- `src/test/js/themes/bootstrap/suggest.test.js`(新規、1041 行、85 件)
- `src/test/js/themes/bootstrap/search.test.js`(describe.each に観点を追加。describe「header suggest — wiring into attach()」を追加)
- `src/test/js/themes/bootstrap/app.test.js`(describe「home suggest (real suggest.js)」を追加)
- `src/test/js/themes/bootstrap/advance.test.js`(describe「attach: all-words suggest」を追加。api.js のモックに `get` を追加)
- `src/test/js/themes/bootstrap/search-history.test.js`(`mount()` が履歴のコントローラーも返すように拡張。「通信中」「ヘッダー」「トップ」の describe を追加。既存テストへの影響なし)
- `src/main/webapp/themes/bootstrap/README.md`(メインが追記。後述)

変更していないもの: `BundledBootstrapThemeTest.java`(フェーズ 2 の状態のまま)、`pom.xml`、`src/main/resources/fess_config.properties`(ハッシュが 0005 の記録と一致)。

## README の追記

`src/main/webapp/themes/bootstrap/README.md`:
- assets 一覧に `suggest.js` の行を追加し、`search.js` の説明から `suggest` を外して「header search box and recent searches」を加えた。
- 「API endpoints consumed」の表で、`GET /suggest-words` を `search.js` の行から外し、`suggest.js` の行(`GET /suggest-words`)を追加した。
- 追記後も `BundledBootstrapThemeTest` は 136 件成功。

## T-01〜T-14 とテストケースの対応

略記: SG = `suggest.test.js`、SE = `search.test.js`、AP = `app.test.js`、AD = `advance.test.js`、SH = `search-history.test.js`。

| ID | テスト(ファイル「describe」> it の要旨) |
|---|---|
| T-01 | SG「request timing」: 150 ms 静止で 1 回だけ要求/連続入力は最後の文字列のみ・入力のたびに待ちを再開/1 文字から候補/前後の空白(半角・全角)のトリム/空・空白のみ(全角空白+タブ含む)は即閉じて要求なし/デバウンス中に空にすると予約済みの要求が取り消される/要求時点の入力値を使う。SE の既存 describe.each(attachSuggest/header)「an emptied box and Escape」を維持 |
| T-02 | SG「request parameters」: フィルターなしなら q・num・fn のみ/lang・label を要求時点の値で読む(attach 後に変更)/getter を毎回読む/配列はそのまま送る/空配列・undefined・null・文字列は送らない/値のあるフィルターだけ送る/矢印キーが始める要求も現在の値を使う。SE「header suggest — wiring into attach()」: 検索状態の現在の言語・ラベルを要求のたびに読む/どちらもなければ送らない。AP「home suggest (real suggest.js)」: ドロワーの言語を要求時点で送り、label は送らない。AD「attach: all-words suggest」: 要求時点の言語を送り、label は送らない |
| T-03 | SG「candidates」: API が返した順序・文字列で描画/候補なしで閉じる(空配列・`suggest_words` なし)/最初の応答が候補なしなら閉じたまま/API 失敗で何も起きず次の入力は処理される/HTML を含む候補はテキスト表示で何も実行されない/HTML 候補を確定すると入力欄にそのまま入る |
| T-04 | SE の既存 describe.each(attachSuggest/header)を維持。追加(両方の組み込み先): リスト非表示の Tab はブラウザーに任せる/Ctrl・Meta・Shift 併用の Enter・Escape・Tab は選択候補を確定・閉鎖しない。既存の「Shift+Tab does not confirm …」「a mouse click on a candidate confirms it …」「the mouse and the keys share one selection」を維持。SG「confirming a candidate」: submitOnSelect あり/なし、mousedown でフォーカスを奪わない |
| T-05 | SG「isImeKey」(isComposing、keyCode 229、両方、非 IME)。SE describe.each: IME キー(isComposing / keyCode 229)は選択候補を確定・閉鎖しない(追加)、既存の「leaves the keys of an IME composition … alone」。SE「attach — wiring」(ヘッダー組み込みの isComposing・229) |
| T-06 | SG「responses out of order」: 古い応答が最後に届いても最新の応答だけ表示/新しい応答が未着の間は古い応答を表示しない/古い応答が入力欄・リストを上書きしない/古い要求のエラーが新しい要求のリストを閉じない。SE describe.each 既存の「a response that is no longer wanted」 |
| T-07 | SG: describe.each「Escape」「blur」「close()」それぞれで、デバウンス中は要求が出ない/通信中の応答で候補が開かない/次の入力は提案される。SG「destroy()」: リストを閉じ、通信中・予約済みの要求を捨てる。SE「header suggest — wiring into attach()」: describe.each(送信 / `/search?q=old` → `/` / `/search/advance` / `/advance` / 別の結果画面)× 3 件(未開始の取得は作られない/通信中の応答で候補が出ない/開いている候補が閉じ、再入力で再び提案される)。AP: describe.each(送信 / 結果画面へのルート変更 / `/`(結果 → トップ) / `/search/advance`)× 3 件(履歴の `close()` が 1 回呼ばれることも検証)。AD: describe.each(送信 / `/` / `/search/advance` / `/advance` / 結果画面)× 3 件。SH「header search box — history request in flight」「home view (app.js) — history and suggest together」の describe.each(送信・ルート変更) |
| T-08 | SG「blur」: 離れて 150 ms は残り、その後に閉じる/150 ms 以内の再フォーカスで閉じない/タイマー発火時にすでにフォーカスが戻っていれば閉じない/再フォーカス後に出た候補は以前の blur のタイマーで閉じない/2 回目の blur は待ちを再開/blur 後に届いた応答でリストは開かない/2 つの入力欄のタイマーは独立/一方のタイマーが他方の候補を閉じない。SE 既存の「clears the dropdown on blur after the grace delay」(150 ms) |
| T-09 | SE「header suggest — wiring into attach()」>「a confirmed candidate runs the search once」: クリック/矢印キーで選んだ Enter・Tab/未選択の Enter ではフォーム自身の submit だけ(サジェストの二重 submit なし)。navigate が 1 回で、タイマー経過後も 1 回のまま、確定後の取得なし。AP「home suggest (real suggest.js)」: クリックで検索 1 回/選択後の Enter・Tab で検索 1 回。SG「confirming a candidate」: submitOnSelect で値を入れ、リストを閉じ、フォームを 1 回 submit(submit 時点でリストは閉じている)。SH「home view … together」: 入力で履歴が通常サジェストに切り替わり、サジェストのクリックで検索 1 回 |
| T-10 | AD「attach: all-words suggest」>「a confirmed candidate only fills the all-words box」: クリック/矢印キーで選んだ Enter・Tab(キーはフォームを submit しない)。「すべての語」に値が入り、他の欄(exact / any / none / time / lang / label)は維持、navigate 未呼び出し、form の submit イベントなし、フォーカスは「すべての語」に戻る |
| T-11 | SH(既存を維持・更新): 空欄のクリック / ArrowDown で履歴表示(フォーカスのみでは出ない)/入力で通常サジェストに切替/ゲスト・機能無効では取得しない/履歴選択で条件つき再検索(単体・ヘッダー)。0004 の追加(「attachSearchHistory — a request in flight」): 所有者の `close()`(送信・ルート変更)で破棄/入力で破棄(到着時に空欄でも)/Escape で破棄(未表示でも。キーはブラウザーに任せる)/破棄された要求の応答が、後続の要求の loading を終わらせない/開いているリストの `close()` で閉じ、再び開ける/何も開いていない `close()` は無害。各ケース後に再度クリックして履歴を開ける。「header search box — history request in flight」「home view (app.js) — history and suggest together」(送信・ルート変更後の履歴応答、入力 → 空に戻しても古い履歴は出ない、Escape、submit 後のサジェスト、ゲスト・機能無効、履歴選択の再検索が 1 回) |
| T-12 | SG「several boxes on one page」: 要求・リスト・選択が入力欄ごと/一方のデバウンスが他方の入力で再開・取消されない/一方の `close()` が他方に影響しない。SG「destroy()」: リスナーが外れる/2 回呼んでも・その後の `close()` も無害/destroy 時に待機中の blur は無害/同じ入力欄に再 attach でき、リスナーは 1 つだけ/以前のコントローラーは新しい attach に触れない。SG「a box that left the document」: DOM から外れた入力欄は応答で更新されない。SE「attach() called twice still wires the box once」(ヘッダー)。AP: トップを再訪しても 1 入力 1 要求・1 リスト/送信ごとに履歴 `close()` は 1 回。AD: 再生成で古い入力欄を解放(古い欄への応答は無視、新しい欄だけが動く)/複数回 attach してもリスナーは 1 組/再生成後もルート変更で表示中の画面のリストが閉じる。SH: トップ再訪で履歴リスト・要求が重複しない |
| T-13 | SG「ARIA state」: 表示時は expanded、候補 ID は入力欄ごとに一意、未選択/複数入力欄でも ID はページ内で一意/矢印キーに `aria-selected`・`aria-activedescendant` が追従し、常にリスト内の候補を指す/マウス選択も同様/応答でリストが置き換わると選択なし・削除済み候補への参照なし/Escape・クリック・Enter・Tab・blur・`close()`・空の応答・空欄にしたときに、expanded 状態・選択・削除済み候補への参照が残らない(8 通り)/blur で矢印キーの選択は破棄される |
| T-14 | 既存の送信・URL のテスト(SE「attach — wiring」、AP「home search form」、AD「attach: submit builds the /search URL」)を変更せず、すべて成功 |

## 検証結果(実装担当の報告に加え、メインが再実行して確認)

- Vitest(`NODE_OPTIONS=--no-experimental-webstorage npm test`): 29 ファイル成功、1399 件成功、1 件スキップ(既存のスキップ)、終了コード 0。実装担当が 3 回、メインが 2 回実行し、毎回同じ結果(フレーキーでない)。フェーズ 2 の 1214 件に対して +185 件(`suggest.test.js` の 85 件を含む)。
- カバレッジ: 全体 Stmts 92 / Branch 81.76 / Funcs 91.98 / Lines 93.8(閾値を満たす)。`suggest.js` は Stmts 99.01 / Branch 95.32 / Funcs 100 / Lines 100(フェーズ 2 時点は Stmts 97.04 / Branch 91.58 / Funcs 96.96 / Lines 98.17 で、`destroy()` が未カバーだった)。`search.js` 93.33、`app.js` 96.41、`advance.js` 87.98(いずれも Stmts)。`suggest.test.js` だけで測ると 93.59 / 83.17 / 100 / 98.78(未カバーは 135-136 行の Tab 確定。ほかのテストで実行される)。
- `BundledBootstrapThemeTest`: Tests run 136、Failures 0、Errors 0、Skipped 0(README の追記後も同じ)。
- ミューテーション確認(実装担当、スクラッチ上のコピーで実施。本番コードは未変更): 主要な処理を 28 通りに壊したところ、26 通りはテストが落ちた。残り 2 通り(blur 時の旧タイマー解除と、focus 時のタイマー解除)は、片方を外しても他方が補うため落ちないが、両方を同時に外すと落ちる。テストとしては有効。

## 判断・注意点

- 既存の順序依存(本タスクの変更によるものではない): `--sequence.shuffle` で実行すると、既存の次のテストが落ちることがある(通常の順序では常に成功)。`app.test.js` の「registers the error-meta route first …」「shows the error page instead of the login prompt …」と、`search.test.js` の「attach — wiring」(トップレベルの `attach()` を最初に呼ぶ前提)。新規テストを除外しても `app.test.js` の 2 件は再現する。今回追加したテストはシャッフルでも安定するように作った(例: `advance.test.js` の `attachSuggest` 呼び出し回数のアサートに `mockReset()` を追加)。本タスクの範囲外。
- トップの再訪のテストは、再訪ごとに `advanceTimersByTimeAsync(0)` でマイクロタスクを流す。実ブラウザーでは再訪ごとにフォーカス処理が流れるが、同期的に連続再訪する模擬だと見出しへのフォーカスで入力欄が blur され、保留中の取得が取り消されるため。テスト側の模擬の問題で、本番の不具合ではない。

## 未対応事項・次にやること

- フェーズ 4(実機確認。8081、verify-fess): 8081 の空きと `.fess-dev/admin-password` の存在を確認し、ビルド・起動はメイン、画面操作は `fess-verifier`。IME 変換中の挙動は自動テスト(T-05)で確認済みで、実機の手動確認はユーザーに依頼する(結果が出るまで「未確認」)。
- フェーズ 5(レビュー): `code-reviewer` と `test-reviewer`。レビュー対象に `suggest.test.js`・`search.test.js`・`app.test.js`・`advance.test.js`・`search-history.test.js` と README を含める。作業ツリーの差分全体ではなく、ファイル一覧と比較基準(HEAD `2ce50b4ca`)を明示する(`pom.xml`・`fess_config.properties` が混在するため)。
- 本番 JS のコード量の最終比較(10002 → 9987 行、-15)は、フェーズ 5 のレビュー前に再計測する。
