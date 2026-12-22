# 0010 フェーズ 4(続き): 検索履歴の実機確認と 8081 の停止

日付: 2026-12-21
担当: fess-verifier(画面操作)、メイン(8081 の停止、記録)
関連: `0009-phase4-verify-on-8081.md`(項目 1〜3・5・6 は合格。項目 4 は未確認だった)

## 0009 の「未確認」の原因と対応

- 0009 で検索履歴(項目 4)が未確認だった原因は、**ログイン手順の誤り**だった。`.fess-dev/admin-password` の内容は `admin:admin1234`(「ユーザー名:パスワード」の形式、改行つき 16 バイト)で、ファイルは古くなかった。`verify-fess` の手順 `"$(cat .fess-dev/admin-password)"` をそのままパスワード欄に入れると `admin:admin1234` が入り、正しいパスワード `admin1234` と一致しない。`fess-verifier`(画面 2 回)とメイン(API 1 回)が同じ誤りをした。
- 0009 に書いた「ファイルが古く、現在のパスワードと一致していないとみられる(推測)」は**誤り**だった。ユーザーが `admin` / `admin1234` を示し、メインが API ログインで成功を確認した(1 回)。
- 対応(ユーザーの指示「A」): `.fess-dev/admin-password`(Git 管理外)を `admin1234`(改行つき 10 バイト)だけに書き換えた。`SKILL.md` の手順 `"$(cat .fess-dev/admin-password)"` はそのまま使える。このファイルを参照するのは `SKILL.md` のみ(リポジトリ内の検索で確認)。
- 再確認時、`fess-verifier` にはパスワードをプロンプトで直接渡した(ファイル・作業記録には書いていない)。

## 検索履歴の実機確認の結果(項目 4、8081、admin)— 合格(全項目)

### ログイン・履歴の作成
- テーマのログインモーダルで admin ログイン(`POST /api/v2/auth/login` は 200)。`features.search_history` は true。
- トップから `tokyo`・`sports`・`free` を検索して履歴を作成。条件つきの履歴(`tokyo` + `lang=ja`)も 1 件作成。

### ヘッダー(`#query`)— 合格
- フォーカスのみ(`focus()`、Tab、Shift+Tab)では履歴は出ず、`/search-history` の要求も 0 件。
- 空欄クリックで見出し 1 件+項目 10 件(`query-history-0..9`)、`aria-expanded=true`。条件つきの項目は「tokyo 日本語」のように条件を併記。Escape のあとの ArrowDown でも開く。
- `t` を入力すると履歴が消え、通常候補 10 件(`query-suggest-0`〜)に切り替わる。要求は `suggest-words?q=t&num=10&fn=_default&fn=content&fn=title`。空に戻して再クリックすると履歴が開く。
- 履歴の選択で検索し直す(Enter、クリックの両方): `/search?q=sports`、`/search?q=tokyo&lang=ja`、`/search?q=free`。`/api/v2/search` は各 1 回。遷移後の dropdown は空。
- ArrowUp/Down で `aria-activedescendant` が `query-history-0` → `-1` → `-0` → `-9` → `-8` と動き、`aria-selected=true` は常に 1 件。Escape で `aria-expanded=false`、`aria-activedescendant` なし、子要素 0 件。
- ID は履歴 `query-history-N`、通常候補 `query-suggest-N`。同時に存在せず、履歴から通常候補への切り替え時も `aria-expanded` は true のまま(干渉なし)。
- blur から 158.9 ms で閉じる(100 ms 時点ではまだ 10 件)。60 ms 後に再フォーカスすると 400 ms 後も開いたまま。

### トップ(`#contentQuery`)— 合格
- 自動フォーカスのみ・`focus()` のみでは履歴・要求ともに 0 件。空欄クリックと ArrowDown のどちらでも履歴が出る(`contentQuery-history-N`、リストは `home-suggest-dropdown`)。
- `s` の入力で通常候補 10 件(`contentQuery-suggest-0`〜)に切り替わり、空に戻して再クリックすると履歴が開く。Escape で閉じる。
- 履歴の選択で検索し直す: ArrowDown + Enter(`/search?q=tokyo&lang=ja`)、クリック(`/search?q=sports`)。いずれも検索は 1 回。
- blur から 157.3 ms で閉じる。60 ms 後の再フォーカスでは閉じない。

