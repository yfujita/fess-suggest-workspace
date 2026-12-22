# 作業プラン: サジェストと検索履歴のドロップダウン共通化

パスの略記:
- `assets/` = `modules/fess/src/main/webapp/themes/bootstrap/assets/`
- `test/` = `modules/fess/src/test/js/themes/bootstrap/`
- `ThemeTest` = `modules/fess/src/test/java/org/codelibs/fess/theme/BundledBootstrapThemeTest.java`

## 1. 目的とゴール

1つの入力欄に付くコントローラーを1つにし、候補の取得を Provider に分ける。

完了条件は、0000 の完了条件8項目を満たし、次がそろうこと。
- JS テスト(カバレッジ閾値を含む)と `ThemeTest` が成功する。
- 実機確認の結果が記録され、未確認の項目には理由がある。
- レビューの Critical / Important が解消している。

## 2. 確定事項と前提

確定事項、前提1〜7、現状の差異の扱いは 0001 に従う。

- API(Java 本体)、`index.html`、i18n の文言は変更しない。
- 設計書(`task_docs`)は作らない。対象はテーマ内の数ファイルで、公開仕様は変わらない。責務と契約は4章で定め、実装後は各モジュールの JSDoc に書く。
- 調査フェーズは置かない(必要な事実はリポジトリ内で確認できる)。
- git commit はしない。

## 3. 承認時の確認事項

0001 にない小さな挙動の変化。いずれも「変える」を推奨する。

| # | 変化 | 理由 |
|---|---|---|
| 1 | 遅れて届いたサジェストが、表示中の履歴を置き換えなくなる(現在は置き換わり、`test/search-history.test.js:744-767` もそれを期待している) | 完了条件「遅延レスポンスが候補リストを上書きしない」に合わせる |
| 2 | 矢印キーで始めた取得を Escape や入力で無効にした後、応答を待たずに再取得できる(現在は通信終了まで抑止、`assets/suggest.js:103-112, 130`) | 履歴側は既にこの動作(`assets/search.js:1723-1726`)。仕組みがそろう |
| 3 | 履歴をマウスで確定したときも、検索語を入力欄に入れてから検索する | 遷移後に `syncSearchInputs()` が同じ値を入れるので結果は同じ |
| 4 | 未ログインまたは履歴無効のとき、空欄での下矢印を `preventDefault` しない | 開くものがないのにキーを奪わない |

## 4. 設計

### 4.1 ファイル構成

| ファイル | 役割 | 依存先 |
|---|---|---|
| `assets/candidates.js`(新規) | 共通コントローラー `attachCandidates()` と `isImeKey()` | `i18n.js` のみ |
| `assets/suggest.js`(書き換え) | `createSuggestProvider()` と薄い `attachSuggest()` | `api.js`、`candidates.js` |
| `assets/search-history.js`(新規) | `createSearchHistoryProvider()`。`searchHistoryUrl()` と `searchHistorySummary()` を `search.js` から移す | `api.js`、`i18n.js`、`router.js` |

- どれも `search.js` を import しないので循環参照は生じない。
- `attachSuggest()` は `attachCandidates(input, dropdown, [createSuggestProvider(opts)])` を呼ぶだけにする。詳細検索が使い、既存テストも同じ入口を使える。
- `bindSuggestKeys()` と `attachSearchHistory()` は廃止する。
- 配布: JS は `app.js` を起点とする ES モジュールなので `index.html` への登録は不要。アセットは毎回再検証される(`StaticThemeResponder.java:179-180`)。カスタムテーマの既存コピーには影響しない。

### 4.2 候補データ

| 項目 | 内容 |
|---|---|
| `type` | `"suggest"` または `"history"` |
| `text` | 検索語。入力欄への書き込みと確定に使う |
| `summary` | 条件の補足表示。なければ空文字 |
| `conditions` | 復元する条件(`fields`、`ex_q`、`sort`、`lang`)。履歴のみ |

### 4.3 Provider の契約

| 項目 | 内容 | サジェスト | 検索履歴 |
|---|---|---|---|
| `type` / `icon` / `labelKey` | 種別、アイコン、読み上げ文言キー | `fa-solid fa-magnifying-glass`、`aria.search_suggestions` | `fa-solid fa-clock-rotate-left`、`search_history.title` |
| `debounceMs` | 入力から取得までの待ち時間 | 150 | 0(入力では取得しない) |
| `accepts({ trigger, query })` | 候補を出すか。`trigger` は `input`・`click`・`ArrowDown`・`ArrowUp` | 文字があり、`input`・`ArrowDown`・`ArrowUp` | 空欄で `click`・`ArrowDown`、かつ履歴が有効でログイン済み |
| `fetch(query)` | 候補データの配列を返す | 言語・ラベルを取得のたびに読む | `/search-history` を呼ぶ |
| `choose(candidate, { input })` | 確定後の処理 | `submitOnSelect` なら submit、なければフォーカスを戻す | 条件つき URL へ `navigate` |

