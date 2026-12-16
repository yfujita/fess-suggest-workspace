# 本体への PR 作成

## 実施内容

- `modules/fess` で `fix/theme-hide-until-ready` ブランチを作り、コミット 85e532f44 を `fork`(yfujita/fess)に push した。
- PR を作成した: https://github.com/codelibs/fess/pull/4103 (base: `codelibs/fess` の `main`)

## 含めたファイル

`themes/bootstrap/` の `README.md`、`assets/app.js`、`assets/styles.css`、`assets/theme-init.js` と、
テスト3ファイル。`pom.xml` と `fess_config.properties` のローカル設定は含めていない。

## 検証

`src/test/js` の `npm test` が成功した(1177件成功、1件スキップ、カバレッジの基準を満たす)。
`mvn test` の全件は実行していない。

## 未対応事項

- PR のレビュー対応。
- オープン中の #4090 が同じテーマの対象ファイルを変更しているため、先にマージされると競合の可能性がある。
- `modules/fess` の作業ツリーは `fix/theme-hide-until-ready` のまま(起動中の Fess に対策が反映された状態を保つため)。
