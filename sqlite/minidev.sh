#!/usr/bin/env bash
# BIRD Mini-Dev on SQLite, end to end:
#
#   sqlite/minidev.sh [N|all] [dir] [out]        defaults: all, ./minidev-sqlite; out defaults to <dir>/output-<N>
#
#   1. fetch-minidev.sh sqlite <dir>: the questions, the package, the SQLite files and the column
#      descriptions;
#   2. run.sh over the 500 questions (or a fixed sample of N), scored against the gold SQL in the
#      question file. No server: the databases are the package's .sqlite files, opened read-only.
#
# Environment: ANTHROPIC_API_KEY (CELL defaults to cells/k2-sonnet-anthropic.toml);
# PREPARE_ONLY=1 stops after EKOS has read the databases: no model call, no key.
set -euo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd)
N=${1:-all}
DIR=${2:-./minidev-sqlite}
export CELL=${CELL:-$HERE/cells/k2-sonnet-anthropic.toml}
unset PG_URL MYSQL_URL

"$HERE/fetch-minidev.sh" sqlite "$DIR"

OUT=${3:-$DIR/output-$N}
if [ "$N" = "all" ]; then
  exec "$HERE/run.sh" "$DIR/mini_dev_sqlite.jsonl" "$DIR/databases" "$OUT"
fi
SAMPLE=$N exec "$HERE/run.sh" "$DIR/mini_dev_sqlite.jsonl" "$DIR/databases" "$OUT"
