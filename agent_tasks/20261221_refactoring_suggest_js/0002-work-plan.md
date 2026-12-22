# 0002 作業プラン: 検索フォームのサジェスト処理の共通化

日付: 2026-12-21
作成: planner(`PLAN_READY`)。承認状況は末尾の「承認」を参照。

## 1. 目的とゴール

ヘッダー(`#query`)、トップ(`#contentQuery`)、詳細検索の「すべての語」の 3 つの入力欄が、新設する `assets/suggest.js` の同じ実装を使うようにする。ヘッダー専用の実装は削除する。画面ごとの違いは、利用側が渡すオプションと、返り値のコントローラーで表す。

受け入れ基準:
- 要件定義 9 章の完了条件をすべて満たすこと。
- 次の 2 つが成功すること。
  - `src/test/js` の Vitest(カバレッジ閾値を含む)
  - `mvn test -Dtest=BundledBootstrapThemeTest`
- 8081 の実機確認で、6 章の項目が期待どおり動くこと。
- code-reviewer・test-reviewer・task-reviewer の指摘のうち、Critical と Important がなくなっていること。

## 2. 確定事項・前提

確定事項(0001):
- D-01: blur 後に閉じるまでの待ち時間は、全画面で 150 ms にする。
- D-02: 通常候補を閉じるときは、全画面で DOM を削除する。あわせて `aria-expanded=false` にし、`aria-activedescendant` を外し、選択状態を捨てる。
- D-03: フォーム送信時と画面離脱時に、デバウンス中・通信中の取得を全画面で無効にする。
- D-04: ラベル条件を送るのはヘッダーだけ(現状のまま)。
- blur の遅延処理は、入力欄に再びフォーカスが戻っていれば閉じない。
- API エラーはこれまでどおり何もしない。
- 実機確認は verify-fess で 8081 を使う。8080 はユーザーのものなので、比較のために見るだけにする。

前提:
- 作業対象は `modules/fess` の HEAD(`2ce50b4ca`)。フェーズ 0 で、要件の調査時点から差分がないことを確かめる。
- search.js から再 export はしない。`bindSuggestKeys` は suggest.js の中だけで使い、export しない。

### 設計判断(このプランで決める。プラン承認で合わせて承認を得る)

