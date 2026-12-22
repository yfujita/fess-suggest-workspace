# フェーズ1: 共通コントローラー

## 変更ファイル(新規)

- `modules/fess/src/main/webapp/themes/bootstrap/assets/candidates.js`: `attachCandidates()` と `isImeKey()`。どの画面からも未使用。
- `modules/fess/src/test/js/themes/bootstrap/candidates.test.js`

## テスト

JS: 31ファイル、1572成功、1スキップ(基準から55件増)。`candidates.js` の行カバレッジ 100%。Java テストと実機確認はこのフェーズでは対象外。

## プランを具体化した判断

- 重複抑止の対象は click と矢印で始めた取得だけ。入力で始めた取得が通信中なら、矢印は新しく取得する(現行と同じ)。
- 入力時、表示中の候補の Provider が1つでも新しい文字列を受け付けなければ、一覧全体を閉じる。
- 一部の Provider が失敗し、成功分が0件なら閉じる。
- 打った文字列の比較は前後の空白を除いて行う。
- 一覧が開いていないときの Enter は保留中の取得を取り消さない(送信側の `close()` が取り消す)。
- ID と `data-candidate-type` は `candidate.type` から作る。`icon` と `labelKey` はフェーズ3で追加する。

## フェーズ2への引き継ぎ

- `suggest.test.js` の「HTML を含む候補」のテストは `li.children.length === 0` を検査している。候補文字列が `.candidate-text` に入るため、この検査は変える。安全性の検査は弱めず、HTML の要素(`img`、`script`、`b` など)が作られないことと、`.candidate-text` に子要素がないことを確認する。プランの「サジェストの期待値は変えない」の例外とする。
- `isImeKey` は `suggest.js` 側を削除し、`search.js` の import を切り替える。
