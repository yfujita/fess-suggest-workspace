---
name: verify-fess
description: ワークスペースの現在のソース(modules/fess・modules/fess-suggest)で Fess をビルド・起動し、ブラウザと API でサジェストなどの動作を実機確認する。「Fessを実機確認して」「画面で動作確認して」「サジェストの動きを確かめて」などで使う。IDEA 用の起動準備は setup-fess-local を使う。
---

# Fess の実機確認

## 起動と停止

`scripts/fess-dev.sh`(ワークスペース直下から実行)を使う。

```bash
.claude/skills/verify-fess/scripts/fess-dev.sh status   # まず状態を確認する
.claude/skills/verify-fess/scripts/fess-dev.sh build    # 約2分。ソースを変えたら必ず実行する(Bash の timeout は 600000)
.claude/skills/verify-fess/scripts/fess-dev.sh start    # http://localhost:8081
.claude/skills/verify-fess/scripts/fess-dev.sh stop     # 確認が終わったら停止する
```

- ビルドは `.fess-dev/src` のコピーに対して行う。`modules/` と `~/.m2` は変わらないので、IDEA で起動中の Fess(8080)に影響しない。
- ログは `.fess-dev/logs/`(アプリは `fess.log`。ジョブの子プロセスのログも同じ場所)。
- 8080 の Fess はユーザーのもの。停止・再起動しない。変更前の挙動との比較に、参照だけしてよい。
- ポート 8081 が使用中なら、止めずに使用元を確かめて報告する。`FESS_VERIFY_PORT` で別のポートにできる。
- OpenSearch はスクリプトが止めない。

## データは開発環境と共有

確認用の Fess は、IDEA の Fess と同じ OpenSearch(9200)を使う。

- 参照(検索画面への入力、サジェスト API、管理画面の閲覧)は自由に行ってよい。
- データを変える操作(単語の追加・削除、クロール、ジョブ実行、設定変更)は、ユーザーの了承を得てから行う。追加するデータには `zzverify` のような目印を付け、確認後に消して、消えたことも確かめる。
- サジェストのインデックス定義(mapping・analyzer・settings)や格納形式を変える実装は、起動しただけでも既存データに影響しうる。起動する前にユーザーに確認する。
- 起動している間は、定期ジョブが 8080 と 8081 の両方で動く。使い終わったら `stop` する。

## サジェスト API

```bash
curl -s 'http://localhost:8081/api/v2/suggest-words?q=a&num=10&fn=_default&fn=content&fn=title'
curl -s 'http://localhost:8081/api/v2/health'
```

応答の `record_count`(件数)と `suggest_words`(順序を含む)を確かめる。言語の絞り込みは `lang=ja`。

## 画面

ブラウザ操作は `playwright-cli` スキルを使う。ワークスペース直下で実行する(出力先の `.playwright-cli/` は Git 管理外)。セッション名は `-s=fess` にする。

| 画面 | URL | 要素 |
|---|---|---|
| 検索トップ | `/` | 入力欄 `#contentQuery` |
| 検索結果 | `/search?q=a` | ヘッダーの入力欄 `#query` |
| 詳細検索 | オプションから開く | 「すべての語」の欄のサジェスト(`#adv-all-suggest`) |

```bash
playwright-cli -s=fess open http://localhost:8081/
playwright-cli -s=fess fill "#contentQuery" "a"
playwright-cli -s=fess find --regex "listbox|option"        # 候補と順序
playwright-cli -s=fess screenshot --filename=.playwright-cli/verify-suggest.png
playwright-cli -s=fess requests                             # suggest-words の呼び出しとパラメータ
playwright-cli -s=fess console
playwright-cli -s=fess close
```

- 画面の実装は `modules/fess/src/main/webapp/themes/bootstrap/`(サジェストは `assets/search.js`)。
- `fill` で候補が出ないときは、`type` で1文字ずつ入力して確かめる。
- キー操作(上下・Enter・Esc)やマウス選択は `press`・`hover`・`click` で確かめる。IME の変換中の挙動は再現できないので、ユーザーに確認を頼む。
- Enter で検索を実行すると検索ログに残り、サジェストの元データになる。意味のない語を繰り返し検索しない。

## 管理画面

`/admin/` にログインする。関係する画面は `/admin/suggest/`(件数の確認・削除)、`/admin/elevateword/`、`/admin/badword/`、`/admin/scheduler/`(ジョブ `Suggest Indexer`)。

パスワードは `.fess-dev/admin-password`(Git 管理外)から読む。ファイルがなければユーザーに作成を頼み、推測して試さない。`fill` の出力には入力値が出るので捨てる。

```bash
playwright-cli -s=fess goto http://localhost:8081/admin/
playwright-cli -s=fess fill "getByRole('textbox', { name: 'ユーザー名' })" admin
playwright-cli -s=fess fill "getByRole('textbox', { name: 'パスワード' })" "$(cat .fess-dev/admin-password)" --submit >/dev/null
```

## 結果の報告

確認した操作・入力と、観察した結果を書く。スクリーンショットはパスを示す。確認できなかった項目は、理由を付けて「未確認」にする。
