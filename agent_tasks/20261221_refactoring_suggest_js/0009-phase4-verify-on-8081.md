# 0009 フェーズ 4: 実機確認(8081)

日付: 2026-12-21
担当: メイン(ビルド・起動)、fess-verifier(画面操作)
プラン: `0002-work-plan.md` フェーズ 4 の項目 1〜6

## 実施した作業の概要

- 起動前の確認: 8081 が空いていること、OpenSearch(9200)が起動中であることを確認した。`.fess-dev/admin-password` は存在する(12/14 作成)。今回の変更はフロントエンドのみで、サジェストのインデックス定義・格納形式には触れていないため、起動してもデータへの影響はない。
- `verify-fess` スキルの `fess-dev.sh build`(終了コード 0)→ `start` で 8081 を起動し、現在のソースの `suggest.js` を配信している(HTTP 200)ことを確認した。
- 画面操作は `fess-verifier` が実施した。8080(ユーザーの Fess)には、閲覧とサジェスト入力(`t` と blur)だけを行い、検索・設定変更はしていない。8080 の停止・再起動はしていない。
- データを変える操作(単語の追加・削除、クロール、ジョブ実行、設定変更)は行っていない。
- 入力語: `a`(293 件)、`s`(1238 件)、`t`(894 件)、`f`(236 件)で候補が出る。ラベルは未登録(`/api/v2/labels` は 0 件)。

## 結果

### 項目 1: ヘッダー(`/search?q=tokyo`、`#query`)— 合格(全細目)
- 1 文字入力(`t`)で候補 10 件、`aria-expanded=true`。要求は `q=t&num=10&fn=_default&fn=content&fn=title`(lang・label なし。`state.lang` が空のため)。
- 空白だけの入力: 候補 0 件、`aria-expanded=false`、`d-none`、suggest-words の要求は増えない。
- ArrowDown/ArrowUp: 選択と入力欄への反映、端を越えると未選択になり元の `t` が復元される(両端で確認)。
- Escape: 選択中に押すと値が `t` に戻り、`aria-expanded=false`、`aria-activedescendant` なし、子要素 0 件。
- Enter(選択あり、`tbs`)とクリック(`tokyo`): いずれも `/api/v2/search` は 1 回。遷移後の候補 DOM は空。
- 候補 ID は `query-suggest-0`〜`query-suggest-9`。選択中は `aria-selected=true` が 1 件で、`aria-activedescendant` がその ID と一致。閉じると `aria-expanded=false`、`aria-activedescendant` なし。
- blur から 152 ms で閉じ、`innerHTML=""`、`d-none`、`aria-expanded=false`、`aria-activedescendant=null`(D-01、D-02)。
- blur 後 100 ms で再フォーカスして 500 ms 待つと、候補 10 件のまま。blur の 60 ms 後に再フォーカスして `s` を入力すると新しい候補が表示され、古い blur の閉じ処理で閉じられなかった(R-03)。

### 項目 2: トップ(`/`、`#contentQuery`)— 合格(全細目)
- `s` で候補 10 件。候補 ID は `contentQuery-suggest-N`、リストは `#home-suggest-dropdown`。
- 検索オプションで「日本語」(`ja`)を選んだあとは `...&fn=title&lang=ja` が送られる(選択前は lang なし)。リクエスト時点の値を読んでいる(R-02)。
- 候補クリック(`sports`)と Enter 確定(`free`)で、いずれも `/api/v2/search` は 1 回。lang は検索 URL に引き継がれた(`/search?q=sports&num=10&lang=ja`)。
- 候補を出したままだと、候補リストが「オプション」ボタンに被り、Playwright のクリックが遮られた(`li#contentQuery-suggest-0 intercepts pointer events`)。リストが入力欄の直下に重なる既存の表示で、今回の変更によるものではないと判断した(変更前の挙動との比較はできていない: 下記「8080 について」)。

### 項目 3: 詳細検索(`/search/advance`)— 合格(全細目)
- 「完全一致」「サイト」に値を入れたうえで、「すべての語」に `a` を入力して `analytics` をクリック: `#adv-all=analytics`、他の 2 欄は維持、URL は `/search/advance` のまま、`/api/v2/search` の要求は 0 件。リストは閉じ、フォーカスは `#adv-all` に戻った。候補 ID は `adv-all-suggest-N`(T-10 相当)。
- ロゴからトップへ戻り、オプションから詳細検索を開く操作を 3 回繰り返したあと、`a` を 1 回入力すると suggest-words の要求は 1 件だけ増え、続けて `s` を入力しても 1 件だけ増えた(重複登録なし。R-07)。

### 項目 4: 検索履歴 — **未確認**(admin でログインできない)
- `/admin/` のフォームで admin とログインを 2 回試み、どちらも「ユーザー名またはパスワードが正しくありません。」になった。`fess.log` にも `Login failed for user: username=admin` が 2 件ある(メインが確認)。
- `.fess-dev/admin-password` は 12/14 作成の古いファイルで、現在の admin パスワードと一致していないとみられる(推測)。他のパスワードは試していない(スキルの規定)。
- ログアウト状態でトップの空の入力欄をクリック・ArrowDown しても、履歴は出ず候補 0 件(ログインしていないため、期待どおり)。
- 未確認の細目: 空欄クリック・ArrowDown で履歴が出る/フォーカスだけでは出ない/入力で通常候補に切り替わる/履歴選択で条件つきの再検索/通信中の履歴の無効化(世代番号)。トップ・ヘッダーの両方。いずれも自動テスト(T-11)では確認済み。

