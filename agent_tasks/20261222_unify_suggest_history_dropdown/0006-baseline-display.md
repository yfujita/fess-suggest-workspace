# フェーズ0: 変更前の表示の基準

変更前のソース(83ec057ea)を 8081 で起動して記録した。ライト表示、375x800 と 1280x800。記録後に停止した。

## 再測定の方法

- 手順と固定データ: `.playwright-cli/baseline-measure.js`(履歴と suggest-words の応答をブラウザ側で差し替える)。再実行する前にファイル内の `baseline-` を別の接頭辞に変える。
- 数値: `.playwright-cli/baseline-metrics.json`。画像: `.playwright-cli/baseline-*.png`。
- ヘッダーは下記の検索2の結果画面、トップは `/`、詳細検索は `/search/advance`。

## 実行した検索(検索ログと admin の検索履歴に残る。各1回、0件)

1. `/search?q=zzverifyAAAAAAAAAABBBBBBBBBBCCCCCCCCCCDDDDDDDDDDEEEEEEEEEEFFFFFFFFFF`
2. `/search?q=zzverify+long+history+query+with+many+words+to+wrap+%E9%95%B7%E3%81%84%E6%A4%9C%E7%B4%A2%E8%AA%9E%E3%81%AE%E8%A1%A8%E7%A4%BA%E7%A2%BA%E8%AA%8D%E7%94%A8&ex_q=timestamp%3A%5Bnow%2Fd-1y+TO+*%5D&ex_q=content_length%3A%5B0+TO+100000000%5D&sort=last_modified.desc&lang=ja&lang=en`

## 観察

全状態でページの横スクロールは 0。項目の文字開始位置は項目左端から 17px。

| 画面・幅 | 一覧幅 | はみ出し(一覧内) |
|---|---|---|
| ヘッダー 375 / 1280 | 161 / 559 | あり(scrollWidth 844) |
| トップ 375 / 1280 | 292.5 / 558 | なし |
| 詳細 375 / 1280 | 163.5 / 451 | なし |

変更前から起きている問題(今回は変えない。変更後と比較し、増えていないことを確認する):
- ヘッダーは空白のない長い語・長いラベルが折り返さず、一覧の外にはみ出す(375 幅では画面外になる)。
- ヘッダー 375 の履歴は一覧下端が 862px で画面の高さを超える。固定ヘッダーのためスクロールでも見えないと推測される(未確認)。
- トップ 375 の履歴も下端が 819.5px(絶対配置の一覧)。

## 未確認

ダーク表示、ヘッダーの実データ表示、実機端末。
