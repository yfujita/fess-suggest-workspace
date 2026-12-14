#!/usr/bin/env bash
# 実機確認用の Fess を、ワークスペースの現在のソースからビルドして起動・停止する。
#
# 使い方: fess-dev.sh <build|start|stop|status>
#   build   modules/fess と modules/fess-suggest を .fess-dev/src にコピーしてビルドし、.fess-dev/dist に展開する
#   start   OpenSearch を確認(停止中の fess-opensearch コンテナは起動)し、.fess-dev/dist の Fess を起動して応答を待つ
#   stop    このスクリプトで起動した Fess だけを停止する(OpenSearch は止めない)
#   status  OpenSearch・Fess の状態を表示する
#
# modules/ と ~/.m2 の fess / fess-suggest は変更しないので、IDEA で起動中の Fess に影響しない。
#
# 環境変数:
#   FESS_VERIFY_PORT   Fess のポート(既定 8081。8080 は IDEA で起動する Fess 用に空ける)
#   OPENSEARCH_URL     接続先(既定 http://localhost:9200)
#   OPENSEARCH_CONTAINER  停止していれば起動するコンテナ名(既定 fess-opensearch)
#   FESS_DICTIONARY_PATH  OpenSearch から見た辞書ディレクトリ(既定 /usr/share/opensearch/config/dictionary/)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WORKSPACE_DIR="$(cd "$SCRIPT_DIR/../../../.." && pwd)"
DEV_DIR="$WORKSPACE_DIR/.fess-dev"
SRC_DIR="$DEV_DIR/src"
DIST_DIR="$DEV_DIR/dist"
LOG_DIR="$DEV_DIR/logs"
PID_FILE="$DEV_DIR/fess.pid"

PORT="${FESS_VERIFY_PORT:-8081}"
OS_URL="${OPENSEARCH_URL:-http://localhost:9200}"
OS_CONTAINER="${OPENSEARCH_CONTAINER:-fess-opensearch}"
DICT_PATH="${FESS_DICTIONARY_PATH:-/usr/share/opensearch/config/dictionary/}"
BASE_URL="http://localhost:$PORT"

die() { echo "ERROR: $*" >&2; exit 1; }

# このスクリプトで起動した Fess が動いていれば PID を出力する。PID の再利用に備えてコマンドラインも確かめる。
own_pid() {
  [[ -f "$PID_FILE" ]] || return 1
  local pid
  pid="$(cat "$PID_FILE")"
  [[ -n "$pid" ]] || return 1
  ps -ww -o command= -p "$pid" 2>/dev/null | grep -qF -- "-Dfess.home=$DIST_DIR" || return 1
  echo "$pid"
}

listener() { lsof -nP -iTCP:"$1" -sTCP:LISTEN 2>/dev/null | tail -n +2 || true; }

opensearch_up() { curl -sf -m 5 "$OS_URL" >/dev/null 2>&1; }

# pom から、親ではなくプロジェクト自身の版を取り出す。
project_version() {
  perl -0ne 's{<parent>.*?</parent>}{}s; print $1 if m{<version>([^<]+)</version>}' "$1"
}

build() {
  own_pid >/dev/null && die "確認用の Fess が起動中です。先に stop してください。"
  command -v rsync >/dev/null || die "rsync が見つかりません"

  local module
  for module in fess-suggest fess; do
    [[ -f "$WORKSPACE_DIR/modules/$module/pom.xml" ]] || die "modules/$module がありません"
    mkdir -p "$SRC_DIR/$module"
    rsync -a --delete --exclude /target --exclude /.git "$WORKSPACE_DIR/modules/$module/" "$SRC_DIR/$module/"
  done

  # IDEA 用にコメントアウトした provided は、コピー側では元に戻す(戻さないと配布物に Tomcat が二重に入る)。
  perl -0pi -e 's{<!--\s*<scope>provided</scope>\s*-->}{<scope>provided</scope>}g' "$SRC_DIR/fess/pom.xml"

  cat >"$SRC_DIR/pom.xml" <<'POM'
<?xml version="1.0" encoding="UTF-8"?>
<project xmlns="http://maven.apache.org/POM/4.0.0">
  <modelVersion>4.0.0</modelVersion>
  <groupId>local.fessdev</groupId>
  <artifactId>aggregator</artifactId>
  <version>1</version>
  <packaging>pom</packaging>
  <modules>
    <module>fess-suggest</module>
    <module>fess</module>
  </modules>
</project>
POM

  # install ではなく package にする(~/.m2 の SNAPSHOT を上書きしない)。
  (cd "$SRC_DIR" && mvn -B -q clean package -Dmaven.test.skip=true)

  local zip
  zip="$(ls "$SRC_DIR"/fess/target/releases/fess-*.zip 2>/dev/null | head -1)"
  [[ -n "$zip" ]] || die "配布 zip が作られていません"
  rm -rf "$DIST_DIR" "$DEV_DIR/unzip"
  mkdir -p "$DEV_DIR/unzip"
  unzip -q "$zip" -d "$DEV_DIR/unzip"
  mv "$DEV_DIR"/unzip/fess-* "$DIST_DIR"
  rmdir "$DEV_DIR/unzip"

  # 版が fess-parent の suggest.version と食い違うと、reactor ではなく ~/.m2 の fess-suggest が同梱され、
  # ソースの変更が反映されない。同梱された jar がいまビルドしたものかを確かめる。
  local suggest_version jar
  suggest_version="$(project_version "$SRC_DIR/fess-suggest/pom.xml")"
  jar="fess-suggest-$suggest_version.jar"
  cmp -s "$SRC_DIR/fess-suggest/target/$jar" "$DIST_DIR/app/WEB-INF/lib/$jar" ||
    die "配布物の fess-suggest が、ビルドしたものと一致しません(版の食い違いを確認してください)"
  echo "build 完了: $DIST_DIR"
}

