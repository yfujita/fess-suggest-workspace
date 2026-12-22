# 0015 ローディングの位置変更と、解放時の同時表示の解消(ユーザーの追加指示)

プラン外の追加指示。軽微な変更なのでプランは作り直さない(task-workflow「途中の追加指示」)。0002〜0014 は書き換えない。

## 指示(ユーザー)

検索ページ内の再検索(ページ送り・ファセットなど)で、ソート・件数・言語のバー(`#options-bar`)が、ローディングの表示・非表示で上下に動き、目が疲れる。フッターの移動は許容する。ローディングを、検索ステータス(「… の検索結果 N 件中 …」)のあたりに、検索結果領域のローディングとして出してほしい。

## 原因

`#search-loading` が `#options-bar` より上にあり、`my-4`(上下 1.5rem ずつ)の余白があった。表示するたびにバー以下が約 72px(24px + 余白)下がり、消すと戻った。8082(変更前の main)での実測も同じ 72px。

## 変更

- `modules/fess/src/main/webapp/themes/bootstrap/index.html`: `#search-loading` を、`#subheader` 内の `#results-status` の直前(同じ列)に移した。クラスは `d-none text-center text-muted my-4` → `d-none text-muted mb-3`(左寄せ、縦余白をステータス行と同じ 1 行ぶんに)。ローディング表示中の `#results-status` は空なので、同じ位置を引き継ぐ。
- `modules/fess/src/main/webapp/themes/bootstrap/assets/search.js`: `renderResults(env)`・`renderPagination(env)` の直後(`await loadLabels()` の前)で `showSearchLoading(false)` を呼ぶ。実機で、モバイルのとき応答解放時に約 1 フレーム「ローディングが表示されたまま結果が描画される」状態が出たため(0015 の実測 1)。`finally` の呼び出しは残す(失敗・離脱の経路用。冪等)。
- テスト:
  - `results-lifecycle.test.js`: 「where the loading indicator sits in the results page」2 件(バーの下・ステータスの直前・同じ列・縦余白なし)。旧 `index.html` に戻すと 2 件とも失敗することを確認。
  - `search.test.js`: T-08 内に「while the labels are outstanding, the results are shown and the loading line is already gone」1 件。`showSearchLoading(false)` を外すと失敗することを確認(復元は `cmp` で確認)。

## 要件・前回の回答との関係

- Q2(「ローディングを消すタイミングは現状維持」)からの変更: ローディングを消すタイミングが「ラベル取得後・ファセット描画後」から「結果描画と同じ処理」になった。ファセットは、ローディングが消えた後に遅れて現れる(`/labels` が速ければ体感差は小さい)。ユーザーの追加指示(チラつきを減らす)に沿った変更で、`fess:search:after` の発火位置は不変。ユーザーには報告済み。
- 0000 は変更していない。

## 検証

- `NODE_OPTIONS=--no-webstorage npm test`: 30 ファイル成功、**1507 件成功 / 1 件スキップ**(カバレッジ Statements 92.34 / Branches 82.34 / Functions 92.36 / Lines 94.18)。`BundledBootstrapThemeTest`: 136 件成功(index.html 変更後に実行)。
- 実機(`fess-verifier`、8081 を再ビルドして実施。8082 は比較のみ。データ変更なし):
  1. 位置の実測(index.html md5 d1a8bb87…): ページ送り・ファセット・チップ解除を、デスクトップ 1280px・モバイル 375px で、`/api/v2/search` を保留・解放して全フレーム記録。**`#options-bar` の top は全フレームで 72px(動き 0px)。8082 は 72 → 144(+72px)**。ローディングの top(114px)と、解放後の `#results-status` の top(114px)の差は 0px。保留中は最前面で「検索中…」が見える。500 のときは、エラーバナー出現でバーが下がる(デスクトップ +66px、モバイル +90px。仕様どおり)。JS エラーなし。スクリーンショット: `.playwright-cli/r4-*.png`。
  2. 解放直後のフレーム(search.js md5 1f4049d5…): **ローディングと結果が同時に見えるフレームは、全パターン(labels 通常・遅延 × 3 操作 × 2 幅 × 3 ラウンド)で 0**。バーの top は全フレームで 72px。labels を遅らせると、結果が先に出て、ファセットは解放後に遅れて現れる。

## 残る動き(未対応。ユーザーの指示の範囲外のため、手を入れていない)

結果が現れた後のフレームで、最初の結果の top が動く場合がある。バーは動かない。原因は 3 つ(fess-verifier の推測を含む)。

1. 人気ワード行(`#results-popular-words`、+21px): `/api/v2/popular-words` の別リクエストの完了後に描画(search.js 1246 付近・2684-2699)。結果の 1 フレーム後に出ることがある。
2. モバイルのファセットのトグル行(`#facet-toggle-wrap`、+39px): `renderFacets`(search.js 2406・2412)。`await loadLabels()` の後なので、labels が遅いと結果より遅れる。
3. ファセット選択後のチップ行(`#active-chips`、+29px): `renderActiveChips`(`await loadLabels()` の後)。

いずれも、変更前から `resetResultsView()` 相当の経路で後から描かれていた要素で、本タスクの要件(R-01〜R-07)の対象外。直す場合は、(a) 結果と同じ処理で描く(チップ行は labels を待たない)、(b) 高さを予約する、のどちらか。判断はユーザー。

その他の未確認: ページ全体の高さ(`scrollHeight`)の変化(結果が短くスクロールが出ず測れていない)、体感のタイミング(ローカルの応答が数 ms〜十数 ms と速い)、実機のモバイル端末・WebKit・Firefox。

## 環境

- 8081(修正後、pid 29808)と 8082(変更前の main の clone `/private/tmp/claude-501/s/170641166506/scratchpad/fess-main-baseline`、pid 25725)は、ユーザーの比較のため起動中。停止はユーザーの指示があってから、自分で起動したものだけ pid 指定で行う。
- コミットはしていない。
