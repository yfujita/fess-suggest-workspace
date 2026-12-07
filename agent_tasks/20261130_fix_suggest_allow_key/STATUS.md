# タスク状態

## 基本情報

- 状態: done
- 現在工程: 完了(フェーズ0〜7 完了)
- 最終更新: 2026-11-30
- 最新作業記録: 0014-pr-review-fixes.md

## 現在の状況

サジェストを矢印キーで操作できるようにした(ホーム・ヘッダー・詳細検索)。Google 風の選択移動、非表示時の ↑/↓ でのサジェスト表示、マウス操作との連動を含む。
- 変更(modules/fess。コミット済みで PR に含まれる。2e88907af と 5792d8243): search.js / styles.css / search.test.js / search-history.test.js。比較基準 SHA は a532cb901be32ecdbef6fedbf005f53df644caf6
- 最終検証: vitest 1142 件成功(カバレッジ閾値内)、BundledBootstrapThemeTest 135 件成功
- フェーズ5(コード・テストレビュー、0006・0010)、フェーズ6(ユーザー実機確認、NG 2 回の修正を経て 3 回目で NG なし。0012)、フェーズ7(task-reviewer。指摘は 0013 で対応)まで完了
- PR: https://github.com/codelibs/fess/pull/3994(`yfujita/fess` の `feature/suggest-arrow-key-navigation`)。外部レビューの Important 2 件(空欄直後の ↓ で古い候補が書き込まれる/Esc で debounce が残る)を 0014 で対応
- プランの優先順位: 0008 > 0003 > 0002 > 0001(0008 のマウス連動は 0003 の拡張としてプラン改訂扱い。0013)

## 次のアクション

1. ユーザーが PR #3994 をレビュー・マージする。ワークスペース側(agent_tasks)の commit の要否はユーザーが判断する(明確な指示がなければ commit しない)
2. ユーザーが別タスクの 0000 を作成する(0013 の 4 の一覧が材料)

## 未解決事項

別タスク候補・仕様上の割り切り・実機で個別に確認していない事項は、0013 の 4 に一覧化した。
- 別タスク候補: サジェストの非同期処理・状態管理の改善(古い応答の破棄、Esc/Enter の取消、route/blur の状態管理、矢印起点の取得のタイムアウト、履歴の既存挙動の癖)、検索履歴リストのマウス・キー連動、偽 `mousemove` 対策
- 実機で個別に確認していない事項: 原因C(選択項目の文字色)、`type=search` の Esc・IME・Tab 確定・キャレット位置

## ユーザー判断待ち

- ワークスペース側(agent_tasks)の commit の要否
- `agent_tasks/20261130_fix_suggest_allow_key/audit/events.jsonl`(未追跡のフックログ)を commit に含めるか
