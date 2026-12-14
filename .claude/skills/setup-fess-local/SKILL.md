---
name: setup-fess-local
description: modules/fess をローカル(IntelliJ IDEA)で起動できる状態にセットアップする。adaptive.load.control を 90 に設定し、mvn antrun:run と mvn clean package を実行し、pom.xml の IDEA 用 provided scope をコメントアウトする。「fessをローカルで起動できるようにして」「fessの起動準備」などで使う。
---

# fess ローカル起動セットアップ

`modules/fess` をローカルで起動できる状態にする。

## 実施内容

1. `src/main/resources/fess_config.properties` の `adaptive.load.control` を `90` に設定する
2. `mvn antrun:run` を実行する
3. `mvn clean package` を実行する
4. `pom.xml` を IDEA 用に編集する(`<!-- Disable scope at development on IDEA -->` の直後にある `<scope>provided</scope>` を `<!-- <scope>provided</scope> -->` にする)

## 手順

次のスクリプトを実行する。上記 1〜4 を順に行い、途中で失敗したら停止する。

```bash
.claude/skills/setup-fess-local/scripts/setup.sh
```

- 引数で fess のディレクトリを指定できる(省略時は `modules/fess`)。
- `--skip-build` を付けると mvn(手順 2・3)を省略し、ファイル編集だけ行う。
- mvn はビルドに時間がかかるため、Bash の `timeout` を最大(600000)にするか、`run_in_background` で実行する。

## 実行後の確認

- スクリプトの出力で、`adaptive.load.control=90` になっていること、マーカー直後の `<scope>provided</scope>` がすべてコメントアウトされていることを確認する。
- mvn が失敗した場合は、エラー内容をユーザーに報告する(fess-suggest の SNAPSHOT が未インストールなどの依存解決エラーが典型)。勝手に別のビルド手順を追加しない。

## 注意

- 変更されるファイル(`fess_config.properties`、`pom.xml`)はローカル起動用の変更であり、コミットしない。
- スクリプトは冪等で、再実行しても二重にコメントアウトされない。
