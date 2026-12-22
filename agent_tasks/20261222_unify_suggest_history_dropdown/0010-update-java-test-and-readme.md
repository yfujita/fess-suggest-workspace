# フェーズ4: Java テストと README

## 変更ファイル(`modules/fess/`)

- `src/test/java/org/codelibs/fess/theme/BundledBootstrapThemeTest.java`: `test_homeSuggestWired` を `attachCandidates` と `createSuggestProvider` の検査に変更。
- `src/main/webapp/themes/bootstrap/README.md`: ファイル一覧と API 対応表。
- `src/test/js/README.md`: テスト一覧。

## 結果

- `BundledBootstrapThemeTest`: 136成功、失敗0。
- JS: 31ファイル、1607成功、1スキップ、失敗0。行カバレッジ 94.18%、閾値通過。
- 廃止した関数名・クラス名は `src/main`、`src/test` に残っていない。