| ID | 判断 | 内容 | 理由 |
|---|---|---|---|
| P-01 | モジュール構成 | `assets/suggest.js` を新設する。`attachSuggest`・`bindSuggestKeys`(非公開)・`isImeKey`(export)を移す。import するのは `./api.js` だけにする。search.js・app.js・advance.js は `./suggest.js` から import する。 | 循環 import を避ける。0001 の前提どおり。 |
| P-02 | API の形 | `attachSuggest(input, dropdown, { submitOnSelect?, lang?, label? })` が `{ close(), destroy() }` を返す。`lang` と `label` は配列か、配列を返す関数(getter も可)。リクエストを送るたびに読み直し、空なら送らない。基本パラメーター(`q`、`num:10`、`fn`)は共通処理の中で固定する。 | 既存の `lang` オプションと同じ形にそろえる。汎用の `params()` コールバックは今の要件では使い道がないので、作らない。 |
| P-03 | 確定時の処理 | 既存の `submitOnSelect` を残す。true のとき: 入力欄に値を入れて close し、`input.form` に submit イベントを 1 回だけ送る(ヘッダー・トップ)。false のとき: 入力欄に値を入れて close し、フォーカスを入力欄に戻す(詳細検索)。 | ヘッダーの `choose` は submitOnSelect と同じ動きをしている。既存の Java テストや API との互換性も保てる。 |
| P-04 | 候補のクリック | 候補 `li` ごとの mousedown で確定する(今の attachSuggest と同じ)。ヘッダーにあった dropdown 全体への mousedown 委譲は削除する。 | 確定処理の重複を防ぐ(T-09)。 |
| P-05 | close() | タイマーを止め、seq を進め、dropdown の子要素をすべて削除する。あわせて `d-none` を付け、ARIA をリセットし、`discardSelection` を呼ぶ。今の attachSuggest の `clear()` と同じ。 | 履歴が開いている間は `bindSuggestKeys` が処理を譲るので、Escape や Enter で履歴が消えることはない。送信時や画面離脱時に履歴ごと閉じるのは、トップの今の挙動と同じ。履歴側は状態を DOM から判定しているので、再度開いたときに壊れない。 |
| P-06 | blur | 遅延 150 ms で閉じる。focus したらタイマーを止める。タイマーが動いたときも `document.activeElement === input` なら閉じない。タイマーは入力欄ごとに持つ。 | R-03、T-08 |
| P-07 | 古いレスポンスの破棄 | 既存の seq と `isCurrent()` の判定に加えて、`destroy` 済みか `!input.isConnected` のレスポンスも捨てる。 | R-07(切り離された DOM を更新しない)。詳細検索は画面を作り直すため。 |
| P-08 | destroy API | 用意する。close したうえで、input と dropdown に付けたリスナーをすべて外す。外し方は `AbortController` の signal を使うか、ハンドラーを保持して外すかで、実装時に選ぶ。詳細検索の `attach()` で、前回のコントローラーの destroy を呼ぶ。 | R-07(「必要に応じて」解除できること)。詳細検索の再生成でテストしやすい形になる。 |
| P-09 | 二重 attach の防止 | suggest.js の中で `WeakMap<input, controller>` を持つ。同じ入力欄に 2 回目の attach があれば、既存のコントローラーを返す。各画面の既存のガード(`attached`、`dataset.suggestAttached`)は残す。 | R-07、T-12 |
| P-10 | 画面離脱と送信時の無効化(D-03) | 共通処理はルーターに依存させない。利用側が `close()` を呼ぶ。ヘッダー: `ensureRouteListener` と submit ハンドラーで呼ぶ。トップ: 送信時と、`fess:route:change` で呼ぶ(リスナーは `dataset.suggestAttached` のガードの中で 1 回だけ登録する)。詳細検索: 送信時と、`/advance` 以外への `fess:route:change` で呼ぶ(リスナーはモジュール変数で 1 回だけ登録する)。 | 要件 7 章で、共通処理はルーターに直接依存しないことになっている。 |
| P-11 | ヘッダーの候補 ID | `query-suggest-N` に変える(`input.id + "-suggest-" + i`)。 | R-08(入力欄ごとに一意)。CSS からの参照はない。 |
| P-12 | 検索履歴との境界 | `attachSearchHistory` は search.js に残し、`isImeKey` を suggest.js から import する。履歴項目の `stopPropagation` は残す(害はない)。委譲 mousedown を前提にしたコメントは直す。 | 要件 3.2(履歴機能そのものは作り直さない) |

廃止する(R-01):
- search.js の `suggestTimer`、`suggestSeq`、`headerSuggestKeys`、`renderSuggestItems`、`showSuggest`、`hideSuggest`、`cancelHeaderSuggest`
- ヘッダーの input・blur のハンドラーと、dropdown の委譲 mousedown

`routeListenerAttached` は、ルートリスナーのガードとして残す。

## 3. 影響範囲

本体(`modules/fess/src/main/webapp/themes/bootstrap/assets/`):
- `suggest.js`(新規)
- `search.js`
  - 削除・移動: 1505-1580(ヘッダー専用処理)、1606-1875(`bindSuggestKeys`・`attachSuggest`)、1903-1914(`isImeKey`)
  - 置き換え: 2045-2057(`ensureRouteListener`)、2376-2378(送信時の無効化)、2478-2509(ヘッダーの組み込み)
  - 履歴のコメントを直す: 1936-1937、1971-1972
- `app.js:6, 207-227, 243-261`(import の変更、送信時の close、ルートリスナー)
- `advance.js:9, 309, 677-685`(import の変更、destroy・close、ルートリスナー)

テスト(`modules/fess/src/test/`):
- `js/themes/bootstrap/suggest.test.js`(新規。共通処理の単体テスト)
- `search.test.js`
  - import を suggest.js に変える
  - `mountSuggestBox` の `itemId` を `query-suggest-` に変える
  - 期待値を直す: 2156、3172、3181 行
  - `describe("attachSuggest")` 1994-2113 と `describe("attachSuggest — arrow keys, input-specific")` 2993 以降は、suggest.test.js に移すか、import だけ変える(どちらにするかは実装時に決める)
  - `describe.each(["attachSuggest","header"])` は残して広げる
- `search-history.test.js`
  - import(37 行)
  - ID の期待値(606、654 行)
  - `d-none` で隠すだけだった頃の前提(473 行、629 行付近)を、D-02 に合わせて直す
- `app.test.js`、`logout-flow.test.js`、`logout-login-required.test.js`、`logout-optional-login.test.js`
  - search.js のモックから `attachSuggest` を外し、必要なら suggest.js をモックする
  - app.test.js は、トップの組み込みテストで本物の suggest.js を使う(api.js はモック)
