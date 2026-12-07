# 0001 作業プラン: サジェストの矢印キー操作を修正する

(planner の作成したプランを保存したもの。ユーザー承認待ち)

## 1. 目的とゴール

### 目的
bootstrap テーマ(SPA)のサジェストを、Google 検索のように上下の矢印キーで操作できるようにする。

### 完了条件(受け入れ基準)
1. 次の3つの入力すべてで、上下キーによるサジェスト操作ができる。
   - ヘッダー検索 `#query` と `#suggest-dropdown`
   - ホーム検索 `#contentQuery` と `#home-suggest-dropdown`
   - 詳細検索の「すべての単語」欄(`#adv-all-suggest`)
2. サジェストが非表示で入力欄に文字がある状態で ↑/↓ を押すと、現在の入力内容でサジェストが取得・表示される。
3. サジェスト表示中は ↑/↓ で選択が移動し、選択中の項目が視覚的にもはっきり分かる。
4. Enter / Tab / Esc / マウスクリックが期待どおり動く(4.2 の挙動仕様)。
5. 入力欄が空のときの検索履歴(`attachSearchHistory`)と競合しない。
6. 既存の vitest と `BundledBootstrapThemeTest` が通り、新規テストが追加されている。
7. ユーザーの実機確認(フェーズ6)で OK が出る。

## 2. 確定事項・前提

- 対象は `modules/fess` のみ。成果物は JS と、必要なら CSS。
- 実機確認はユーザーが行う。実装中は vitest(jsdom)で検証する。
- 要件定義(`0000`)は変更しない。コミットは明示指示があるまで行わない。
- 新しい UI 文言は追加しない(i18n 変更なし)。
- 以下は推奨案で進める判断。承認時にユーザーが覆せる。
  - D1: 選択の移動方式は現行ヘッダー踏襲(強調表示のみで入力欄の文字は変えず、端で循環)。Google 風(移動のたびに入力欄へ候補を書き込み、末尾の次で元入力へ戻る)は今回採用しない。理由: 現行ヘッダー・検索履歴の挙動を変えずに済む / 元入力の保持・復元の新しい状態が要る / IME との相互作用が増える。
  - D2: ヘッダーの重複実装は、キー操作ロジックの共通化に限定して整理する。取得・描画・ID 体系・マウス処理の統合はしない。
  - D3: 非表示時の ↑/↓ はサジェストを表示するだけで選択しない。次の押下で選択が動く(検索履歴と同じ挙動)。

## 3. 原因の調査結果と確定方法

### 3.1 コード調査で判明した原因

| # | 対象 | 原因 | 根拠 |
|---|---|---|---|
| A | ホーム・詳細検索 | `attachSuggest` に keydown ハンドラが一切ない(主因) | `search.js:1572-1622` |
| B | ヘッダー | keydown はあるが、ドロップダウンが閉じていると何もしない。「非表示時の ↑/↓ で現在入力からサジェスト表示」を満たさない | `search.js:2232-2234` |
| C | 全画面 | 選択項目の文字色が背景に溶けて見えにくい可能性が高い。Bootstrap の `.list-group-item.active` は `color:#fff` だが、`styles.css:25,32` は `background` だけを薄グレーに上書きし `color` を上書きしていない | `styles.css`, `bootstrap.min.css` |
| D | 副次的 | 取得結果の古い応答が新しい状態を上書きできる。Enter 直後に debounce の描画が走り、検索後にサジェストが開くことがある | `render()` / `showSuggest()` に世代管理なし |

### 3.2 確定方法
1. 【自動】修正前に失敗する vitest を先に書いて A・B・D を再現する(フェーズ1)。
2. 【ユーザー確認】C は jsdom で検証できない。フェーズ6でヘッダーのサジェスト表示中に ↓ を押したとき選択項目が読めるか確認してもらう(DevTools で `.list-group-item.active` の computed color が `#fff` かを見る方法も併記)。
3. 画面ごとの症状の違い(ホーム・詳細は完全に無反応、ヘッダーは表示中のみ動く)が原因と整合するかをフェーズ6で突き合わせる。

## 4. 解決策の検討

### 4.1 方式の比較

| 案 | 内容 | 評価 |
|---|---|---|
| 1 | `attachSuggest` にだけキー操作を足す | 変更は最小だがキー処理が2か所に残り、ヘッダーの B は別途パッチが要る。再発しやすい |
| **2(推奨)** | キー操作だけを内部共通関数に切り出し、`attachSuggest` とヘッダーの両方から使う | キー仕様の一本化と B の解消を同時に達成。ID・`hideSuggest` の他用途・`state.fields.label` に触れず回帰リスクが小さい |
| 3 | ヘッダーも `attachSuggest` に置き換える | 重複は消えるが ID 体系変更でテストが壊れ、`BundledBootstrapThemeTest` の文字列固定や label フィルタの整理も必要。過剰なのでスコープ外 |

