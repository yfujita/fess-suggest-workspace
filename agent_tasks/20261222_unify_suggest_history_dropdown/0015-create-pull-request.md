# PR 作成

ユーザーの指示で、fork(yfujita/fess)から codelibs/fess へ PR を作成した。

- PR: https://github.com/codelibs/fess/pull/4295
- ブランチ: `feature/theme-unified-candidate-list`(コミット b267fb13e)
- 最新の `origin/main`(778e3d145)に rebase した。競合なし。
- rebase 後: JS テスト 33ファイル、1633成功・1スキップ。`BundledBootstrapThemeTest` 136成功。`mvn formatter:format license:format` は変更なし。
- 未実施: `mvn test` 全体、rebase 後の実機確認。
