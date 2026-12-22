# フェーズ3: アイコンと読み上げ

## 変更ファイル(`modules/fess/`)

- `assets/candidates.js`: アイコン(`aria-hidden`)と `visually-hidden` の種別名を描画。
- `assets/suggest.js`、`assets/search-history.js`: `icon` と `labelKey`。
- `assets/styles.css`: `.list-group-item > .candidate-icon`。
- テスト: `candidates`、`suggest`、`search-history` に追加。`search`、`advance`、`app` は候補文字列の取り方のみ変更。

## テスト

JS: 31ファイル、1607成功、1スキップ、失敗0。
静的ページ(テーマの CSS、幅161px)では、検索語の開始位置は項目左端から17px、一覧の `scrollWidth` と高さはアイコンの有無で同じ。

## 判断

アイコンは項目の左余白(16px)に絶対配置した。行内に置くと検索語が約28px右にずれ、ヘッダーの長い語のはみ出しが増えるため。その代わりアイコンは `.75rem` と小さく、枠線や文字との間隔は約2px。見え方は実機確認で確かめる。