### 4.2 設計と挙動仕様(推奨案)

共通キー処理を `search.js` に内部関数として追加する(仮名 `bindSuggestKeys(input, dropdown, { open, hide, choose })`)。

- `open(q)`: 現在の入力で取得して表示。ヘッダーは既存 `showSuggest(q)`、`attachSuggest` は既存 `render(q)`。
- `hide()`: 閉じる。`aria-expanded=false`、`aria-activedescendant` 削除、debounce タイマー取消、進行中リクエストの無効化。
- `choose(text)`: 入力欄へ反映。ヘッダーは反映 + `hideSuggest()` + `form.dispatchEvent(new Event("submit"))`。`attachSuggest` は既存 `choose`(`submitOnSelect` に従う)。
- 選択中の項目は DOM の `.active` から導出することを推奨(検索履歴と同じ流儀)。描画のたびに選択をリセット。

| 状態 | キー | 挙動 |
|---|---|---|
| 共通 | IME 変換中(`isImeKey`) | 何もしない |
| 共通 | 検索履歴リスト表示中(`.search-history-item` あり) | 何もしない(履歴側が処理) |
| 表示中 | ↓ | 次の項目。未選択は先頭、末尾の次は先頭へ循環。`preventDefault` |
| 表示中 | ↑ | 前の項目。未選択と先頭は末尾へ循環。`preventDefault` |
| 表示中 | Enter(選択あり) | `preventDefault` し選択項目を `choose` で確定 |
| 表示中 | Enter(選択なし) | リストを閉じ、フォームの既定 submit に任せる |
| 表示中 | Tab(選択あり) | `preventDefault` し `choose`(現行踏襲) |
| 表示中 | Tab(選択なし) | 何もしない |
| 表示中 | Esc | リストを閉じる。`type=search` の Esc で入力が消える既定動作は `preventDefault` で抑える |
| 非表示 | ↑/↓、入力が trim 後に空でない | `preventDefault`、debounce 取消、`open(現在入力 trim)` を即時実行。選択はしない |
| 非表示 | ↑/↓、入力が空 | 何もしない(履歴が処理) |
| 非表示 | Ctrl/Meta/Shift 併用の ↑/↓ | 何もしない。Alt 併用は通常と同じ |
| 非表示 | 既に `defaultPrevented` | 何もしない |

補足:
- 取得結果 0 件のときは閉じたまま。
- ARIA: 移動のたびに `aria-selected` と入力欄の `aria-activedescendant` を更新。閉じる・再描画・確定で `aria-activedescendant` を削除。`attachSuggest` の `li` にも `aria-selected="false"` を付ける。
- マウス: 既存どおり mousedown で確定(ホームは `submitOnSelect: true` で検索実行、詳細検索は入力へ反映のみ)。
- 詳細検索(`submitOnSelect` なし): Enter・Tab で選択確定すると入力欄へ反映するだけでフォームは submit しない。選択なしの Enter は通常どおり submit。
- 履歴との共存: リスナー登録順(サジェスト側が先、履歴側が後)を維持。履歴側の条件(`!ev.defaultPrevented` かつ入力が空)は変更しない。
- 古い応答の破棄: 取得ごとに世代番号を持ち、`hide()` と新しい取得で更新。応答時に世代が違えば捨てる。履歴表示中に返った遅い応答がリストを置き換える既存挙動(`search-history.test.js:444` 付近)は壊さない。
- Enter または確定時に未発火の debounce タイマーを取り消す(D 対策)。
- CSS(`styles.css`): `#suggest-dropdown .list-group-item.active` と `.suggest-dropdown .list-group-item.active` に `color: var(--bs-body-color)` を追加。`#suggest-dropdown` の `data-bs-theme="light"` は据え置き。

### 4.3 スコープ外
- Google 風の入力欄への候補書き込み(D1)。
- ヘッダーを `attachSuggest` に統合するリファクタ(案3)。
- 他の詳細検索フィールドへのサジェスト追加。
- Home/End/PageUp/PageDown、サジェスト API・fess-suggest 側の変更。

## 5. 影響範囲

