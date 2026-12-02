#!/usr/bin/env bash
# Download one edition of BIRD Mini-Dev into a directory, checked against pinned SHA-256s:
#
#   ./fetch-minidev.sh <sqlite|mysql|postgresql> [dir]        default dir ./minidev-<edition>
#
# Writes:
#   <dir>/minidev.zip                  BIRD's Mini-Dev package (3.5 GB). Its MySQL and PostgreSQL
#                                      dumps are what mysql/ and pg/load-minidev.sh restore
#   <dir>/mini_dev_<edition>.jsonl     the 500 questions with that engine's gold SQL, release
#                                      "Mini-Dev 1024", from BIRD's Hugging Face dataset at a
#                                      pinned revision
#   <dir>/databases/<db>/database_description/*.csv   the column descriptions, and for the SQLite
#                                      edition <db>/<db>.sqlite (nothing else is unpacked: the
#                                      archive's question and gold files stay in it)
# BIRD's data is CC BY-SA 4.0 and is not part of this repository. Needs curl, unzip, sha256sum.
set -euo pipefail
EDITION=${1:?edition: sqlite, mysql or postgresql}
DIR=${2:-./minidev-$EDITION}
REV=5b256b5a9c17478f06ed6912612e9a14d17065c8
case "$EDITION" in
  sqlite) Q_SHA=926af2a0d1b47e5d0d15a7aa8a34d4721007f4550a881555b6a89496b54a2606 ;;
  mysql) Q_SHA=4012f6afbcbe12733e64ac563192ff80d87a2664d55f41fe55a3bc71e15cfdc6 ;;
  postgresql) Q_SHA=ff8b561724d8e643bc906434e9e612cc43a782a385764f1c288ffe82c73cbc2c ;;
  *) echo "unknown edition $EDITION (sqlite, mysql or postgresql)" >&2; exit 2 ;;
esac
Q_FILE="mini_dev_${EDITION}.jsonl"
Q_URL="https://huggingface.co/datasets/birdsql/bird_mini_dev/resolve/$REV/data/$Q_FILE"
D_URL="https://bird-bench.oss-cn-beijing.aliyuncs.com/minidev.zip"
D_SHA="cc48ba16838204e4e214512030cb572eeb5f7bcdd999bae4b9b6ff12ec13b92f"

mkdir -p "$DIR"
if [ ! -f "$DIR/$Q_FILE" ]; then
  echo "== questions ($Q_FILE)"
  curl -fsSL --retry 3 -o "$DIR/.questions.part" "$Q_URL"
  echo "$Q_SHA  $DIR/.questions.part" | sha256sum -c -
  mv "$DIR/.questions.part" "$DIR/$Q_FILE"
fi
if [ ! -f "$DIR/minidev.zip" ]; then
  echo "== Mini-Dev package (minidev.zip, 3.5 GB)"
  curl -fSL --retry 3 -o "$DIR/.minidev.part" "$D_URL"
  echo "$D_SHA  $DIR/.minidev.part" | sha256sum -c -
  mv "$DIR/.minidev.part" "$DIR/minidev.zip"
fi
want='minidev/MINIDEV/dev_databases/*/database_description/*.csv'
marker=database_description
if [ "$EDITION" = sqlite ]; then marker=sqlite; fi
if [ ! -f "$DIR/databases/.unpacked-$marker" ]; then
  echo "== databases (column descriptions$( [ "$EDITION" = sqlite ] && echo ' and SQLite files'))"
  TMP=$(mktemp -d "$DIR/.unzip.XXXXXX")
  trap 'rm -rf "$TMP"' EXIT
  if [ "$EDITION" = sqlite ]; then
    unzip -q -o "$DIR/minidev.zip" "$want" 'minidev/MINIDEV/dev_databases/*/*.sqlite' -d "$TMP"
  else
    unzip -q -o "$DIR/minidev.zip" "$want" -d "$TMP"
  fi
  rm -rf "$DIR/databases"
  mv "$TMP/minidev/MINIDEV/dev_databases" "$DIR/databases"
  touch "$DIR/databases/.unpacked-$marker"
fi
echo "== done: $DIR ($(find "$DIR/databases" -mindepth 1 -maxdepth 1 -type d | wc -l) databases)"
