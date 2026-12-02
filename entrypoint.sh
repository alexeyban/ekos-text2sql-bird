#!/usr/bin/env bash
# The image's entry point:
#   demo [N] [dir]                                 ./demo.sh — the quick scored run on BIRD dev (dir defaults to /data)
#   minidev-pg [N|all] [dir]                       pg/minidev.sh — BIRD Mini-Dev on PostgreSQL (needs PG_ADMIN_URL)
#   <questions.json> <databases_dir> [out_dir]     ./run.sh  — a full run on the given files
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
if [ "${1:-}" = "demo" ]; then
  shift
  exec "$HERE/demo.sh" "${1:-20}" "${2:-/data}"
fi
if [ "${1:-}" = "minidev-pg" ]; then
  shift
  exec "$HERE/pg/minidev.sh" "${1:-all}" "${2:-/data/minidev-pg}"
fi
exec "$HERE/run.sh" "$@"