- `advance.test.js`
  - search.js のモック(14-16 行)を外す
  - 詳細検索の組み込みテストで本物の suggest.js を使う
- `java/org/codelibs/fess/theme/BundledBootstrapThemeTest.java`
  - `test_searchJs_suggestForwardsLangAndLabel`(368)
  - `test_advanceSuggestWired`(471-476)
  - `test_homeSuggestWired`(1184-1188)
  - `test_searchJs_homeSuggestSubmitsOnSelectOptIn`(1646)
  - `test_appJs_homeSuggestEnablesSubmitOnSelect`(1661)
  - `test_advanceJs_keepsSuggestFillOnly`(1673)
  - いずれも検査先を suggest.js に変えるか、新しい呼び出し形に直す。検査の意図は変えない。

(`test_searchJs_suggestForwardsLangAndLabel` と `test_homeSuggestWired` は、0001 の移行対象一覧に抜けていたもの。プランで追加した。)

変更しないもの: `index.html`、CSS、サーバー側、CSP(0001 で確認済み)。

## 4. 調査フェーズ

置かない。外部の仕様で決まる判断がないため。`addEventListener` の `signal` オプションと jsdom の対応は、実装時に Vitest で確かめれば足りる。jsdom で使えなければ、ハンドラーを保持して外す方式にする(P-08)。

## 5. 設計フェーズ

設計書は置かない(system-designer は使わない)。設計判断は、2 章の P-01〜P-12 をプラン承認で確定する。実装中に P-01〜P-12 と食い違う必要が出たら、そのフェーズで止め、作業記録を残してユーザーに確認する。

## 6. 実装・テスト・確認のフェーズ

### フェーズ 0: ベースライン(担当: メイン)
- `modules/fess` の HEAD SHA を記録する。これをレビューの比較基準にする。要件の調査コミット `2ce50b4ca` との差分を確かめる。
- 実装前の結果と、カバレッジの数値を記録する。
  - `cd modules/fess/src/test/js && npm test`
  - `cd modules/fess && mvn test -Dtest=BundledBootstrapThemeTest`
- 完了条件: 両方とも成功していること。失敗していれば、作業前の状態として記録する。

### フェーズ 1: suggest.js へ移す(挙動は変えない)(担当: code-implementer)
- `attachSuggest`・`bindSuggestKeys`・`isImeKey` を suggest.js に移す(P-01)。
- search.js・app.js・advance.js の import を移す。
- テストの import とモックを移す。
- Java の静的テストのうち、検査先のファイルが変わるもの(368 以外の 5 つ)を移す。
- この段階では、ヘッダーの専用実装と挙動はそのまま残す。
- 完了条件: Vitest と BundledBootstrapThemeTest が成功し、既存テストの期待値が変わっていないこと(import とモックの差し替えだけ)。
- 依存: フェーズ 0

### フェーズ 2: 共通処理の拡張とヘッダーの移行(担当: code-implementer)
- suggest.js に次を入れる。
  - P-02: `label`、リクエスト時に読み直す
  - P-06: blur 150 ms、再フォーカスの扱い
  - P-07: isConnected・destroyed の判定
  - P-08: destroy
  - P-09: WeakMap
  - コントローラーを返す
- ヘッダーを `attachSuggest(input, dropdown, { submitOnSelect: true, lang: () => state.lang, label: () => state.fields?.label || [] })` に移す(lang・label は関数で、リクエストのたびに読む)。
  - 2 章の「廃止する」に挙げたものを削除する。
  - `ensureRouteListener` と submit ハンドラーは `close()` に置き換える(P-10)。
- トップと詳細検索に D-03 を組み込む(P-10)。詳細検索では destroy も呼ぶ。
- 既存テストの期待値を、確定した変更(ID、D-01、D-02、D-03)に合わせて直す。
- `test_searchJs_suggestForwardsLangAndLabel` を移す。
- 完了条件:
  - Vitest と BundledBootstrapThemeTest が成功すること。
  - 次の grep で assets 配下にヒットがないこと: `suggestTimer|suggestSeq|headerSuggestKeys|showSuggest|hideSuggest|renderSuggestItems|cancelHeaderSuggest|suggest-item-`
  - 共通処理に、画面 ID(`#query` など)による分岐がないこと。
- 依存: フェーズ 1

