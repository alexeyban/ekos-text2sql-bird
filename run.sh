#!/usr/bin/env bash
# EKOS on BIRD: answer a BIRD question file over its databases and write the predictions in
# BIRD's format.
#
#   ./run.sh <questions.json> <databases_dir> [out_dir]
#
#   questions.json  BIRD's test.json (or dev.json): question_id, db_id, question, evidence, SQL.
#                   SQL may be empty: questions are predicted, never scored without a gold SQL.
#   databases_dir   one folder per database: <db>/<db>.sqlite and <db>/database_description/*.csv
#                   (with PG_URL or MYSQL_URL, only <db>/database_description/*.csv: the data is
#                   on the server)
#   out_dir         default ./output — predictions, logs, the run report and its checkpoint
#
#   PREPARE_ONLY=1  stop after reading the databases: no model call, no key needed.
#   PG_URL=<url>     the databases are schemas of a PostgreSQL server, one per db_id, read through
#                   a SELECT-only role (EKOS RFC 0271; pg/load-minidev.sh loads BIRD Mini-Dev so).
#   MYSQL_URL=<url>  the same on MySQL: one database per db_id, a SELECT-only user, a server
#                   started with lower_case_table_names=1 (EKOS RFC 0272; mysql/load-minidev.sh).
#                   Either URL stays in the environment: it is never written to a file.
#   SAMPLE=<N>       answer a fixed sample of N questions, spread over the databases, instead of
#                   all of them: a quick check that costs about $0.002 per question. Use a
#                   separate out_dir for a sample.
#
# Needs: the `ekos` program (./install-ekos.sh, the Docker image, or EKOS_BIN), and the model key the
# cell names: OPENCODE_API_KEY (default cell, cells/k2.toml) or ANTHROPIC_API_KEY
# (CELL=cells/k2-anthropic.toml).
# Re-running the same command after an interruption resumes: answered questions are not asked
# again (their results are in out_dir/reports/*.partial.jsonl), and model answers already
# received are served from the local cache.
set -euo pipefail

if [ $# -lt 2 ]; then
  sed -n '2,15p' "$0"
  exit 2
fi
QUESTIONS=$(realpath "$1")
DATABASES=$(realpath "$2")
OUT=$(realpath -m "${3:-./output}")
HERE=$(cd "$(dirname "$0")" && pwd)
# The program: EKOS_BIN, else the one ./install-ekos.sh put in ./ekos-bin, else `ekos` on PATH.
if [ -n "${EKOS_BIN:-}" ]; then EKOS=$EKOS_BIN
elif [ -x "$HERE/ekos-bin/ekos" ]; then EKOS=$HERE/ekos-bin/ekos
else EKOS=ekos; fi
CELL=${CELL:-$HERE/cells/k2.toml}

[ -f "$QUESTIONS" ] || { echo "no question file $QUESTIONS" >&2; exit 2; }
[ -d "$DATABASES" ] || { echo "no database directory $DATABASES" >&2; exit 2; }
# The key variable the cell names (OPENCODE_API_KEY for cells/k2.toml, ANTHROPIC_API_KEY for
# cells/k2-anthropic.toml).
KEY_ENV=$(sed -n 's/^api-key-env *= *"\(.*\)"/\1/p' "$CELL" | head -1)
# PREPARE_ONLY=1 stops after `prepare`: it reads the databases and calls no model, so it needs no key.
if [ -z "${PREPARE_ONLY:-}" ]; then
  [ -n "${!KEY_ENV:-}" ] || { echo "$KEY_ENV is not set (the cell $CELL reads it)" >&2; exit 2; }
fi
command -v "$EKOS" >/dev/null || { echo "ekos binary not found ($EKOS): run ./install-ekos.sh" >&2; exit 2; }

mkdir -p "$OUT/logs" "$OUT/reports"
LOG="$OUT/logs/run-$(date -u +%Y%m%dT%H%M%SZ).log"
exec > >(tee -a "$LOG") 2>&1
echo "== $(date -u +%FT%TZ)  $("$EKOS" --version)"
echo "   questions: $QUESTIONS"
echo "   databases: $DATABASES"
echo "   output:    $OUT"

# A local benchmark suite over the given files: nothing is downloaded, and the inputs are only
# read (they are linked, not copied).
BENCH="$OUT/work/bench"
SUITE="$BENCH/bird-submission"
mkdir -p "$SUITE/configs"
ln -sfn "$QUESTIONS" "$SUITE/questions.json"
ln -sfn "$DATABASES" "$SUITE/databases"
cp "$CELL" "$SUITE/configs/k2.toml"
if [ -n "${PG_URL:-}" ] && [ -n "${MYSQL_URL:-}" ]; then
  echo "PG_URL and MYSQL_URL are both set; give one" >&2
  exit 2
elif [ -n "${PG_URL:-}" ]; then
  DIALECT=postgres
  echo "   engine:    PostgreSQL (PG_URL)"
elif [ -n "${MYSQL_URL:-}" ]; then
  DIALECT=mysql
  echo "   engine:    MySQL (MYSQL_URL)"
else
  DIALECT=sqlite
fi
cat > "$SUITE/suite.toml" <<TOML
name = "bird-submission"
adapter = "bird"
version = "BIRD (local input)"
dialect = "$DIALECT"
new-dev = false

[questions]
file = "questions.json"

[databases]
file = "databases"

[split]
seed = 244
tune-fraction = 0.0
TOML
if [ "$DIALECT" = postgres ]; then
  printf '\n[postgres]\nurl-env = "PG_URL"\n' >> "$SUITE/suite.toml"
elif [ "$DIALECT" = mysql ]; then
  printf '\n[mysql]\nurl-env = "MYSQL_URL"\n' >> "$SUITE/suite.toml"
fi

# Every command keeps its state under out_dir: the EKOS home and the project ledgers built from
# each database, the model-answer cache and the usage log.
export EKOS_HOME="$OUT/work/ekos-home"

echo "== prepare: one EKOS project per database (schema, column descriptions, profiles)"
"$EKOS" eval bench prepare --suite bird-submission --bench-dir "$BENCH" --offline

if [ -n "${PREPARE_ONLY:-}" ]; then
  echo "== PREPARE_ONLY: the databases are compiled and profiled; no model was called."
  echo "   Run the same command without PREPARE_ONLY to answer the questions."
  exit 0
fi

RESUME=()
PARTIAL=$(ls -t "$OUT"/reports/*-all.partial.jsonl 2>/dev/null | head -1 || true)
if [ -n "$PARTIAL" ]; then
  echo "== resuming from $PARTIAL"
  RESUME=(--resume "$PARTIAL")
fi

PICK=()
if [ -n "${SAMPLE:-}" ]; then
  echo "== run: answer a fixed sample of $SAMPLE questions"
  PICK=(--sample "$SAMPLE")
else
  echo "== run: answer every question"
fi
"$EKOS" eval bench run --suite bird-submission --bench-dir "$BENCH" --cell k2 --split all \
  --allow-metered --reports-dir "$OUT/reports" "${PICK[@]}" "${RESUME[@]}"

REPORT=$(ls -t "$OUT"/reports/*-all.json | head -1)
echo "== export: $REPORT"
"$EKOS" eval bench export "$REPORT" --target bird-submission --bench-dir "$BENCH" --out "$OUT"
cp "$(ls -t "$OUT"/predict_bird-submission_*_all.json | head -1)" "$OUT/predict.json"
echo "== done: $OUT/predict.json"
