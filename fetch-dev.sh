#!/usr/bin/env bash
# Download BIRD's public dev set into a directory, checked against pinned SHA-256 sums:
#
#   ./fetch-dev.sh [dir]        default ./bird-dev
#
# Writes <dir>/dev.json (the cleaned "New Dev" questions of 2025-11-06, 1,534 questions, from
# BIRD's Hugging Face dataset at a pinned revision) and <dir>/databases/<db>/ (the 11 dev
# databases with their database_description/*.csv, from BIRD's dev.zip). About 330 MB to
# download and 1.4 GB on disk. BIRD's data is CC BY-SA 4.0 and is not part of this repository.
# Needs curl, unzip and sha256sum.
set -euo pipefail
DIR=${1:-./bird-dev}
Q_URL="https://huggingface.co/datasets/birdsql/bird_sql_dev_20251106/resolve/3c11fb193e5439b338e23677fa0aae11e8b85db9/data/dev_20251106-00000-of-00001.json"
Q_SHA="ffd8018378ddb1a8794753e0a31cfc81862ff7318a5184c22f3dc4ce03a03feb"
D_URL="https://bird-bench.oss-cn-beijing.aliyuncs.com/dev.zip"
D_SHA="cdd6d19faeb45a23970b98d3ef6c40a87987c95459c2cf12076897a60cf5a630"

mkdir -p "$DIR"
if [ -f "$DIR/dev.json" ] && [ -d "$DIR/databases" ]; then
  echo "BIRD dev is already in $DIR"
  exit 0
fi
TMP=$(mktemp -d "$DIR/.fetch.XXXXXX")
trap 'rm -rf "$TMP"' EXIT

echo "== questions (dev_20251106.json)"
curl -fsSL --retry 3 -o "$TMP/dev.json" "$Q_URL"
echo "$Q_SHA  $TMP/dev.json" | sha256sum -c -

echo "== databases (dev.zip, 330 MB)"
curl -fsSL --retry 3 -o "$TMP/dev.zip" "$D_URL"
echo "$D_SHA  $TMP/dev.zip" | sha256sum -c -

# dev.zip holds the databases in a zip of its own. Only the database files and their column
# descriptions are extracted: the archive's own question and gold files are never unpacked.
unzip -q -o "$TMP/dev.zip" 'dev_20240627/dev_databases.zip' -d "$TMP"
unzip -q -o "$TMP/dev_20240627/dev_databases.zip" 'dev_databases/*/*.sqlite' \
  'dev_databases/*/database_description/*.csv' -d "$TMP"
rm -rf "$DIR/databases"
mv "$TMP/dev_databases" "$DIR/databases"
mv "$TMP/dev.json" "$DIR/dev.json"
echo "== done: $DIR/dev.json and $(ls "$DIR/databases" | wc -l) databases in $DIR/databases"