### フェーズ 3: T-01〜T-14 のテストをそろえる(担当: code-implementer)
- 7 章の対応表で「追加」となっているテストを書く。
- タイマーは `vi.useFakeTimers` で、到着順は手で resolve する Promise で制御する。
- 組み込み先のテスト(header / home / advance)を残して広げる。共通処理の単体テストだけで置き換えない。
- 完了条件:
  - T-01〜T-14 の全項目について、対応するテストケース名を作業記録に書き出していること。
  - Vitest がカバレッジ閾値を含めて成功し、suggest.js のカバレッジが表に出ていること。
  - BundledBootstrapThemeTest が成功すること。
- Java を変えた場合は `mvn formatter:format` をかけてよい(任意)。
- 依存: フェーズ 2

フェーズ 1〜3 はそれぞれ別の作業記録にする。

### フェーズ 4: 実機確認(担当: ビルド・起動・停止はメイン、画面操作は fess-verifier)

メインが行う準備:
- `.claude/skills/verify-fess/scripts/fess-dev.sh status` で、8081 が空いているか確かめる。使用中なら止めずに、使っているプロセスを報告する。
- `.fess-dev/admin-password` があるか確かめる。
- `build`(timeout 600000)と `start` を行う。

fess-verifier に依頼する内容(playwright-cli、セッション `-s=fess`、http://localhost:8081。各候補 ID のスクリーンショットと `requests` の結果を残す):
1. ヘッダー(`/search?q=` に意味のある語。ラベルの条件があれば `fields.label=` を付ける)
   - 1 文字入力で候補が出る。
   - `suggest-words` のパラメーター: `q`、`num=10`、`fn` 3 つ、lang、label。
   - 空白だけの入力で候補が閉じる。
   - ArrowDown/Up で選択と復元ができる。
   - Escape で閉じて、入力文字列が元に戻る。
   - Enter とクリックのどちらでも、検索リクエストが 1 回だけ出る。
   - 候補 ID が `query-suggest-N` で、`aria-expanded` と `aria-activedescendant` が状態と合っている。
   - blur から約 150 ms で閉じ、閉じたあと DOM が空になる。
2. トップ(`/`)
   - 候補が出る。
   - ドロワーで言語を選んだあとの lang パラメーター。
   - クリックで検索が 1 回だけ実行される。
3. 詳細検索
   - 候補をクリックすると「すべての語」に値が入るだけで、ページは移動しない。ほかの入力値はそのまま残る。
   - 詳細検索を 2 回開き直したあと、1 回の入力で `suggest-words` が 1 回だけ出る(重複登録がない)。
4. 検索履歴(admin でログイン。パスワードは `.fess-dev/admin-password` から読み、`fill` の出力は捨てる)
   - 意味のある語で 2〜3 回検索したあと、空の入力欄をクリックすると履歴が出る。フォーカスしただけでは出ない。
   - 入力すると通常の候補に切り替わる。
   - 履歴を選ぶと、条件つきで検索し直す。
   - トップとヘッダーの両方で確かめる。
5. 入力直後に戻るボタンで別の画面へ移ったあと、候補が出ない(タイミングによるので、できる範囲で行う)。
6. コンソールにエラーが出ていないこと。

データを変える操作:
- 検索の実行で、検索ログと admin の検索履歴が増える(0001 の方針で了承済み)。意味のない語は繰り返さない。
- 単語の追加・削除、クロール、ジョブ実行、設定変更は行わない。

IME の変換中の挙動は、自動テスト(T-05)で確かめる。実機ではユーザーに手動確認を頼み、結果が出るまでは「未確認」として作業記録に残す。

完了条件: 1〜6 の結果(未確認の項目は理由つき)が作業記録にあり、メインが `fess-dev.sh stop` で 8081 を止めていること。

依存: フェーズ 3

### フェーズ 5: レビュー(担当: code-reviewer と test-reviewer を並列で)
- 対象: 3 章に挙げた本体とテストのファイル。
- 比較基準: フェーズ 0 で記録した SHA と、作業ツリーの差分。
- 渡す文脈: `agent_tasks/20261221_refactoring_suggest_js/` の 0000、0001、このプラン、フェーズ 1〜4 の作業記録。
- code-reviewer の観点:
  - R-01〜R-08 と P-01〜P-12
  - 共通処理の中に画面ごとの分岐がないこと
  - 確定処理が二重に走らないこと
  - 非同期処理の取り消し漏れ
  - XSS(textContent で描画しているか)
- test-reviewer の観点:
  - T-01〜T-14 がすべて押さえられているか
  - 組み込みテストが残っているか
  - fake timer と Promise を使ったテストが毎回同じ結果になるか
- 依存: フェーズ 4

レビュー指摘への対応:
- Critical / Important: code-implementer が直し、Vitest と BundledBootstrapThemeTest を通し、同じレビュアーに再レビューを頼む。挙動が変わる修正なら、関係する実機確認の項目もやり直す。
- Suggestion / Nitpick: 対応するかを判断し、作業記録に理由を残す。
- 「指摘なし」になるか、Critical / Important がなくなるまで、フェーズ 5 は完了にしない。

### フェーズ 6: タスクレビュー(担当: task-reviewer)
- 行う。実装フェーズが 3 つあり、セッションをまたぐ見込みもあるため。
- フェーズ 5 と、その作業記録が終わってから行う。
- 渡す文脈: タスク名(`agent_tasks/20261221_refactoring_suggest_js/` の下すべて)。
- 観点: 要件、確定事項、P-01〜P-12、作業記録、実際の差分が食い違っていないか。完了条件と未確認項目の扱い。
- Critical / Important は該当フェーズに戻して直し、もう一度 task-reviewer にかける。Suggestion / Nitpick は判断して作業記録に残す。「指摘なし」になるか、Critical / Important がなくなるまで、タスクは完了にしない。

## 7. 要件とテストの対応表

| 要件 | 満たすフェーズ | 確認方法 |
|---|---|---|
| R-01 共通化・廃止 | 1, 2 | grep(フェーズ 2 の完了条件)、BundledBootstrapThemeTest、code-reviewer |
| R-02 取得 | 2 | T-01, T-02 |
| R-03 非同期 | 2 | T-06, T-07, T-08, T-03(エラー) |
| R-04 描画・選択 | 2 | T-03, T-04, T-09, T-10 |
| R-05 キー・IME | 1(移動のみ) | T-04, T-05 |
| R-06 履歴 | 2 | T-11、実機 4 |
| R-07 ライフサイクル | 2 | T-07, T-12、実機 3・5 |
| R-08 ARIA | 2 | T-13、実機 1 |

| テスト | ファイル(区分) | 内容 |
|---|---|---|
| T-01 | suggest.test.js(追加)、search.test.js の describe.each(header / attachSuggest) | 150 ms のデバウンス、空と空白だけで即座に閉じる、連続入力でリクエストが 1 回になる |
| T-02 | suggest.test.js(lang・label を関数で渡し、attach 後に値を変える)、search.test.js(header: `state.lang` と `state.fields.label`)、app.test.js(home: `#langSearchOption`、label を送らない)、advance.test.js(詳細検索の言語、label を送らない) | 各画面の現在の条件でパラメーターが送られる |
| T-03 | suggest.test.js(追加) | 候補なしで閉じる、reject で何も起きない、`<img onerror>` を含む候補が textContent で出る |
| T-04 | search.test.js の describe.each(既存を維持。header の ID を変える) | 矢印キー、Enter、Tab、Escape、修飾キー、マウス |
| T-05 | search.test.js / suggest.test.js(既存を維持し、isComposing と keyCode 229 を両方の組み込み先で確かめる) | IME のキーを奪わない |
| T-06 | suggest.test.js、search.test.js(header) | 応答順が逆転しても、最新の応答だけが出る |
| T-07 | suggest.test.js(Escape、blur、close() を、デバウンス中と通信中それぞれで)、search.test.js(header の submit と route:change)、app.test.js(home の submit と route:change)、advance.test.js(submit、route:change、destroy) | 不要になった取得が無効になる |
| T-08 | suggest.test.js(追加) | blur して 150 ms 以内に再フォーカスすると閉じない。新しい候補が残る。2 つの入力欄のタイマーが互いに干渉しない |
| T-09 | search.test.js(header: クリック 1 回・Enter 1 回で submit と navigate が 1 回)、app.test.js(home: navigate 1 回) | 検索が 1 回だけ実行される |
| T-10 | advance.test.js(追加。本物の suggest.js を使う) | 値が入るだけで、ほかの欄は残り、navigate が呼ばれない |
| T-11 | search-history.test.js(既存の更新と追加) | 履歴の表示、候補への切り替え、ログインと機能フラグの条件、履歴の再検索、close() 後に履歴を開き直せる |
| T-12 | suggest.test.js(同じ入力欄への二重 attach、2 つの入力欄の独立)、advance.test.js(attach を 2 回 → 古い入力欄に送られた応答が無視される、リクエストが重複しない)、app.test.js(再訪) | 状態が独立し、登録が重複しない |
| T-13 | suggest.test.js(追加) | 表示・選択・閉じたときの aria-expanded、aria-activedescendant、aria-selected、ID の一意性 |
| T-14 | 既存の search.test.js、app.test.js、advance.test.js の送信・URL のテストが通ること。実機 1〜4 | 意図しない変更がない |

## 8. テスト方針

- 実行するコマンド:
  - `cd /Users/yfujita/fuji/n2sm/fess/fess-suggest-workspace/modules/fess/src/test/js && npm test`(vitest run --coverage、閾値: statements 78 / lines 80 / functions 78 / branches 60)
  - `cd /Users/yfujita/fuji/n2sm/fess/fess-suggest-workspace/modules/fess && mvn test -Dtest=BundledBootstrapThemeTest`
- 各フェーズの終わりに両方を実行する。
- 既存テストの期待値を変えるのは、確定した変更(D-01〜D-03、P-11、R-03 の補足)によるものだけにする。変えた箇所は作業記録に一覧で残す。

## 9. リスクと対策

| リスク | 対策 |
|---|---|
| ヘッダーの close が DOM を削除するようになり(D-02)、履歴と干渉する | P-05 の根拠をテスト(T-11)で確かめる。履歴を開き直せることと、Escape・Enter が履歴に処理を譲ることを確かめる。 |
| app.js が suggest.js を直接 import するため、logout 系のテストのモックが合わなくなる | フェーズ 1 でモックを移し、全テストを実行する。 |
| AbortSignal を使ったリスナー解除が jsdom で動かない | ハンドラーを保持して外す方式に切り替える(P-08)。 |
| カバレッジが閾値を下回る | フェーズ 3 で suggest.test.js を充実させる。移した分は既存テストで押さえられている。 |
| Java の静的テストを直すときに、検査の意図が薄まる | 意図(submitOnSelect の opt-in、詳細検索は値を入れるだけ、lang・label を送る)を保ったまま、検査先を移す。code-reviewer の確認対象にする。 |
| 実機確認で検索ログが増える | 意味のある語で、最小限の回数にする。 |

ロールバック: コミットしないので、`git -C modules/fess checkout -- <files>` で戻し、suggest.js と suggest.test.js を削除する。フェーズごとに作業記録を残しているので、どこまで戻すか判断できる。

## 10. 未解決事項

- IME の変換中の実機確認は、ユーザーの手動確認待ち。
- 8081 の空きと `.fess-dev/admin-password` があるかは、フェーズ 4 の開始時に確かめる。
- D-04(全画面でラベル条件をそろえるか)は、このタスクの範囲外。

## 判断理由

1. 設計書を置かない理由
   - 判断の大部分は 0001 で決まっている(モジュール構成、import の方針、D-01〜D-04、履歴との境界)。
   - 残る判断(API の形、destroy の要否、submitOnSelect の表し方、ルートとの境界)は、フロントエンドの 1 モジュールの中に閉じている。
   - P-01〜P-12 として表にまとめれば、プラン承認で十分に合意できる。
   - system-designer と document-reviewer を往復させるコストに見合わないと判断した。
2. destroy を用意する理由: 詳細検索の再生成(R-07、T-12)をテストできる形で表すため。ルーターとの連携は、要件 7 章に従って利用側の責任にした(P-10)。
3. submitOnSelect を残す理由: ヘッダーの確定処理と同じ動きなので、新しいコールバックを作る必要がない。既存の API と Java テストとの互換性も保てる。
4. タスクレビューを行う理由: 実装フェーズが 3 つあり、セッションをまたぐ見込みもあるため。

## ユーザーに承認を求める事項

- このプラン全体。特に、設計判断 P-01〜P-12 の承認。
- 次の挙動変更(いずれも確定事項から導かれるもの)を了承するか。
  - ヘッダーの候補 ID が `query-suggest-N` に変わる。
  - ヘッダーで送信・画面離脱したとき、表示中の履歴の DOM も削除される(今のトップと同じ挙動)。
  - トップと詳細検索で、送信・画面離脱時に取得を無効にする。
  - 再フォーカスしたときは blur による閉じ処理を行わない。

## 承認

- 状態: 承認待ち(2026-12-21 時点)
