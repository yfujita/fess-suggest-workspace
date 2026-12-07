# 0004 フェーズ0: プラン承認とベースライン確認

## 概要

- ユーザーが改訂プラン(0001 + 0002 + 0003)を承認した(2026-11-30)。
- 外部レビュー(0003 に対する承認、Suggestion 2件)を受領。プラン改訂は不要との結論で、実装時の注意事項として扱う(下記)。
- フェーズ0としてベースラインを確認した。コードの変更なし。

## ベースライン

- 比較基準 SHA(modules/fess の HEAD): `a532cb901be32ecdbef6fedbf005f53df644caf6`
- modules/fess の既存の未コミット変更(本タスクとは無関係): `pom.xml`、`src/main/resources/fess_config.properties`
- `cd modules/fess/src/test/js && npm ci && npm test`: 25 ファイル・992 テストすべて成功。カバレッジ Statements 90.55% / Branches 79.42% / Functions 89.98% / Lines 92.69%(`vitest.config.js` の閾値内で成功。`search.js` は Stmts 91.71% / Branch 79.57%)。`node_modules` は git-ignored。
- `mvn -o test -Dtest=BundledBootstrapThemeTest`: 135 テスト、失敗・エラー 0。

## 実装時の注意事項(外部レビューの Suggestion)

1. 多重取得防止の判定順序: 矢印キー起点の取得が進行中のときは、debounce タイマーを取り消す**前**に早期 return する(`preventDefault` → 進行中フラグの確認 → debounce 取消 → 取得開始)。逆順だと、入力変更後の矢印キーで新しい入力の取得が走らなくなる。
2. blur 時の選択解除は即時: `originalInput` と選択状態は blur イベントの時点で破棄する(復元しない)。既存の遅延クローズ(120〜150ms)のタイマー自体は変更しない。遅延中に応答が来て再描画されても元入力の復元で候補文字列が失われないようにするため。

## 判断・理由

- `npm ci` で `modules/fess/src/test/js/node_modules` を作成した(`README.md` の手順どおり。git 管理外)。

## 未対応事項・次にやること

- フェーズ1: 再現テストの先行追加(code-implementer)。対象は原因 A(`attachSuggest` に矢印キー操作がない)と原因 B(ヘッダーで非表示時の矢印キーで取得されない)のみ。