start() {
  local pid
  if pid="$(own_pid)"; then
    echo "起動済みです: $BASE_URL (pid $pid)"
    return 0
  fi
  [[ -x "$DIST_DIR/bin/fess" ]] || die "先に build してください"
  [[ -z "$(listener "$PORT")" ]] || die "ポート $PORT は使用中です(停止せず、使用元を確認してください):
$(listener "$PORT")"

  if ! opensearch_up; then
    docker inspect "$OS_CONTAINER" >/dev/null 2>&1 ||
      die "$OS_URL に接続できず、コンテナ $OS_CONTAINER もありません"
    echo "OpenSearch コンテナ $OS_CONTAINER を起動します"
    docker start "$OS_CONTAINER" >/dev/null
    local i
    for i in $(seq 1 60); do
      opensearch_up && break
      sleep 2
    done
    opensearch_up || die "OpenSearch が起動しません(docker logs $OS_CONTAINER)"
  fi

  mkdir -p "$LOG_DIR" "$DEV_DIR/temp"
  rm -f "$PID_FILE"
  FESS_PORT="$PORT" \
    FESS_LOG_PATH="$LOG_DIR" \
    FESS_LOG_LEVEL="${FESS_LOG_LEVEL:-info}" \
    FESS_TEMP_PATH="$DEV_DIR/temp" \
    SEARCH_ENGINE_HTTP_URL="$OS_URL" \
    FESS_DICTIONARY_PATH="$DICT_PATH" \
    FESS_JAVA_OPTS="-Dfess.config.adaptive.load.control=90" \
    "$DIST_DIR/bin/fess" -d -p "$PID_FILE" >"$LOG_DIR/console.log" 2>&1

  local i
  for i in $(seq 1 90); do
    sleep 2
    own_pid >/dev/null || die "Fess が終了しました。$LOG_DIR/fess.log と console.log を確認してください"
    if curl -sf -m 5 "$BASE_URL/api/v2/health" >/dev/null 2>&1; then
      echo "起動しました: $BASE_URL (pid $(own_pid))"
      return 0
    fi
  done
  die "180 秒以内に応答がありません。$LOG_DIR/fess.log を確認し、不要なら stop してください"
}

stop() {
  local pid i
  if ! pid="$(own_pid)"; then
    echo "このスクリプトで起動した Fess は動いていません"
    rm -f "$PID_FILE"
    return 0
  fi
  kill "$pid"
  for i in $(seq 1 60); do
    own_pid >/dev/null || break
    sleep 1
  done
  own_pid >/dev/null && die "pid $pid が停止しません"
  rm -f "$PID_FILE"
  echo "停止しました (pid $pid)"
}

status() {
  if opensearch_up; then echo "OpenSearch: 起動中 ($OS_URL)"; else echo "OpenSearch: 応答なし ($OS_URL)"; fi
  local pid
  if pid="$(own_pid)"; then
    echo "確認用 Fess: 起動中 ($BASE_URL, pid $pid, ログ $LOG_DIR)"
  else
    echo "確認用 Fess: 停止中"
  fi
  local port
  for port in 8080 "$PORT"; do
    echo "ポート $port: $(listener "$port" | awk '{print $1" (pid "$2")"}' | head -1)"
  done
}

case "${1:-}" in
  build) build ;;
  start) start ;;
  stop) stop ;;
  status) status ;;
  *) sed -n '2,/^set -euo/p' "$0" | sed '$d' | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
