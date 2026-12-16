# トップページの表示崩れの原因調査

## 実施内容

`http://localhost:8080/` の応答と `modules/fess/src/main/webapp/themes/bootstrap/` のソースを読み、
`/api/v2/ui/config` の応答を3秒遅らせて初期化前後の画面を撮影した(1280x720)。

- 初期化前: `evidence/top-before-init.png`
- 初期化後: `evidence/top-after-init.png`

## 原因

トップページは静的テーマの SPA で、全ルートが同じ `index.html` を返す。
`index.html` の初期状態は検索結果画面の形になっていて、`assets/app.js` の `main()` が
`/api/v2/ui/config` と i18n の JSON を取得し、ルーティングを実行した後でトップ画面に切り替わる。
この間の表示がそのまま利用者に見える。

| 箇所 | 初期化前 | 初期化後(トップ) |
|---|---|---|
| 表示中の section | `#results-view`(`hidden` 属性がない。`#home-view` は `hidden`) | `#home-view` |
| ヘッダー左のロゴ | 表示 | 非表示 |
| ヘッダーの検索ボックス | 表示 | 非表示 |
| ナビ | `Help`(英語)、ログインなし | `ログイン`、`ヘルプ` |
| 本文 | 空 | 中央ロゴ、検索ボックス、ボタン |

`app.js` は `type="module"` で、実行は HTML の解析後になる。CSS は `<head>` で読み込むため、
CSS の未適用は原因ではない。

## 変更ファイル

なし(調査のみ)

## 次にやること

作業プランを作成し、ユーザーの承認を得る。
