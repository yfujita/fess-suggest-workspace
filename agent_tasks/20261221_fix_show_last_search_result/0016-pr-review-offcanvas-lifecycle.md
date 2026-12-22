# 0016 PR #4269 のレビュー対応(オフキャンバスのライフサイクル)

0000〜0015 は書き換えない。0008・0010・0011 の「`showing` でもすぐ `hide()` する」は、本書で置き換わる(現行は本書)。

## 経緯

0015 の変更を `modules/fess` のブランチ `fix/theme-clear-previous-results-on-search`(コミット `25c957544`)にして、`codelibs/fess` の `main` へ PR #4269 を作成した(ユーザーの指示。向き先は `yfujita/fess` ではなく `codelibs/fess` とユーザーが指定)。PR のレビュー(92/100、Critical 0 / Important 2 / Suggestion 1)を受けた。

## 指摘と判断

| 指摘 | 判断 | 対応 |
|---|---|---|
| I-01 開く途中(`showing`)に `hide()` するとフォーカストラップが残る可能性 | **適切**。同梱の Bootstrap 5.3.9 のソース(`bootstrap.min.js` の Offcanvas)で、`show()` の完了コールバックが `focustrap.activate()`、`hide()` は即 `deactivate()`、`hide` の完了コールバックには無効化がない順序を確認。実機(`fess-verifier`、`inst._focustrap._isActive`)で、T=0〜280 ms の 12 回すべてで `true` のまま残ることを確認。ただし実害は観察されず(閉じたパネルは `visibility:hidden` で、トラップがフォーカスを戻せない。次に開閉すれば解除される)。0011 の「トラップが残らない」の確認は、フォーカスの挙動だけを見ていたため、内部状態の不整合を見落としていた | `showing` のときは `shown.bs.offcanvas` を待ってから `hide()`(`{ once: true }`、パネルごとに `WeakSet` で待ちを 1 回に)。独自のタイマーなし |
| I-02 結果画面を離れるときもパネルを閉じる | **適切**。実機(8082=変更前)で、パネルを開いて戻るとパネル・バックドロップ・`body{overflow:hidden}` が 3/3 で残ることを確認(変更前からの問題)。0012・0014 で「任意のユーザー判断」としていた項目で、レビューで求められたため対応 | `cancelSearch()` で `closeMobileFacetPanel()` を呼ぶ |
| S-01 エラーバナーでオプションバーが動く | マージ条件ではない(レビューの記載)。バナーを下に移すと、エラーの見え方が変わる仕様の変更になる | **対応しない**(次の機会に判断。0015 の「残る動き」と併せてユーザー判断) |

## 変更

- `modules/fess/src/main/webapp/themes/bootstrap/assets/search.js`: `closeMobileFacetPanel()`(上記)、`cancelSearch()` に 1 行。
- `modules/fess/src/test/js/themes/bootstrap/search.test.js`: 旧「`showing` でもすぐ `hide()`」のテストを、新仕様のテストに置き換え(`showing` では待つ・終了で 1 回だけ閉じる・複数検索でも 1 回・`show` は即閉じる)。`cancelSearch()` でパネルを閉じる 3 件(`show`/`showing`/閉じている)を追加。
- `modules/fess/src/test/js/themes/bootstrap/results-lifecycle.test.js`: 実際の Bootstrap 5.3.9(`bootstrap.min.js` を読み込む)で 4 件(開く途中の検索・開いている状態の検索・離脱・開く途中の離脱)。トランジションの長さ(50 ms)だけ `getComputedStyle` で差し込み、`aria-modal`・バックドロップ・`body` の overflow・トラップ(パネル外の入力にフォーカスして、パネルに奪われないか)を確認。

## 検証

- `NODE_OPTIONS=--no-webstorage npm test`: 30 ファイル成功、**1517 件成功 / 1 件スキップ**(カバレッジ Statements 92.35 / Branches 82.34 / Functions 92.37 / Lines 94.19)。`BundledBootstrapThemeTest`: 136 件成功。
- 退行検出(一時的に変更し、`cmp` で復元を確認): 旧挙動(`showing` でもすぐ `hide()`)に戻すと 5 件失敗(実際の Bootstrap の 2 件を含む=トラップが残る)。`cancelSearch()` の呼び出しを外すと 4 件失敗。
- 実機(`fess-verifier`、8081 を再ビルド、search.js md5 1d0f4491…=ソースと一致。データ変更なし):
  - A 検索開始(375px、T=0・100・200・280・対照 350、各 3 ラウンド): 全 15 回で `_focustrap._isActive=false`、`_isShown=false`、`_backdrop._isAppended=false`、`aria-modal` なし、バックドロップ 0、`body` の overflow・padding-right 空、検索は開始。パネルが閉じ終わるまで(クリックから): T=0 で約 600 ms、T=100 で約 500 ms、T=200 で約 395 ms、T=280 で約 320 ms、対照(`show`)で約 310 ms。
  - B 離脱(`history.back()` でトップへ): 8081 は `show`・`showing` のどちらも 3/3 でパネル閉・バックドロップ 0・overflow 空・トラップなし。**8082(変更前)は 3/3 でパネル・バックドロップ・`overflow:hidden` が残る**。
  - C 回帰(1280px): ページ送り 3 回・ファセット 1 回が正常、コンソールのエラー 0 件。

## 影響・留意点

- 開く途中に検索を開始した場合、パネルが閉じるまでの時間が、変更前の約 0.3 秒以内から、最大で約 0.6 秒(開き終わるのを待つ)になる。その間、ローディングはパネルの裏に隠れる。ローカルの応答は約 40 ms と速く、パネルが閉じる前に結果が返るため、実機ではローディングが最前面に出た時点がなかった(15 回)。応答が遅い環境での見え方は未確認。結果の表示はパネルが閉じるまで隠れる場合がある。
- 0014 の「パネルを閉じる途中(約 0.3 秒)に応答が届くと…フォーカスが戻る場合がある」は、`showing` のときは待ってから閉じる形になったため、時間の条件が変わる(最大約 0.6 秒)。

## 未確認

- 応答が遅い環境での、開く途中の検索のローディングの見え方。
- 実機のタッチ操作・iOS Safari・WebKit・Firefox。
- トップページのスクロール可否(トップが 1 画面に収まり、判定できなかった。`body` のスタイルで判断)。

## 環境・次のアクション

- 8081(修正後、pid 36083)と 8082(変更前 main の clone、pid 25725)は起動中(ユーザーの比較用)。旧 8081 の pid 29808 は再ビルドのために停止した。
- `modules/fess` のブランチにコミットを追加して push(PR #4269 に反映)。ワークスペース側(`agent_tasks/`)はコミットしない。
- PR のマージ判断・S-01・0015 の「残る動き」は、ユーザーの判断。
