# 0005 フェーズ1〜4: 再現テスト・実装・CSS・テスト整備

code-implementer が実施。メインエージェントが差分と `npm test` を再確認した。

## 概要

- フェーズ1: 実装前に再現テストを追加し、失敗を確認した。
  - 原因 A: `attachSuggest > ArrowDown on a visible list selects the first candidate` が失敗(矢印キーが `preventDefault` されず選択もされない)。ヘッダー版は表示中なら元から通る。
  - 原因 B: `ArrowDown on a hidden list with text in the box fetches and shows the suggest for it` が `attachSuggest` とヘッダーの両方で失敗。
- フェーズ2: `search.js` に共通キー処理 `bindSuggestKeys(input, dropdown, { open, hide, choose, cancelPending })` を追加し、`attachSuggest` とヘッダー `#query` の両方に適用した。
- フェーズ3: `styles.css` の active 項目に `color: var(--bs-body-color)` を追加した。
- フェーズ4: `describe.each(["attachSuggest","header"])` で両方を同じケースで検証。`attachSuggest` 固有テストと、`search-history.test.js` の共存テストを追加した。

## 変更したファイル

- `modules/fess/src/main/webapp/themes/bootstrap/assets/search.js`(+227 行規模)
- `modules/fess/src/main/webapp/themes/bootstrap/assets/styles.css`(+2 行)
- `modules/fess/src/test/js/themes/bootstrap/search.test.js`
- `modules/fess/src/test/js/themes/bootstrap/search-history.test.js`
- `app.js`・`advance.js` は変更なし。

## 設計・判断

- 選択項目は DOM の `.active` から導出。`originalInput` は選択ありのときだけ非 null。確定時の入力値は `li.textContent` から取る。
- `restoreSelection()`(API 応答による再描画・0 件応答・Esc・範囲外の矢印)と `discardSelection()`(`hideSuggest` / `clear`、`input` イベント、blur を即時)に分け、0003 の状態遷移の表どおりにした。
- 矢印キー起点の取得の多重防止: `preventDefault` → 進行中なら return → `discardSelection()` → debounce 取消 → 取得。進行中フラグは `finally` で解除。完了時は取得時の入力 trim と現在の入力 trim の一致を確認(`showSuggest(q, isCurrent)` / `render(q, isCurrent)` に引数を追加。debounce 起点は従来どおり)。
- 共通関数の冒頭の早期 return: `defaultPrevented`、IME、Ctrl/Meta/Shift 併用(Shift+Tab を含む)。履歴との競合判定は「`.search-history-item` があり、かつ `d-none` でない」。
- Enter・Tab での確定、Enter 未選択のときは debounce タイマーを取り消す。
- ヘッダーのモジュール変数 `suggestIndex` を廃止し DOM に一本化した。`headerSuggestKeys` をモジュール変数にした(`showSuggest` / `hideSuggest` から呼ぶため)。
- `attachSuggest` の `li` に `aria-selected="false"` を付け、`clear()` で `aria-activedescendant` を削除する。
- 既存の遅延クローズのタイマー(120ms / 150ms)・mousedown・route リスナー・ID(`suggest-item-N`)・label フィルタは変更していない。
- 0001〜0003 からの逸脱はなし。

## 既存テストの修正(1行)

`search.test.js` の `attach — wiring` 内の `expect(input.value).toBe("he")` を `toBe("sug1")` に変更(コメント付き)。理由: Google 風で ArrowDown により入力欄へ候補が書き込まれるため。IME の Enter で値が変わらないことの検証は維持。`search-history.test.js:444` 付近を含め、他の既存テストは無修正で通っている。レビューで妥当性を確認する。

## 検証結果

- `npm test`: 25 ファイル・1077 テスト成功(ベースライン 992 から +85)。Statements 91.09% / Branches 79.98% / Functions 90.38% / Lines 93.16%(閾値内)。メインエージェントも再実行して一致を確認。
- `mvn -o -q test -Dtest=BundledBootstrapThemeTest`: 135 件、失敗・エラー 0。固定文字列は消していない。
- ミューテーション確認: 判定順序(進行中フラグの確認を debounce 取消より前に置く)を逆にすると対応テストが落ちることを確認し、元に戻した。
- modules/fess の `pom.xml`・`fess_config.properties` の未コミット変更は本タスクと無関係(触っていない)。commit なし。

## 未対応事項・懸念

- ヘッダーの空入力で ↓ を押すと、履歴機能が無効でも `attachSearchHistory` 側が `preventDefault` する(既存挙動。スコープ外)。
- `ensureRouteListener` は `d-none` を直接付けるだけ(既存)。選択状態が残っても、次の矢印起点の取得で `discardSelection()` を呼ぶので、古い `originalInput` が復元されることはない。
- blur 後の debounce の応答で、`attachSuggest` のリストが再表示されることがある(既存挙動。別タスク候補の範囲)。
- 実機確認(jsdom で確認不可): 原因 C の文字色、`type=search` の Esc 抑止、IME 変換中の操作、Tab 確定、ライト/ダークでの視認性。

## 次にやること

- フェーズ5: code-reviewer / test-reviewer(比較基準 SHA `a532cb901be32ecdbef6fedbf005f53df644caf6`)。
