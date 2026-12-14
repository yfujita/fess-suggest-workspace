# fess-suggest-workspace

## プロジェクト概要

このプロジェクトはfessサジェスト機能を開発するためのワークスペース。

## モジュール構成

- modules/fess-suggest: fessのサジェスト用ライブラリ
- modules/fess: fess本体。fess-suggestを利用するアプリケーション。

## 技術スタック



## 参照先

- タスク管理: `agent_tasks/{タスク名}/`(新規タスクは `scripts/new-task.sh` で作成する)
- 作業ワークフロー: `.claude/rules/task-workflow.md`(サブエージェントの使い分けもここに従う)
- タスクの設計書: `agent_tasks/{タスク名}/task_docs/`
- 共通リファレンス: `docs/global/references/`
- 実機確認: `verify-fess` スキル(`.claude/skills/verify-fess/`)で Fess をビルド・起動し、API とブラウザ(`playwright-cli` スキル)で確かめる。画面を含む確認は `fess-verifier` サブエージェントに任せられる
- 監査ログ: Hooks(`.claude/settings.json`)が `.claude/hooks/audit.py` で実行イベントを `agent_tasks/{タスク名}/audit/events.jsonl` に自動記録する(gitignore対象。タスク未特定時は `.claude/audit/events.jsonl`)
- 人間向けの文書: ユーザーが人間向けの文章や既存文書の読みやすい版を求めたときは `human-readable-writing` スキル(`.claude/skills/human-readable-writing/`)を使う。出力先の `human-readable/` は gitignore 対象の派生物で、設計・実装の根拠として参照しない

## 開発ルール

- 既存の設計・実装との整合性を優先する
- 要件にない機能を追加しない
- 変更に対応する検証(ビルド・テスト・リントなど)を実施する

## 制約

- 明確な指示がなければ変更実施後にgit commitを行わないこと。
