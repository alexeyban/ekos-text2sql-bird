#!/usr/bin/env bash
# A quick, scored demonstration on BIRD's public dev set:
#
#   ./demo.sh [N] [dir]         defaults: 20 questions, ./demo
#
# 1. downloads BIRD dev into <dir>/bird-dev, once (./fetch-dev.sh; 330 MB);
# 2. compiles and profiles the 11 databases (no model call; about 4 minutes, once);
# 3. answers a fixed sample of N questions, spread over the databases, and scores them against
#    the gold SQL. About $0.002 and 7 seconds per question: 20 questions cost about $0.04.
#
# N=all runs the whole dev set (1,534 questions, about $3.20 and 3 hours).
# Needs the model key, as run.sh does: OPENCODE_API_KEY, or ANTHROPIC_API_KEY with
# CELL=cells/k2-anthropic.toml. With PREPARE_ONLY=1 it stops after step 2 and needs no key.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
N=${1:-20}
DIR=${2:-./demo}
"$HERE/fetch-dev.sh" "$DIR/bird-dev"
if [ "$N" = "all" ]; then
  exec "$HERE/run.sh" "$DIR/bird-dev/dev.json" "$DIR/bird-dev/databases" "$DIR/output-all"
fi
SAMPLE=$N exec "$HERE/run.sh" "$DIR/bird-dev/dev.json" "$DIR/bird-dev/databases" "$DIR/output-$N"