### 履歴の通信中の無効化(`/api/v2/search-history` の応答を 1500 ms 遅延。0004 の世代番号)— 合格
トップ・ヘッダーのそれぞれで確認した。
- 比較: 遷移・入力なしでは、2.5 秒後に履歴 10 件と見出し 1 件が表示される(要求は 1 件)。
- (a) クリック直後に `s` を入力 / (a2) クリック直後に `s` と Backspace(入力欄は空でフォーカス中)/ (b) クリック直後に Escape: いずれも 2.5 秒後も履歴 0 件。遅延を外して再クリックすると履歴 10 件が開く(`loading` が残らない)。
- (a2) と (b) は、入力欄が空でフォーカス中のままのため、応答を捨てる要因は世代番号だけ(`activeElement` と値の判定では捨てられない)。世代番号による無効化が実機で効いていることを示す。
- (c) 遷移: 結果画面 → トップ(ロゴの JS `click()`)、トップ → 結果画面(`goBack()`)、トップ → ヘルプ(`a.help-link` の JS `click()`)のいずれも、2.5 秒後に履歴 0 件。ただし、遷移後は `activeElement` が入力欄から変わっているため、この 3 件は世代番号だけでなく `activeElement` の判定でも防がれる可能性がある(世代番号の単独の効果は (a2)・(b) で確認)。

### ゲスト(ログアウト状態)— 合格
`GET /api/v2/search-history` は 401。トップ・ヘッダーともに、空欄クリックと ArrowDown のあと、履歴 0 件、`/search-history` の要求も 0 件。

### コンソール — 合格
ログイン中の操作後とゲスト確認後に `Total messages: 0 (Errors: 0, Warnings: 0)`。遷移が多いため、遷移前のページのメッセージは見えていない可能性がある。

指摘: なし。スクリーンショット(Git 管理外): `/Users/yfujita/fuji/n2sm/fess/fess-suggest-workspace/.playwright-cli/p4b-*.png` の 7 枚。確認用スクリプトはスクラッチ(`/private/tmp/claude-501/s/422979186549/scratchpad/`)。

## 実行した検索(8081、admin。検索ログ・履歴に残る)

`tokyo`・`sports`・`free`(トップから Enter で各 1 回)、履歴の選択による再検索(`sports`、`free`、`tokyo` + `lang=ja` ×2、`sports`)、`tokyo` + `lang=ja`(URL 直接)、画面確認用の `/search?q=tokyo`(複数回)。データを変える操作(単語の追加・削除、クロール、ジョブ、設定変更)はしていない。

## 8081 の停止

メインが `fess-dev.sh stop` で 8081 を停止した(pid 53928)。`status` で「確認用 Fess: 停止中」、ポート 8081 が空であることを確認した。OpenSearch(9200)と 8080(ユーザーの Fess、HTTP 200)には触れていない。`pom.xml`・`fess_config.properties` のハッシュは 0005 の記録と一致。

## フェーズ 4 の結果(0009 + この記録)

| 項目 | 結果 |
|---|---|
| 1 ヘッダー | 合格(0009) |
| 2 トップ | 合格(0009) |
| 3 詳細検索 | 合格(0009) |
| 4 検索履歴 | 合格(この記録) |
| 5 画面遷移 | 合格(0009。詳細検索への実遷移は `pushState` で代用) |
| 6 コンソール | 合格(0009、この記録) |

不合格、本番コードの問題はなし。

## 未確認の項目と理由

| 項目 | 理由 |
|---|---|
| IME 変換中の挙動(`isComposing`、`keyCode 229`) | playwright では再現できない。自動テスト(T-05)で確認済み。**ユーザーの手動確認待ち** |
| `label` パラメーター | ラベルが未登録で、画面から選べない。自動テスト(T-02)で確認済み |
| 詳細検索への実際のリンクからの遷移(項目 5 の 1 件) | `pushState` + `popstate` で代用。ルート変更の `close()` は自動テスト(T-07)で確認済み |
| 管理者以外のユーザーでの確認 | 未実施(履歴の取得は同じ API のため、影響は小さいと判断) |

## 未対応事項・次にやること

- IME 変換中の実機確認をユーザーに依頼する(完了報告まで「未確認」)。
- フェーズ 5: `code-reviewer` と `test-reviewer` を並列で依頼する。レビュー対象のファイル一覧と比較基準(HEAD `2ce50b4ca`)を明示し、作業ツリー全体の差分は渡さない(`pom.xml`・`fess_config.properties` が混在するため)。
- フェーズ 6: `task-reviewer`。