- 履歴の有効設定とログイン判定は `accepts()` に置く。満たさなければ `fetch()` は呼ばれない。
- コントローラーは種別名で分岐しない。

### 4.4 コントローラー

`attachCandidates(input, dropdown, providers)` は `{ close, destroy }` を返す。`input` か `dropdown` がなければ何もしない。

取得:
- 契機ごとに `accepts()` が真の Provider だけに依頼する。該当がなければ、`click` と矢印キーでは何も取り消さず、キーも奪わない。
- 複数が該当したら全件の完了を待ち、`providers` の順に連結する。一部失敗は成功分を表示、全失敗は表示を変えない、成功して0件なら閉じる。
- 入力時の待ち時間は、該当 Provider の `debounceMs` の最大値。
- 要求番号は1つ。入力、Escape、blur、`close()`、新しい取得で番号を進め、古い応答を捨てる。
- 応答時に「利用者が打った文字列」(候補を書き込む前の値、なければ現在の値)が取得時と違うか、入力欄が文書から外れていれば捨てる。書き込み後の値と比べると、古いリストを矢印で操作中に届いた新しい応答を誤って捨てる。
- クリックや矢印で始めた取得が有効な間は、要求を増やさない。

表示と操作:
- 入力時、表示中の候補の Provider が新しい文字列を受け付けなければ即座に閉じる(履歴は入力ですぐ消え、サジェストは次の応答まで残る)。
- リストが開いているときのクリックでは、再取得も再描画もしない。
- 矢印、Enter、Tab、Escape、修飾キー、IME、マウス、blur、再フォーカスは、現在の `suggest.js` の規則を全候補に適用する。
- 確定は「`text` を欄に入れる → 閉じる → `choose()`」の順。
- 閉じた一覧の選択状態は、次の取得の前に破棄する(`test/search.test.js:3745` の条件)。

描画:
- `li.list-group-item`(`role="option"`、`data-candidate-type`)に、アイコン(`aria-hidden`)、`visually-hidden` の種別名、`.candidate-text`、`.candidate-summary` を `createElement` と `textContent` で入れる。
- ID は `{入力欄ID}-suggest-N` / `{入力欄ID}-history-N` の形を保つ。N はリスト全体の位置。
- 見出しは描画しない。

### 4.5 画面ごとの接続

| 画面 | 接続 |
|---|---|
| ヘッダー(`assets/search.js:1628-1636, 2264-2270`) | `attachCandidates` に履歴、サジェストの順で渡し、2つの変数を1つにする |
| トップ(`assets/app.js:246-272`) | 同上。閉じる処理も1つにする |
| 詳細検索(`assets/advance.js:691`) | `attachSuggest` のまま |

## 5. 影響範囲

| 対象 | 変更 |
|---|---|
| `assets/candidates.js`、`assets/search-history.js` | 新規 |
| `assets/suggest.js`、`search.js`、`app.js` | 上記のとおり |
| `assets/styles.css:31-36, 45` | 履歴専用の hover 規則を削除・修正。強調は `.active` に統一 |
| `modules/fess/src/main/webapp/themes/bootstrap/README.md:20-21, 59-60` | ファイル一覧と API 対応表 |
| `test/candidates.test.js` | 新規 |
| `test/search-history.test.js`、`suggest.test.js`、`search.test.js`、`app.test.js` | 期待値、モック、候補文字列の取り方 |
| `test/logout-flow`・`logout-login-required`・`logout-optional-login`・`results-lifecycle` の各 `.test.js` | モックの export を新構成に合わせる |
| `test/advance.test.js` | 候補文字列の取り方のみ |
| `modules/fess/src/test/js/README.md:47-57` | テスト一覧 |
| `ThemeTest:1192` | `attachSuggest(input, homeSuggest` の検査を新しい呼び出しに変更 |

`ThemeTest` の他の検査は変更不要の見込み。次を残すこと。
- `search.js` の `lang: () => state.lang` と `label: () => state.fields?.label`、`suggest.js` の `params.lang = lang` と `params.label = label`(368-375行)
- `attachSuggest` の export と詳細検索からの利用(475-479行)
- `suggest.js` の `opts.submitOnSelect` と `input.form`、`app.js` の `submitOnSelect: true`(1650-1680行)

## 6. 実装フェーズ