| ファイル | 変更内容 |
|---|---|
| `modules/fess/src/main/webapp/themes/bootstrap/assets/search.js` | 共通キー処理の追加。`attachSuggest` の keydown・`clear()` での `aria-activedescendant` 削除・世代管理・`aria-selected`。ヘッダー側(`showSuggest`/`hideSuggest`、keydown)を共通処理に置換し世代管理を追加。dropdown の mousedown と route 変更リスナーは据え置き |
| `.../assets/styles.css`(`:25`, `:32`) | active 項目の文字色 |
| `.../assets/app.js`、`advance.js` | 原則変更なし |
| `modules/fess/src/test/js/themes/bootstrap/search.test.js` | `attachSuggest` の describe にテスト追加。ヘッダー用は新規 describe |
| `.../search-history.test.js` | 共存テスト追加 |
| `modules/fess/src/test/java/.../BundledBootstrapThemeTest.java` | 変更しない。回帰確認として実行。固定文字列(`suggestParams.lang = state.lang` / `suggestParams.label = labelFilters` / `export function attachSuggest` / `opts.submitOnSelect` / `input.form` / `search.attachSuggest(input, homeSuggest` / `submitOnSelect: true`)を消さない |

## 6. 実装フェーズ

依存関係: 0 → 1 → 2 → 3 → 4 → 5(レビュー)→ 6(実機確認)→ 7(タスクレビュー)。

### フェーズ0: ベースライン確認(メインエージェント)
- 実装前の HEAD SHA(modules/fess)を記録(レビューの比較基準)。
- `cd modules/fess/src/test/js && npm ci && npm test` の現状とカバレッジ閾値を記録。
- `mvn test -Dtest=BundledBootstrapThemeTest` の現状を記録(実行不可なら理由を記録)。

### フェーズ1: 再現テストの先行追加(code-implementer)
- 現状で失敗するテストを追加(`attachSuggest` で ↓ が効かない / ヘッダーで非表示時の ↓ が取得を起こさない / Enter 後に古い応答で再表示される)。
- 失敗内容を報告し、A・B・D をコード観点で確定。

### フェーズ2: キー操作の実装(code-implementer)
- 4.2 の設計に従い `search.js` を変更(共通キー処理 → `attachSuggest` に適用 + ARIA・世代管理 → ヘッダーの keydown 置換 + 世代管理)。
- ホーム・詳細検索に `app.js`/`advance.js` の呼び出し変更なしで効くことを確認。
- 完了条件: フェーズ1のテストが通り、既存テストが落ちない。

### フェーズ3: CSS 修正(code-implementer)
- 4.2 の CSS 変更。見た目はフェーズ6で検証。

### フェーズ4: テストの追加・整備(code-implementer)
**`attachSuggest`(`search.test.js`)**
- 表示中の ↓/↑ で `.active`・`aria-selected`・`aria-activedescendant` が更新、循環。
- 非表示かつ入力あり: ↓/↑ で `/suggest-words` が呼ばれ現在の入力 trim で表示(選択なし)。debounce を待たず即時。
- 非表示かつ入力が空/空白のみ: 取得されず `preventDefault` もされない。
- 修飾キー(Ctrl/Meta/Shift)併用では動かない。IME(`isComposing`、`keyCode 229`)では何もしない。
- Enter(選択あり): 入力に反映、`submitOnSelect` の有無で submit する/しない。リストが閉じ `defaultPrevented`。
- Enter(選択なし): リストが閉じ `preventDefault` されない。debounce 待ちの描画が後から開かない。
- Tab(選択あり)で確定、Tab(選択なし)は素通り。
- Esc で閉じ `aria-activedescendant` 削除・`preventDefault`。閉じた状態の Esc は何もしない。
- 世代管理: 応答待ち中の Esc・blur・Enter 後に遅れて返った応答で再表示されない。新しい取得が古い応答より先に返っても上書きされない。
- 検索履歴表示中は反応しない。既存のマウス確定テストが通る。

**ヘッダー**(`vi.resetModules()` 方式の fresh module)
- 非表示かつ入力ありで ↓ → 取得・表示、次の ↓ で `suggest-item-0` が選択。
- 表示中の既存挙動の回帰(ID `suggest-item-N`、循環、Enter・Tab で submit、Esc、IME)。
- Enter 直後に debounce の取得が走っても開かない。既存 attach wiring テスト(`search.test.js:2166-2185`)を維持。

**共存(`search-history.test.js`)**
- 両方付けた入力で、空入力の ↓ は履歴だけ、入力ありの ↓ はサジェストだけが開く。履歴表示中は履歴側のみ処理。
- 既存ヘッダー向け履歴テスト(`:432`, `:444`, `:469`)が無修正で通る。

**実行**: `npm test`(カバレッジ閾値含む)と `mvn test -Dtest=BundledBootstrapThemeTest`。

