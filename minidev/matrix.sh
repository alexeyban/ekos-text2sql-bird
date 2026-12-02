#!/usr/bin/env bash
# The BIRD Mini-Dev table: EKOS K2 with each model on each edition (SQLite, MySQL, PostgreSQL).
#
#   minidev/matrix.sh [N|all] [root]        defaults: all, ./minidev-matrix
#
#   N         questions per cell: a fixed sample of N (the same N questions in every cell), or all
#             500. A cell is never mixed: re-running the same command resumes each cell from its
#             checkpoint, and nothing already answered is paid for again.
#   root      downloads, one EKOS workspace per edition, and results/<edition>/<model>-<N>/
#
# Environment:
#   ANTHROPIC_API_KEY   the model key (every cell uses Anthropic's API)
#   MODELS              default "haiku sonnet opus"  → cells/k2-<model>-anthropic.toml
#   EDITIONS            default "sqlite mysql postgresql"
#   PG_ADMIN_URL        a PostgreSQL superuser URL (the postgresql edition)
#   MYSQL_ADMIN_URL     a MySQL administrator URL (the mysql edition; server with
#                       lower_case_table_names=1)
#   PREPARE_ONLY=1      download, load and compile every edition: no model call, no key
#
# At the end, minidev/table.py writes <root>/results/README.md from the run reports: EX per model
# and edition, and Overall over every question answered. A cell that has not run is shown as "—",
# and a cell that stopped early (its spending cap) is marked. Nothing is filled in by hand.
set -uo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd)
N=${1:-all}
ROOT=$(realpath -m "${2:-./minidev-matrix}")
MODELS=${MODELS:-haiku sonnet opus}
EDITIONS=${EDITIONS:-sqlite mysql postgresql}
mkdir -p "$ROOT/results"

# One download of the 3.5 GB package for all editions: the first edition fetches it, the others
# get a hard link (or a copy where a link is not possible).
share_package() {
  local from="" ed
  for ed in $EDITIONS; do
    if [ -f "$ROOT/$ed/minidev.zip" ]; then from="$ROOT/$ed/minidev.zip"; break; fi
  done
  if [ -z "$from" ]; then
    local first=${EDITIONS%% *}
    "$HERE/fetch-minidev.sh" "$first" "$ROOT/$first" || return 1
    from="$ROOT/$first/minidev.zip"
  fi
  for ed in $EDITIONS; do
    mkdir -p "$ROOT/$ed"
    [ -f "$ROOT/$ed/minidev.zip" ] || ln "$from" "$ROOT/$ed/minidev.zip" 2>/dev/null \
      || cp "$from" "$ROOT/$ed/minidev.zip"
  done
}

driver() {
  case "$1" in
    sqlite) echo "$HERE/sqlite/minidev.sh" ;;
    mysql) echo "$HERE/mysql/minidev.sh" ;;
    postgresql) echo "$HERE/pg/minidev.sh" ;;
    *) return 1 ;;
  esac
}

share_package || { echo "the Mini-Dev package could not be downloaded" >&2; exit 1; }

failed=()
for ed in $EDITIONS; do
  d=$(driver "$ed") || { echo "unknown edition $ed" >&2; exit 2; }
  case "$ed" in
    mysql) [ -n "${MYSQL_ADMIN_URL:-}" ] || { echo "== skip mysql: MYSQL_ADMIN_URL is not set"; failed+=("mysql/*"); continue; } ;;
    postgresql) [ -n "${PG_ADMIN_URL:-}" ] || { echo "== skip postgresql: PG_ADMIN_URL is not set"; failed+=("postgresql/*"); continue; } ;;
    *) ;;
  esac
  for m in $MODELS; do
    cell="$HERE/cells/k2-$m-anthropic.toml"
    [ -f "$cell" ] || { echo "no cell $cell" >&2; exit 2; }
    out="$ROOT/results/$ed/$m-$N"
    echo "================================================================"
    echo "== $ed × $m ($N questions) → $out"
    if ! CELL="$cell" "$d" "$N" "$ROOT/$ed" "$out"; then
      echo "== $ed × $m did not finish; re-run the same command to resume it"
      failed+=("$ed/$m")
    fi
    [ -n "${PREPARE_ONLY:-}" ] && break   # one prepare per edition is enough
  done
done

if [ -z "${PREPARE_ONLY:-}" ]; then
  python3 "$HERE/minidev/table.py" "$ROOT/results" "$N" > "$ROOT/results/README.md" \
    && echo "== table: $ROOT/results/README.md" && cat "$ROOT/results/README.md"
fi
if [ ${#failed[@]} -gt 0 ]; then
  echo "== not finished: ${failed[*]}"
  exit 1
fi
