#!/usr/bin/env bash
# fess をローカル起動できる状態にセットアップする。
#   1. fess_config.properties の adaptive.load.control を 90 にする
#   2. mvn antrun:run
#   3. mvn clean package
#   4. pom.xml を IDEA 用に編集(「Disable scope at development on IDEA」直後の provided をコメントアウト)
#
# 使い方: setup.sh [fess ディレクトリ] [--skip-build]
#   --skip-build: 手順 2・3 (mvn) を省略し、ファイル編集だけ行う
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WORKSPACE_DIR="$(cd "$SCRIPT_DIR/../../../.." && pwd)"
FESS_DIR="$WORKSPACE_DIR/modules/fess"
SKIP_BUILD=false

for arg in "$@"; do
  case "$arg" in
    --skip-build) SKIP_BUILD=true ;;
    *) FESS_DIR="$(cd "$arg" && pwd)" ;;
  esac
done

CONFIG="$FESS_DIR/src/main/resources/fess_config.properties"
POM="$FESS_DIR/pom.xml"

for f in "$CONFIG" "$POM"; do
  [[ -f "$f" ]] || { echo "ERROR: $f が見つかりません" >&2; exit 1; }
done

echo "== [1/4] adaptive.load.control=90 を設定"
if ! grep -q '^adaptive\.load\.control=' "$CONFIG"; then
  echo "ERROR: $CONFIG に adaptive.load.control がありません" >&2
  exit 1
fi
sed -i.bak 's/^adaptive\.load\.control=.*/adaptive.load.control=90/' "$CONFIG" && rm -f "$CONFIG.bak"
grep -n '^adaptive\.load\.control=' "$CONFIG"

cd "$FESS_DIR"
if [[ "$SKIP_BUILD" == false ]]; then
  echo "== [2/4] mvn antrun:run"
  mvn antrun:run
  echo "== [3/4] mvn clean package"
  mvn clean package
else
  echo "== [2/4][3/4] --skip-build のため mvn をスキップ"
fi

echo "== [4/4] pom.xml の provided scope をコメントアウト"
# マーカーコメントの直後の行にある <scope>provided</scope> だけを対象にする。
# 既にコメントアウト済みの行はパターンに一致しないため、再実行しても変化しない。
perl -0pi -e 's{(<!-- Disable scope at development on IDEA -->\n(\s*))<scope>provided</scope>}{$1<!-- <scope>provided</scope> -->}g' "$POM"
grep -n -A1 'Disable scope at development on IDEA' "$POM"

echo "== 完了"
