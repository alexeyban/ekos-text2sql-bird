#!/usr/bin/env bash
# The image's entry point:
#   demo [N] [dir]                                 ./demo.sh — the quick scored run on BIRD dev (dir defaults to /data)
#   minidev-pg [N|all] [dir]                       pg/minidev.sh — BIRD Mini-Dev on PostgreSQL (needs PG_ADMIN_URL)
#   minidev-mysql [N|all] [dir]                    mysql/minidev.sh — BIRD Mini-Dev on MySQL (needs MYSQL_ADMIN_URL)
#   minidev-sqlite [N|all] [dir]                   sqlite/minidev.sh — BIRD Mini-Dev on SQLite
#   minidev-matrix [N|all] [root]                  minidev/matrix.sh — every model × every edition, and the table
#   <questions.json> <databases_dir> [out_dir]     ./run.sh  — a full run on the given files
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
if [ "${1:-}" = "demo" ]; then
  shift
  exec "$HERE/demo.sh" "${1:-20}" "${2:-/data}"
fi
case "${1:-}" in
  minidev-pg) shift; exec "$HERE/pg/minidev.sh" "${1:-all}" "${2:-/data/minidev-pg}" "${@:3}" ;;
  minidev-mysql) shift; exec "$HERE/mysql/minidev.sh" "${1:-all}" "${2:-/data/minidev-mysql}" "${@:3}" ;;
  minidev-sqlite) shift; exec "$HERE/sqlite/minidev.sh" "${1:-all}" "${2:-/data/minidev-sqlite}" "${@:3}" ;;
  minidev-matrix) shift; exec "$HERE/minidev/matrix.sh" "${1:-all}" "${2:-/data/minidev-matrix}" ;;
  *) ;;
esac
exec "$HERE/run.sh" "$@"
