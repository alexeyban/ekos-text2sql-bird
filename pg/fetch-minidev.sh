#!/usr/bin/env bash
# Download BIRD Mini-Dev's PostgreSQL edition into a directory, checked against pinned SHA-256s:
#
#   pg/fetch-minidev.sh [dir]        default ./minidev-pg
#
# Writes:
#   <dir>/minidev.zip                    BIRD's Mini-Dev package (3.5 GB; its PostgreSQL dump is
#                                        what pg/load-minidev.sh restores)
#   <dir>/mini_dev_postgresql.jsonl      the 500 questions with PostgreSQL gold SQL, release
#                                        "Mini-Dev 1024", from BIRD's Hugging Face dataset at a
#                                        pinned revision
#   <dir>/databases/<db>/database_description/*.csv   the column descriptions (nothing else is
#                                        unpacked: the archive's question and gold files stay in it)
# BIRD's data is CC BY-SA 4.0 and is not part of this repository. Needs curl, unzip, sha256sum.
set -euo pipefail
DIR=${1:-./minidev-pg}
Q_URL="https://huggingface.co/datasets/birdsql/bird_mini_dev/resolve/5b256b5a9c17478f06ed6912612e9a14d17065c8/data/mini_dev_postgresql.jsonl"
Q_SHA="ff8b561724d8e643bc906434e9e612cc43a782a385764f1c288ffe82c73cbc2c"
D_URL="https://bird-bench.oss-cn-beijing.aliyuncs.com/minidev.zip"
D_SHA="cc48ba16838204e4e214512030cb572eeb5f7bcdd999bae4b9b6ff12ec13b92f"

mkdir -p "$DIR"
if [ ! -f "$DIR/mini_dev_postgresql.jsonl" ]; then
  echo "== questions (mini_dev_postgresql.jsonl)"
  curl -fsSL --retry 3 -o "$DIR/.questions.part" "$Q_URL"
  echo "$Q_SHA  $DIR/.questions.part" | sha256sum -c -
  mv "$DIR/.questions.part" "$DIR/mini_dev_postgresql.jsonl"
fi
if [ ! -f "$DIR/minidev.zip" ]; then
  echo "== Mini-Dev package (minidev.zip, 3.5 GB)"
  curl -fSL --retry 3 -o "$DIR/.minidev.part" "$D_URL"
  echo "$D_SHA  $DIR/.minidev.part" | sha256sum -c -
  mv "$DIR/.minidev.part" "$DIR/minidev.zip"
fi
if [ ! -d "$DIR/databases" ]; then
  echo "== column descriptions"
  TMP=$(mktemp -d "$DIR/.unzip.XXXXXX")
  trap 'rm -rf "$TMP"' EXIT
  unzip -q -o "$DIR/minidev.zip" 'minidev/MINIDEV/dev_databases/*/database_description/*.csv' -d "$TMP"
  mv "$TMP/minidev/MINIDEV/dev_databases" "$DIR/databases"
fi
echo "== done: $DIR ($(ls "$DIR/databases" | wc -l) databases)"