フェーズ1〜3は `code-implementer` に順に依頼する(同じファイルを触るため並列にしない)。各フェーズ後にメインが結果を確認し、作業記録と `STATUS.md` を更新する。

### フェーズ0: 基準の記録(メイン)
- `modules/fess` の HEAD と未コミット変更を記録する。無関係の変更には触れない。
- JS テストと `ThemeTest` を実行し、件数を記録する。
- 完了条件: 比較基準の SHA とテスト結果が記録され、既存の失敗を区別できる。

### フェーズ1: 共通コントローラー
1. `candidates.js` を追加する(どの画面からも使わない。アイコンと種別名は未描画)。
2. `test/candidates.test.js` を偽の Provider で追加する。
- 完了条件: 新規・既存テストが成功し、画面の挙動は変わらない。

### フェーズ2: Provider 化と画面の切り替え
1. `suggest.js` を Provider と薄い `attachSuggest()` に書き換える。
2. `search-history.js` を追加し、URL 生成と補足文の生成を移す。
3. ヘッダーとトップを `attachCandidates()` に切り替え、`attachSearchHistory()`、`bindSuggestKeys()`、`.search-history-item` による譲り合いを削除する。
4. `styles.css` の履歴専用の規則を整理する。
5. テストを更新する(8.2)。
- 完了条件: JS テストが成功する。`suggest.test.js` と `search.test.js` のサジェスト挙動の期待値は変えない(変えた場合は理由を報告)。1入力欄のコントローラーが1つ。
- アイコンより先に行う理由: 候補の `textContent` が現在と同じうちに、サジェストの退行を既存テストで確かめる。

### フェーズ3: アイコンと読み上げ
1. アイコンと種別名を描画に加える。余白と色は Bootstrap のユーティリティを使い、不足分だけ `styles.css` に足す。
2. テストの候補文字列は `.candidate-text` から取り、アイコン・種別名・補足のテストを加える。
- 完了条件: JS テストが成功し、3画面の候補に種別アイコンと種別名がある。

### フェーズ4: Java テストと README(メイン)
1. `ThemeTest:1192` と README 2件を更新する。
2. `ThemeTest` と JS テスト全体を実行する。
- 完了条件: 両方成功し、廃止した関数名・クラス名が `modules/fess/src` に残っていない。

## 7. 実機確認フェーズ

`verify-fess` スキルに従う。ビルド・起動・停止はメイン、確認は `fess-verifier`。8080 の Fess には触れない。

データへの影響: 検索の実行は検索ログと検索履歴に残る。既存の語を使い回数を最小にする。設定変更や単語の追加・削除はしない。プラン承認をもってこの範囲の検索実行の了承とする。

| # | 操作 | 期待結果 |
|---|---|---|
| V-1 | トップ、ヘッダー、詳細検索で文字を入力 | 虫眼鏡アイコンつきの候補が出る |
| V-2 | 候補をクリック、Enter、Tab で確定 | トップとヘッダーは検索。詳細検索は欄に入るだけ |
| V-3 | ログインし、トップとヘッダーの空欄をクリック、または下矢印 | 時計アイコンつきの履歴。見出しなし、条件の補足あり |
| V-4 | 履歴で上下矢印、Escape | 検索語が欄に入り、端で未選択に戻る。Escape で空欄に戻り閉じる |
| V-5 | 条件つきの履歴を Enter、Tab、クリックで確定 | URL と結果に条件が復元される |
| V-6 | 履歴の上でマウスを動かし、外す | 1件だけ強調され、外すと解除 |
| V-7 | 履歴を表示して文字を入力し、全部消す | 履歴が消えてサジェストに変わる。消すと閉じ、自動で履歴は開かない |
| V-8 | 応答を遅らせ、入力変更、Escape、送信、画面遷移 | 後着の応答で開いたり変わったりしない |
| V-9 | 未ログインで空欄をクリック、下矢印 | `/search-history` の要求がない |
| V-10 | `/search-history` を失敗させてから文字を入力 | サジェストが出る |
| V-11 | 外側をクリック、フォーカスだけを当てる | 前者は閉じる。後者は開かない |
| V-12 | 幅375px、ライト・ダーク表示 | アイコン、文字、補足が崩れず読める |
| V-13 | 候補の DOM とコンソール | 種別名、`aria-selected`、`aria-activedescendant` が正しくエラーがない |

- V-8 と V-10 はブラウザ側の通信差し替えで再現する。
- IME の変換中、本物のタブ切り替え、スクリーンリーダーの読み上げは自動確認できない見込み。ユーザーに手動確認を依頼し、結果が出るまで未確認とする。
- 履歴無効時は設定変更が必要なため単体テストで確認する。
- 完了条件: 全項目に結果がある。不具合は該当フェーズに戻して直し再確認する。確認用の Fess は停止している。

