# 0009 キー操作とマウス操作の選択連動の実装

0008 の仕様に基づき code-implementer が実施。メインエージェントが差分・`npm test`・`BundledBootstrapThemeTest` を再確認した。

## 概要

選択状態を `.active` に一本化し、マウスが候補の上で動いたとき(`mousemove`)にその項目を選択する。入力欄には書き込まない。キー操作は現在の `.active` を起点に続く。

## 変更したファイル

- `modules/fess/src/main/webapp/themes/bootstrap/assets/search.js`: `bindSuggestKeys` を変更(差分は累計 251 行規模)
- `modules/fess/src/main/webapp/themes/bootstrap/assets/styles.css`: `:hover` の背景を `#suggest-dropdown:not(:has(.active)) .list-group-item:hover` と `.suggest-dropdown:not(:has(.active)) .list-group-item:hover` に限定。`.active` の背景と文字色(`--bs-body-color`)は維持。二重強調防止のコメントを追加
- `modules/fess/src/test/js/themes/bootstrap/search.test.js`: `describe.each` で attachSuggest とヘッダーの両方を検証する describe を追加
- `modules/fess/src/test/js/themes/bootstrap/search-history.test.js`: 履歴表示中の `mousemove`・`mouseleave` で履歴項目の選択が変わらないテストを追加
- `app.js`・`advance.js` は変更なし。既存テストの修正なし。

## 設計・判断

- `selectedByMouse` フラグ: キーで選択を動かしたら false、マウスで別項目へ動かしたら true。すでに `.active` の項目の上で動いても何もしない(キー由来の選択をマウスが奪わない)。
- `originalInput` の不変条件の変更: 以前の「`originalInput` が非 null なら選択あり」は、マウスのみの選択があるため成り立たなくなった。`discardSelection()` は `originalInput` とフラグをリセットし、`.active` があれば外す。`restoreSelection()` は `originalInput` が非 null のときだけ書き込んでから `discardSelection()` を呼ぶ。0003 の復元表は変更なし。
- 履歴項目の除外: `.list-group-item.search-history-item` を `items()` / `selectedItem()` から除外(`CANDIDATE` セレクタ)。`discardSelection()` が履歴側の `aria-activedescendant` を消さないようにするため。履歴表示中の `mousemove` は `isShowingHistory()` でも除外する。
- `mouseleave` は `dropdown` 要素本体に登録(バブリングしないのでリスト全体の出入りだけを検知)。マウス由来の選択のみ外し、`originalInput` と入力欄には触れない。キー選択 → マウスが別項目へ → mouseleave の場合、選択は外れるが入力欄の候補文字列と `originalInput` は残り、次の矢印キーで元入力を保持したまま選択を再開できる。
- 仕様からの逸脱はなし。

## 追加したテストの内容(両側)

マウス移動での選択(`.active`・`aria-selected`・`aria-activedescendant`、入力欄は不変、常に1つ)/ `mouseover`・`mouseenter` では選択されない(再描画だけでは選択されない)/ マウス選択の項目から ↓・↑ が続き端を越えると元入力に戻る / キー選択後にマウスで別項目へ動かしても入力欄は不変で `originalInput` は保持 / マウスのみの選択では Esc・端を越える矢印で入力欄に触れない(Esc はリストを閉じる)/ Enter・Tab でマウス選択項目を確定 / `mouseleave` でマウス選択のみ外れる(キー選択は外れない、選択項目の上を通過しただけでは外れない)/ マウスが奪った後に mouseleave で外れても入力欄と元入力は保持 / 文字入力・API 応答の再描画でマウス選択が外れる / 履歴表示中は反応しない。

## 検証結果

- `npm test`: 25 ファイル・1122 テスト成功(+31)。Statements 91.12% / Branches 80.16% / Functions 90.41% / Lines 93.18%(閾値内)。メインエージェントも再実行して一致を確認。
- `mvn -o -q test -Dtest=BundledBootstrapThemeTest`: 135 件、失敗・エラー 0(メインエージェントも再実行して確認)。実装担当の実行では途中 1 回、レポート未生成で exit 1 になったが、直後の再実行で成功し再現しなかった(原因未特定)。
- ミューテーション確認(scratchpad の複製、確認後に復元):
  - `mousemove` の選択処理を外す → 18 件失敗
  - `mouseleave` の外す処理を外す → 4 件失敗
  - `mouseleave` が `selectedByMouse` を見ずにキー選択も外す → 5 件失敗
  - `restoreSelection` が `originalInput` null でも書き込む → 多数失敗

## 未対応事項・懸念

- 0008 の既知の割り切り: マウスを置いたまま放置して Enter を押すと、最後にマウスで動かした項目で確定される。検索履歴のマウス・キー連動は対象外(CSS の二重強調防止のみ共通)。
- 実機確認が必要: `:has()` を使う CSS(`:not(:has(.active))`)の動作、ライト・ダークでの視認性、実ブラウザでの `mousemove`(再描画直後に動かさなくても選択されない)、`setSelectionRange` の効果。

## 次にやること

- code-reviewer(`search.js` / `styles.css` の今回の差分)と test-reviewer(追加分)でレビュー。
- ユーザーの再度の実機確認(0007 の確認表 + マウス連動)。