### フェーズ5: レビュー(メインエージェントが実行)
- `code-reviewer`(JS・CSS)と `test-reviewer`(vitest)を並列実施。
- 対象: `search.js`, `styles.css`, `search.test.js`, `search-history.test.js`(`app.js`/`advance.js`/`index.html` を変更した場合はそれらも)。
- 比較基準: フェーズ0で記録した SHA との差分。作業ディレクトリに他タスクの変更が混在するため、パス一覧を明示。
- 渡す文脈: `0000`、本プラン、フェーズ2〜4の作業記録。観点: IME・履歴との競合 / `aria-*` の整合 / 古い応答の破棄が履歴置換の既存テストを壊していないか / `BundledBootstrapThemeTest` の文字列固定。
- Critical / Important は修正して再レビュー。Suggestion / Nitpick は対応可否を判断し作業記録に残す。

## 7. フェーズ6: ユーザー実機確認

ユーザーが Fess を起動しブラウザで確認(強制リロード)。

| # | 画面 | 手順 | 期待 |
|---|---|---|---|
| 1 | ホーム | 文字入力でサジェスト表示 → ↓/↑ | 選択移動、選択項目の文字が読める、端で循環 |
| 2 | ホーム | 選択中に Enter | 検索が1回だけ実行 |
| 3 | ホーム | Esc で閉じ → ↓ | 現在入力でサジェスト再表示(選択なし)。再度 ↓ で先頭選択 |
| 4 | ホーム | 空欄で ↓(履歴機能有効時) | 履歴だけが開く |
| 5 | ヘッダー(検索結果画面) | 1〜3 | 同様 |
| 6 | ヘッダー | 日本語変換中に ↑/↓/Enter | 変換操作が優先 |
| 7 | 詳細検索 | 「すべての単語」で 1〜3 | 動く。選択確定の Enter は入力反映のみ、選択なしの Enter は通常実行 |
| 8 | 共通 | マウスのクリック・ホバー | 従来どおり |
| 9 | 共通 | Esc で閉じる | 入力が消えない |
| 10 | 共通 | Tab で選択確定 | ホーム・ヘッダーは検索実行 |

あわせて確認: ヘッダーで修正前に感じた症状(キーが効かない/選択が見えない)、選択移動方式(強調のみ・循環)で満足か(Google 風なら追加対応: D1)。

## 8. フェーズ7: タスクレビュー

- 実施する(複数フェーズ・セッション跨ぎの見込み、3画面に影響するリファクタを含むため)。
- フェーズ5完了、全作業記録と `STATUS.md` 更新後にメインエージェントが `task-reviewer` を実行。
- Critical / Important は差し戻して再レビュー。

## 9. テスト方針
- 自動: vitest(jsdom)でキー操作・ARIA・履歴共存・古い応答破棄・IME。`BundledBootstrapThemeTest` で文字列固定の回帰。
- 手動: フェーズ6で実機の表示(文字色)とブラウザ固有挙動(`type=search` の Esc、IME、Tab)。

## 10. リスクと対策

| リスク | 対策 |
|---|---|
| ヘッダー keydown 置換で履歴共存・IME が回帰 | 既存テストを無修正で通す。リスナー登録順を維持 |
| 古い応答の破棄が「履歴表示中の遅い応答によるリスト置換」を壊す | 世代更新は `hide()` と新規取得のみ。履歴の open では更新しない |
| 非表示時 ↑/↓ の `preventDefault` でキャレット移動が効かない | 入力が空でないときのみ。Ctrl/Meta/Shift 併用は除外。許容 |
| Esc の `preventDefault` が他に影響 | リストが開いていたときだけ |
| 詳細検索の Tab 確定でフォーカス移動が1回遅れる | 選択ありのときだけ。実機確認対象 |
| CSS の `color` 追加がダークテーマで読めない | `--bs-body-color` を使用。ヘッダーは `data-bs-theme="light"` 固定を維持。実機確認 |
| `BundledBootstrapThemeTest` の文字列固定を消す | 一覧の文字列を保持しフェーズ4で実行 |

ロールバック: 変更は `search.js`、`styles.css` と vitest のみ。差分を戻せばよい。サーバー側の変更なし。

## 11. 未解決事項
- D1/D2/D3 は推奨案で進める。承認時に変更があれば反映。
- 原因 C は実機未確認(フェーズ6)。
- 実機で、ヘッダーが以前から矢印で動いていたのかを確認(B と C の切り分け)。
- 旧 JSP の `suggestor.js`(`a6a1ea32d^`)の挙動は planner 未確認。メイン調査では上下キー操作が存在したことのみ確認済み。
