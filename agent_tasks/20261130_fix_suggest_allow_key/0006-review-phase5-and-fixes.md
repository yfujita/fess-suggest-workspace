# 0006 フェーズ5: レビュー結果と対応

比較基準 SHA: `a532cb901be32ecdbef6fedbf005f53df644caf6`(modules/fess)。

## code-reviewer(search.js / styles.css)

判定は「可」。Critical・Important なし。0002 の Google 風仕様表・0003 の状態遷移表との一致、矢印起点の取得の判定順序・フラグ解除、blur の即時破棄、履歴との競合、ARIA、ヘッダーの回帰(`suggestIndex` 廃止を含む)、`BundledBootstrapThemeTest` の固定文字列、XSS を確認し、問題なし。

| 指摘 | 重要度 | 対応 |
|---|---|---|
| 矢印起点の取得中に Esc/Enter を押すと、応答でリストが再表示される(取得中はリストが非表示のため Esc/Enter が取消をしない) | Suggestion | **対応しない**。debounce 起点にも同じ競合があり、0002 で別タスク化した範囲。修正は世代管理にあたりスコープ外。別タスク候補の「応答待ち・debounce 待ちの Esc/Enter での取消」に「矢印キー起点も含む」と明記する |
| 矢印起点の取得が応答しないと、その間は矢印キーが効かない(`api.get` にタイムアウトなし) | Suggestion | **対応しない**。実害は小さい。debounce 経路は影響を受けない。ここに記録 |
| 選択項目の見た目: ライトテーマでは背景(#f8f9fa)と白がほぼ区別できず、Bootstrap の `.active` の青い枠線(`border-color`)と `z-index` が残るため、手がかりが枠線だけになる可能性。ダークでは hover と区別がつかない | Suggestion | **実機確認で判断**(フェーズ6)。見えにくければ `border-color` の上書きや `--bs-secondary-bg` への変更を検討 |
| Alt+↑/↓ も選択移動として扱われる | Nitpick | 対応しない。0001 で「Alt 併用は通常と同じ扱い」と決めている |
| `openFromArrowKey(query)` を await/catch していない(dropdown が無い異常時のみ unhandled rejection。`finally` でフラグは解除される) | Nitpick | 対応しない。実質影響なし |
| styles.css の 2 行を既存ルールにまとめられる | Nitpick | 対応しない。分離でも意図は読める |
| keydown のたびに DOM 照会 | Nitpick | 対応しない。最大 10 件程度 |

## test-reviewer(search.test.js / search-history.test.js)

判定は「ほぼ十分、ただし不足あり」。Critical なし、Important 2 件。約 40 種のミューテーション(scratchpad の複製)で、生き残った変異を指摘。`search-history.test.js:432/444/469` 付近の既存テストは無修正であることを確認。差分で緩和・削除された assertion は `"he"` → `"sug1"` の 1 行のみで、これは妥当(Google 風で ArrowDown により入力欄へ候補が書き込まれるため)と判断された。

| 指摘 | 重要度 | 対応 |
|---|---|---|
| I1: 確定(Enter・Tab・マウス)後に遅れて返った応答で、候補が元入力へ書き戻されないことのテストがない(`clear()` / `hideSuggest()` の `discardSelection()` を外しても全テストが通った) | Important | **対応済み**。両側で enter/tab/mouse の 6 件を追加 |
| I2: Enter 未選択・Tab 確定時の debounce 取消が検証されていない(`cancelPending()` を未選択側・Tab 側だけ外しても通った) | Important | **対応済み**。両側で 6 件追加 |
| S1: キャレット位置のテストが jsdom で空振り(`setSelectionRange` を外しても通る) | Suggestion | **対応済み**。テスト名・コメントを実態に合わせ、`setSelectionRange` の効果は実機確認に回すと明記 |
| S2: 空入力の ↓ のテストが、ヘッダーが履歴機能無効でも `preventDefault` する既存の癖に依存 | Suggestion | **対応済み**。取得なし・非表示のみの検証に変更し、食い違うコメントを削除 |
| S3: 履歴が `d-none` で残っている状態をヘッダーで検証していない | Suggestion | **対応済み**。ヘッダーで 2 件追加。依頼文の「Esc/blur で閉じても履歴要素が残る」は実装と合わず(`close()` は要素を削除する)、履歴要素が残る経路は submit による `hideSuggest()` で作った |
| S4: route 変更で `d-none` が付いた後の矢印キーのテストがない | Suggestion | **対応済み**。両側で追加 |
| N1: wiring テストで IME キー後に `aria-activedescendant` が `suggest-item-0` のままであることを追加(任意) | Nitpick | **対応済み** |
| N2: 失敗時の診断性(`selection()` ヘルパーを `toEqual` で使う) | Nitpick | 追加分で対応 |
| N3: 修飾キーのテストが矢印キーだけ(Ctrl/Meta+Enter なども) | Nitpick | 対応しない。共通の早期 return でミューテーション検出済み |

## 追加後の検証

- `npm test`: 25 ファイル・1091 テスト成功(+14)。Statements 91.09% / Branches 80.1% / Functions 90.38% / Lines 93.16%(閾値内)。メインエージェントも再実行して一致を確認。
- `mvn -o -q test -Dtest=BundledBootstrapThemeTest`: 135 件、失敗・エラー 0。
- 実装(`search.js`)は変更なし(差分 227 行規模のまま、`discardSelection()` / `cancelPending()` の呼び出しが残っていることを確認)。
- ミューテーション確認(実装担当):
  - `clear()` と `hideSuggest()` の `discardSelection()` を外す → I1 の 6 件が落ちる
  - Enter・Tab の `cancelPending()` を外す → I2 の 6 件が落ちる(既存の Enter(選択あり)テストも)
  - 矢印起点の取得前の `discardSelection()` を外す → S4 の 2 件が落ちる
  - いずれも確認後に元へ戻し、差分比較で一致を確認済み。

## フェーズ6(実機確認)へ追加する項目

- 選択項目の視認性(ライト・ダーク、ヘッダー・ホーム・詳細検索)。ライトで背景の区別がつかず枠線だけが手がかりにならないか。
- `type=search` の Esc で入力が消えない、Tab 確定、IME 変換中、`setSelectionRange`(キャレットが末尾に来る)の実機の挙動。
- 取得中(DevTools のネットワークスロットリング)に Esc/Enter を押した場合の挙動(別タスク候補に含める。現状は応答でリストが再表示されうる)。

## 別タスク候補への追記(0002 の 5)

- 「応答待ち・debounce 待ちの Esc/Enter での取消」に、矢印キー起点の取得も含める。
- 矢印キー起点の取得にタイムアウトがない件(`api.get` のタイムアウトは別途)。
- ヘッダーの空入力で ↓ を押すと、履歴機能が無効でも `attachSearchHistory` 側が `preventDefault` する既存の癖。
- blur 後の debounce の応答で `attachSuggest` のリストが再表示されることがある既存挙動。

## 未対応事項・次にやること

- test-reviewer による追加テストの再レビュー(差分のみ)。Critical/Important がなければレビューフェーズ完了。
- フェーズ6: ユーザー実機確認。
- フェーズ7: task-reviewer。
