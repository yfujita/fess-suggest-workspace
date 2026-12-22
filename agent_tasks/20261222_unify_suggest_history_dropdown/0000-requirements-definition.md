# 20261222_unify_suggest_history_dropdown

サジェストと検索履歴の検索候補ドロップダウンを共通化する

## 背景・目的

Fess の Bootstrap テーマでは、サジェスト(`suggest.js` の `attachSuggest()`)と検索履歴(`search.js` の `attachSearchHistory()`)が同じ検索入力欄・ドロップダウンを使用しているが、候補描画、選択状態、キー操作、表示・非表示、フォーカス、非同期リクエストの制御が個別に実装されている。

将来的には、入力文字に前方一致する検索履歴を上部に、その下にサジェストを表示し、両者を一つの候補リストとして操作できるようにしたい。その前段階として、検索候補の取得と表示・操作の責務を整理し、共通化する。

## 要件

### 現状(As-Is)

サジェストと検索履歴は同じ検索入力欄・ドロップダウンを使うが、次の制御がそれぞれに実装されている。

- 候補の描画
- 選択状態
- キー操作
- 表示・非表示
- フォーカス
- 非同期リクエスト

### あるべき姿(To-Be)

- 検索候補の取得は Provider に、表示・操作は一つの共通コントローラーに分かれている。
- 複数の Provider の候補を一つのリストとして扱える設計になっている。
- 候補の種別(検索履歴・サジェスト)がアイコンで判別できる。
- 既存機能に意図しない影響がない。

### 具体的にやること

#### 1. 検索候補の取得処理の抽象化

- `/api/v2/suggest-words` と `/api/v2/search-history` の呼び出しを、それぞれサジェスト・検索履歴の Provider 等でラップする。
- 各 Provider は共通の候補データ形式(候補種別、検索語、必要な検索条件等)を返す。
- 複数の Provider の候補を一つのリストとして扱える設計とする。
- サジェストのデバウンス、言語・ラベルの絞り込み、検索履歴の有効設定・ログイン判定といった種別固有の責務は分離する。

#### 2. 検索候補ドロップダウンの共通化

- 候補の表示・非表示、DOM 描画、選択状態、キーボード・マウス操作、フォーカス、ARIA 属性、リクエストのライフサイクルを一つの共通コントローラーに集約する。
- 候補の確定時は種別に応じて、検索語の確定・検索実行、または過去の検索条件を復元しての検索実行を行う。
- 候補の取得・表示条件(空欄でのクリック等では検索履歴、文字入力時はサジェスト)は原則として維持する。
- 候補種別による操作の違いのうち、ユーザーが意図する挙動は維持し、不要な差異は整理する。
- トップページ、検索結果ページ、およびサジェストのみを利用する詳細検索画面で、共通コンポーネントを使用できるようにする。

#### 3. 候補種別のアイコン表示

- 検索履歴: 時計・履歴アイコン(例: `fa-solid fa-clock-rotate-left`)
- サジェスト: 虫眼鏡アイコン(例: `fa-solid fa-magnifying-glass`)
- Fess に同梱されている Font Awesome Free と既存の Bootstrap スタイルを使用する。他サービスの画像・CSS・固有デザインは流用しない。
- 「検索履歴」の見出しは表示せず、一つの候補リストとして自然に操作できる UI とする。
- スクリーンリーダーには候補の種別が伝わるようにする。
- 検索履歴の検索条件の補足表示は維持する。

## 対象範囲

- [codelibs/fess](https://github.com/codelibs/fess)(`modules/fess`)の Bootstrap テーマ
- トップページ、検索結果ページ、詳細検索画面
- 既存の JavaScript テスト

## スコープ外

次は後続対応とする。

- 検索履歴 API の前方一致検索への対応(例: `GET /api/v2/search-history?q=...`)。直近10件をクライアント側で絞り込むのではなく、サーバー側で前方一致による絞り込みを行ったうえで重複排除・件数制限する。パラメーター未指定時の互換性を維持する。
- 入力文字に一致する検索履歴を先頭に、その下にサジェストを表示する統合表示。検索条件が異なる同一検索語の扱いや、非同期取得時の選択状態・表示件数等を検討する。

## 制約・前提条件

- 共通化は独立した変更として進め、既存機能に意図しない影響がないことを確認してから、API 拡張・統合表示に進む。

## 完了条件

- [ ] トップページ・検索結果ページ・詳細検索画面のサジェストが従来通り利用できる。
- [ ] 検索履歴から過去の検索条件を復元して再検索できる。
- [ ] キー操作、マウス操作、IME、フォーカス、フォーム送信時、画面遷移時の動作に意図しない退行がない。
- [ ] 遅れて到着した API レスポンスが、入力変更・閉じる操作・画面遷移後に候補リストを上書きしたり再表示したりしない。
- [ ] 未ログイン時や検索履歴無効時に、検索履歴 API を呼び出さない。
- [ ] 検索履歴の取得に失敗しても、サジェストが機能する。
- [ ] 検索履歴とサジェストをアイコンで判別できる。
- [ ] 既存の JavaScript テストを整理し、共通コントローラーおよび Provider のテストを追加する。

## 成果物

- Bootstrap テーマの JavaScript(必要に応じて関連するスタイル)の変更
- 共通コントローラーおよび Provider の JavaScript テスト

## 補足・参考情報

- 関連コード
  - [suggest.js](https://github.com/codelibs/fess/blob/main/src/main/webapp/themes/bootstrap/assets/suggest.js)
  - [search.js](https://github.com/codelibs/fess/blob/main/src/main/webapp/themes/bootstrap/assets/search.js)
  - [app.js](https://github.com/codelibs/fess/blob/main/src/main/webapp/themes/bootstrap/assets/app.js)
  - [advance.js](https://github.com/codelibs/fess/blob/main/src/main/webapp/themes/bootstrap/assets/advance.js)
  - [SearchHistoryHandler.java](https://github.com/codelibs/fess/blob/main/src/main/java/org/codelibs/fess/api/v2/handlers/SearchHistoryHandler.java)
- 関連タスク
  - `agent_tasks/20261221_refactoring_suggest_js/`: サジェスト処理を `suggest.js` に共通化したタスク(codelibs/fess#4260)
  - `agent_tasks/20261221_fix_show_last_search_result/`: 検索開始時に前回の検索結果を消すタスク(codelibs/fess#4269)
