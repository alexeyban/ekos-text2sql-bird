#!/usr/bin/env bash
# BIRD Mini-Dev on MySQL, end to end (EKOS RFC 0272):
#
#   mysql/minidev.sh [N|all] [dir] [out]        defaults: all, ./minidev-mysql; out defaults to <dir>/output-<N>
#
#   1. fetch-minidev.sh mysql <dir>: the questions, the package and the column descriptions;
#   2. mysql/load-minidev.sh: the dump into the server MYSQL_ADMIN_URL names, one database per
#      BIRD database, and the read-only user bird_reader (skipped when already loaded);
#   3. run.sh over the 500 questions (or a fixed sample of N), as bird_reader, scored against the
#      gold SQL in the question file.
#
# Environment:
#   MYSQL_ADMIN_URL       an administrator URL, e.g. mysql://root:secret@localhost:3306; the server
#                         must have been started with --lower-case-table-names=1
#   BIRD_READER_PASSWORD  the password given to bird_reader (default bird_reader)
#   ANTHROPIC_API_KEY     the model key (CELL defaults to cells/k2-sonnet-anthropic.toml)
#   PREPARE_ONLY=1        stop after EKOS has read the databases: no model call, no key
set -euo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd)
N=${1:-all}
DIR=${2:-./minidev-mysql}
: "${MYSQL_ADMIN_URL:?set MYSQL_ADMIN_URL to an administrator connection URL}"
PW=${BIRD_READER_PASSWORD:-bird_reader}
export CELL=${CELL:-$HERE/cells/k2-sonnet-anthropic.toml}

"$HERE/fetch-minidev.sh" mysql "$DIR"

# mysql://user:password@host:port → the client's own variables, so no password is on a command line.
re='^mysql://([^:@/]+)(:([^@/]*))?@([^:/]+)(:([0-9]+))?/?$'
[[ "$MYSQL_ADMIN_URL" =~ $re ]] || { echo "MYSQL_ADMIN_URL is not mysql://user:password@host:port" >&2; exit 2; }
export MYSQL_USER=${BASH_REMATCH[1]} MYSQL_PWD=${BASH_REMATCH[3]} MYSQL_HOST=${BASH_REMATCH[4]}
export MYSQL_TCP_PORT=${BASH_REMATCH[6]:-3306}

loaded=$(mysql -u"$MYSQL_USER" --batch --skip-column-names \
  -e "SELECT COUNT(*) FROM information_schema.SCHEMATA WHERE SCHEMA_NAME = 'financial'" 2>/dev/null || echo 0)
if [ "$loaded" = "1" ]; then
  echo "== the BIRD databases are already loaded"
else
  "$HERE/mysql/load-minidev.sh" "$DIR/minidev.zip" "$PW"
fi

# The run connects as the read-only user, never as the administrator.
export MYSQL_URL="mysql://bird_reader:${PW}@${MYSQL_HOST}:${MYSQL_TCP_PORT}"
unset MYSQL_ADMIN_URL MYSQL_PWD MYSQL_USER

OUT=${3:-$DIR/output-$N}
if [ "$N" = "all" ]; then
  exec "$HERE/run.sh" "$DIR/mini_dev_mysql.jsonl" "$DIR/databases" "$OUT"
fi
SAMPLE=$N exec "$HERE/run.sh" "$DIR/mini_dev_mysql.jsonl" "$DIR/databases" "$OUT"
