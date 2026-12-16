# PR のレビュー指摘への対応

## 指摘

S-1(Suggestion): `theme-init.test.js` の既存テストが、`theme-init.js` の読み込みで実時間の
5000ms タイマーを登録する。ファイル全体で Fake Timer を使う方が独立性を保てる。

## 判断

妥当。タイマーが行うのは属性の削除だけなので現状で失敗はしないが、後続のテストの実行中に発火しうる。

## 対応

- Fake Timer の有効化と `clearAllTimers` / `useRealTimers` をファイル共通の `beforeEach` / `afterEach` に移し、
  追加した `describe` 内の重複を削除した。
- 指摘の例にある `afterEach` での属性削除は追加していない(共通の `beforeEach` が削除する)。

## 検証

`src/test/js` の `npm test`: 1177件成功、1件スキップ。
コミットを PR #4103 のブランチに push した。