### 項目 5: 画面遷移 — 合格(うち 1 件は疑似的)
suggest-words の応答を playwright の `route` で 1500 ms 遅らせて確認した(スクリプトはスクラッチの `nav.js`・`nav2.js`・`nav3.js`)。
- ヘッダーで入力した直後(デバウンス中)に、結果画面からトップへ遷移: 遷移後の suggest-words の要求は 0 件、トップの候補も 0 件。
- 通信中(要求の 400 ms 後)に、結果画面からトップへ遷移: 2.5 秒待っても、ヘッダーと `home-suggest-dropdown` のどちらも候補 0 件。比較として、遷移しないで同じ遅延を入れると候補 10 件が表示された(遅延の再現は有効)。
- 通信中に、結果画面から詳細検索へ遷移: 2.5 秒後に `suggest-dropdown`・`home-suggest-dropdown`・`adv-all-suggest` のすべてが 0 件。ただし、実際のリンククリックではなく `pushState` + `popstate` で代用した(この方法で `fess:route:change` が発火したかは確かめていない)。**この 1 件は疑似的な確認**。
- トップで通信中に Enter して結果画面へ遷移、およびヘッダーで通信中に Enter(フォーム送信): いずれも 2.5 秒待っても候補リストは 0 件、`#query` の値は維持された(D-03)。

### 項目 6: コンソール — 合格
結果画面、トップ、詳細検索の読み込みと操作のあと、`console` は `Total messages: 0 (Errors: 0, Warnings: 0)`。`suggest.js` の import 失敗や未定義参照はない。

## 変更前挙動との比較

- 意図した変更は期待どおりだった: ヘッダーの候補 ID が `query-suggest-N`、blur から約 150 ms で閉じる、閉じると候補 DOM が空、送信・画面遷移で保留中の取得が無効化される。意図しない差異は見つからなかった。
- 8080 について: 8080 は IDEA が `modules/` の作業ツリーから起動しているため、変更後のコードがすでに反映されている可能性が高い(推測)。8080 を操作すると候補 ID は `query-suggest-0` で、blur 後に子要素 0 件・`d-none`・`aria-expanded=false` だった。したがって **8080 は変更前の基準にならない**。変更前との比較は、自動テストのベースライン(0005)と、既存テストの期待値の変更一覧(0007)で担保している。
- サジェスト API の並び順は呼び出しごとに変わることがある(同じ `q=t` で `tbs, tokyo, times…` や `times, tbs, tokyo…`)。画面の順序は、そのときの API 応答と一致していた。サーバー側の挙動で、本タスクとは無関係。

## 未確認の項目と理由

| 項目 | 理由 |
|---|---|
| 検索履歴(項目 4 の全細目) | admin でログインできない(パスワードファイルが古いとみられる)。自動テスト(T-11)では確認済み |
| IME 変換中の挙動(`isComposing`、`keyCode 229`) | playwright では再現できない。自動テスト(T-05)で確認済み。ユーザーの手動確認待ち |
| `label` パラメーター | ラベルが未登録で、画面から選べない。自動テスト(T-02)で確認済み |
| 詳細検索へのリンクからの実遷移(項目 5 の 1 件) | `pushState` で代用した。ルート変更の `close()` は自動テスト(T-07)で確認済み |

## 実行した検索(検索ログ・履歴に残った可能性のある語)

いずれも 8081、ログアウト状態: `tokyo`(最初の結果画面、候補クリック、通信中の Enter の確認の計 3 回)、`tbs`、`sports`(`lang=ja`)、`free`、`s`(項目 5 の確認で、トップから Enter。意味の薄い 1 文字の検索)。suggest-words の呼び出しは検索ログには残らない見込み。

## スクリーンショット

`/Users/yfujita/fuji/n2sm/fess/fess-suggest-workspace/.playwright-cli/` に 7 枚: `p4-header-open.png`、`p4-header-list.png`、`p4-top-list.png`、`p4-top-options.png`、`p4-adv.png`、`p4-adv-list.png`、`p4-adv-selected.png`(Git 管理外)。

## 本番コードの問題

なし。`path:line` で示す不具合は見つからなかった。

## 状態

- 8081 の Fess は、この記録の時点で起動中(pid 53928)。検索履歴の再確認の判断が付くまで停止していない。判断後に `fess-dev.sh stop` で停止する。
- playwright-cli のセッションは `fess-verifier` が close 済み。

## 未対応事項・次にやること

- 検索履歴の実機確認の扱い(下のいずれか)をユーザーに確認する。
  1. `.fess-dev/admin-password` を現在の admin パスワードに更新してもらい、`fess-verifier` で項目 4 のみ再確認する(8081 は起動したまま)
  2. ユーザーが 8081 または手元の Fess で手動確認する
  3. 実機の履歴確認は省き、自動テスト(T-11)のみとする(作業記録に「未確認」と理由を残す)
- IME 変換中の実機確認のユーザー依頼。
- 8081 の停止、フェーズ 5(レビュー)への移行。
