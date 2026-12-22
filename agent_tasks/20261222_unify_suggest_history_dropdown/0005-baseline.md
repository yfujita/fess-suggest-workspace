# フェーズ0: 基準の記録(テスト)

プラン(0002〜0004)はユーザー承認済み。実機確認で検索を実行し、検索ログと検索履歴に残ることも了承済み。

## 比較基準

- `modules/fess` HEAD: `83ec057ea53044c5fa4eab92de075fd9451376bf`
- 未コミットの変更: なし

## 変更前のテスト結果

| 対象 | 結果 |
|---|---|
| JS(`cd modules/fess/src/test/js && NODE_OPTIONS=--no-experimental-webstorage npm test`) | 30ファイル、1517成功、1スキップ。行カバレッジ 94.19% |
| Java(`mvn test -Dtest=BundledBootstrapThemeTest`) | 136成功、失敗0 |

## 次にやること

- 変更前の表示の記録(別の作業記録に残す)
- フェーズ1(共通コントローラー)
