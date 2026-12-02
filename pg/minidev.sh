#!/usr/bin/env bash
# BIRD Mini-Dev on PostgreSQL, end to end (EKOS RFC 0271):
#
#   pg/minidev.sh [N|all] [dir] [out]        defaults: all, ./minidev-pg; out defaults to <dir>/output-<N>
#
#   1. fetch-minidev.sh postgresql <dir>: the questions, the package and the column descriptions;
#   2. pg/load-minidev.sh: the dump into the server PG_ADMIN_URL names, one schema per database,
#      and the read-only role bird_reader (skipped when the database bird is already loaded);
#   3. run.sh over the 500 questions (or a fixed sample of N), as bird_reader. The gold SQL is in
#      the question file, so the run is scored: EX, Soft-F1 and R-VES are in the report.
#
# Environment:
#   PG_ADMIN_URL        a superuser URL, e.g. postgresql://postgres:secret@localhost:5432/postgres
#   BIRD_READER_PASSWORD  the password given to bird_reader (default bird_reader)
#   ANTHROPIC_API_KEY   the model key (CELL defaults to cells/k2-sonnet-anthropic.toml)
#   PREPARE_ONLY=1      stop after EKOS has read the databases: no model call, no key
set -euo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd)
N=${1:-all}
DIR=${2:-./minidev-pg}
: "${PG_ADMIN_URL:?set PG_ADMIN_URL to a superuser connection URL}"
PW=${BIRD_READER_PASSWORD:-bird_reader}
export CELL=${CELL:-$HERE/cells/k2-sonnet-anthropic.toml}

"$HERE/fetch-minidev.sh" postgresql "$DIR"

BIRD_URL=$(printf '%s' "$PG_ADMIN_URL" | sed -E 's#^(postgres(ql)?://[^/]+)/[^?]*#\1/bird#')
loaded=$(psql "$BIRD_URL" -qAt -c "SELECT count(*) FROM pg_namespace WHERE nspname = 'financial'" 2>/dev/null || echo 0)
if [ "$loaded" = "1" ]; then
  echo "== the database bird is already loaded"
else
  "$HERE/pg/load-minidev.sh" "$DIR/minidev.zip" "$PG_ADMIN_URL" "$PW"
fi

# The run connects as the read-only role, never as the administrator.
HOSTPART=$(printf '%s' "$PG_ADMIN_URL" | sed -E 's#^postgres(ql)?://([^@/]*@)?([^/?]+).*#\3#')
export PG_URL="postgresql://bird_reader:${PW}@${HOSTPART}/bird"
unset PG_ADMIN_URL MYSQL_URL

OUT=${3:-$DIR/output-$N}
if [ "$N" = "all" ]; then
  exec "$HERE/run.sh" "$DIR/mini_dev_postgresql.jsonl" "$DIR/databases" "$OUT"
fi
SAMPLE=$N exec "$HERE/run.sh" "$DIR/mini_dev_postgresql.jsonl" "$DIR/databases" "$OUT"