## 8. テスト方針

### 8.1 実行コマンド

```bash
cd modules/fess/src/test/js && NODE_OPTIONS=--no-experimental-webstorage npm test
cd modules/fess && mvn test -Dtest=BundledBootstrapThemeTest
```

`npm test` はカバレッジ閾値も検査する。

### 8.2 期待値を変える既存テスト(`test/search-history.test.js`)

| 行 | 変更 |
|---|---|
| 102-107、681、1154 | 見出しがないことの確認にする |
| 158-179 | 端で未選択をはさみ、検索語が欄に入る |
| 267-280、629-642 | 2実装が同じ DOM を奪い合う前提のテスト。前者は削除、後者は単一コントローラーの条件に書き直す |
| 577-586、690 | 選択中・確定後の欄の値を履歴の検索語にする |
| 588-597、701-710 | マウスで選択が移り、外すと解除 |
| 619-627 | blur 直後に選択が解除 |
| 744-767 | 遅れたサジェストは履歴を置き換えない |

- `attachSearchHistory` を直接呼ぶテストは、`attachCandidates` に履歴 Provider を渡す形にする。
- `test/app.test.js:594-596, 749-757, 765` は、1つのコントローラーへの接続と close の確認にする。
- これ以外の期待値を変える場合は理由を作業記録に残す。

### 8.3 追加するテスト

- コントローラー(偽の Provider): 2 Provider の候補が指定順に1リストになり矢印で種別をまたげる/確定で正しい `choose()` が呼ばれる/ID が重複しない/片方失敗・全失敗・全0件/`accepts()` が偽なら `fetch()` しない/入力変更・Escape・blur・`close()`・`destroy()` 後の応答を無視/古いリストで矢印を押した後の新応答は、打った文字列に戻して新リスト/取得中の連打で要求が増えず、無効化後は再取得できる。
- 検索履歴 Provider: 有効設定とログイン状態による `accepts()`/候補データへの変換、条件なし、URL 復元、補足文、不正な応答/Tab・Enter の確定、Escape の復元、修飾キーと IME/取得失敗後もサジェストが出る。
- サジェスト Provider: 既存の `suggest.test.js` を主とし、候補データへの変換と `accepts()` を加える。
- 描画: 種別ごとのアイコン、`aria-hidden`、種別名、HTML を含む文字列の安全な表示、確定値に種別名や補足が混ざらない。

## 9. レビューフェーズ

`code-reviewer` と `test-reviewer` を並列で実施する。

- 比較基準はフェーズ0の記録。新規ファイルはパスを明示する。
- `code-reviewer`: 5章の `assets/` とテーマの README。応答の無効化、リスナーの解放、確定の順序、責務の分離、XSS 安全性。
- `test-reviewer`: 5章のテスト一式と `ThemeTest`。期待値の変更が 8.2 と3章の範囲に収まるか。
- 渡す文書: 0000、0001、本プラン、各フェーズの作業記録。
- Critical / Important は修正して関連テストを実行し、同じレビュアーが再レビューする。挙動が変わる修正は実機確認もやり直す。Suggestion / Nitpick は対応可否と理由を作業記録に残す。

## 10. リスクと対策

| リスク | 対策 |
|---|---|
| サジェストの競合処理が崩れる | フェーズ2で既存テストの期待値を保つ |
| テストの一括書き換えで検証が弱まる | 変更対象を 8.2 に限り `test-reviewer` が確認 |
| モックの export 不足で無関係なテストが落ちる | 5章のモックをフェーズ2で同時に直す |
| 種別名が候補の文字列に混ざる | 確定には `text` だけを使いテストで確認 |
| 将来の統合表示で遅い履歴 API がサジェストを待たせる | 今回は同時取得しない。取得時間差は後続対応 |

ロールバック: 変更は Bootstrap テーマとテストに限られ移行はない。戻す場合はユーザーに確認し、無関係の未コミット変更を巻き込まない。

## 11. 未解決事項

- IME、本物のタブ切り替え、スクリーンリーダーはユーザーの手動確認が必要になる見込み。
- 後続対応(スコープ外): 履歴 API の前方一致、統合表示での重複排除・件数・取得時間差。

## 12. タスクレビューフェーズ

9章の完了と全作業記録・`STATUS.md` の更新後、`task-reviewer` に依頼する。0000 の完了条件、0001 の確定事項、本プランと実変更の一致、未確認事項の記録漏れを確認する。Critical / Important が解消するまで `done` にしない。
