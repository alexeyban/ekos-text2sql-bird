#!/usr/bin/env bash
# BIRD Mini-Dev on MySQL: load the published dump into a MySQL 8 server, one database per BIRD
# database, and create the read-only user EKOS connects as.
#
#   mysql/load-minidev.sh <minidev.zip> [reader_password]
#
#   minidev.zip      BIRD's Mini-Dev package; its MINIDEV_mysql/BIRD_dev.sql is restored as published
#   reader_password  the password of the user bird_reader (default: bird_reader)
#
# The server is reached with the standard client variables: MYSQL_HOST, MYSQL_TCP_PORT and the
# administrator's MYSQL_USER / MYSQL_PWD (default user root).
#
# The server must run with lower_case_table_names=1. The dump names tables in mixed case
# (`Patient`, `lapTimes`), and BIRD's own setup ran on macOS, where names are case-insensitive.
# On Linux, MySQL compares table names case-sensitively unless the server was initialised with
# that setting, and gold SQL that writes `patient` would then fail.
#
# What it does, in order:
#   1. restores the dump into a database `bird` (it refuses one that already has tables, unless
#      BIRD_MYSQL_RELOAD=1, which drops it and every BIRD database first);
#   2. moves each table into a database named after its BIRD database. The mapping comes from the
#      package: dev_databases/<db_id>/database_description/<table>.csv. Queries name no database,
#      so a session whose current database is the db_id runs the gold SQL unchanged;
#   3. creates bird_reader@'%' with SELECT on those databases and nothing else.
#
# Needs: mysql (MySQL's or MariaDB's client) and unzip. Nothing is downloaded.
set -euo pipefail

if [ $# -lt 1 ]; then
  sed -n '2,26p' "$0"
  exit 2
fi
ZIP=$1
READER_PASSWORD=${2:-bird_reader}
DUMP=minidev/MINIDEV_mysql/BIRD_dev.sql
DESC_RE='^minidev/MINIDEV/dev_databases/([^/]+)/database_description/([^/.][^/]*)\.csv$'

[ -f "$ZIP" ] || { echo "no archive $ZIP" >&2; exit 2; }
command -v mysql >/dev/null || { echo "mysql (the client) not found" >&2; exit 2; }
command -v unzip >/dev/null || { echo "unzip not found" >&2; exit 2; }
export MYSQL_USER=${MYSQL_USER:-root}
my() { mysql -u"$MYSQL_USER" --batch --skip-column-names "$@"; }

lctn=$(my -e "SELECT @@lower_case_table_names")
if [ "$lctn" = "0" ]; then
  echo "the server compares table names case-sensitively (lower_case_table_names=0);" \
       "start it with --lower-case-table-names=1 (it can only be set when the data directory is created)" >&2
  exit 2
fi

mapping=$(unzip -Z1 "$ZIP" | sed -nE "s#${DESC_RE}#\1 \2#p")
[ -n "$mapping" ] || { echo "no database_description files in $ZIP" >&2; exit 4; }
dbs=$(printf '%s\n' "$mapping" | awk '{print $1}' | sort -u)

tables=$(my -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'bird'")
if [ "$tables" != "0" ] && [ -z "${BIRD_MYSQL_RELOAD:-}" ]; then
  echo "database bird already holds $tables tables; set BIRD_MYSQL_RELOAD=1 to drop and reload it" >&2
  exit 3
fi
drop="DROP DATABASE IF EXISTS bird;"
for db in $dbs; do drop+="DROP DATABASE IF EXISTS \`$db\`;"; done
my -e "$drop CREATE DATABASE bird CHARACTER SET utf8mb4"

echo "== restoring $DUMP (about 1 GB; a few minutes)"
start=$(date +%s)
unzip -p "$ZIP" "$DUMP" | my bird
echo "   restored in $(( $(date +%s) - start ))s"

echo "== one database per BIRD database"
sql="SET FOREIGN_KEY_CHECKS = 0;"
for db in $dbs; do sql+="CREATE DATABASE \`$db\` CHARACTER SET utf8mb4;"; done
while read -r db table; do
  t=$(printf '%s' "$table" | tr '[:upper:]' '[:lower:]')
  sql+="RENAME TABLE bird.\`$t\` TO \`$db\`.\`$t\`;"
done <<< "$mapping"
my -e "$sql"
left=$(my -e "SELECT GROUP_CONCAT(table_name) FROM information_schema.tables WHERE table_schema = 'bird'")
if [ -n "$left" ] && [ "$left" != "NULL" ]; then
  echo "tables with no BIRD database: $left" >&2
  exit 4
fi
my -e "DROP DATABASE bird"

echo "== user bird_reader (SELECT only)"
pw=${READER_PASSWORD//\'/\'\'}
grants="DROP USER IF EXISTS 'bird_reader'@'%'; CREATE USER 'bird_reader'@'%' IDENTIFIED BY '$pw';"
for db in $dbs; do grants+="GRANT SELECT ON \`$db\`.* TO 'bird_reader'@'%';"; done
my -e "$grants"

count=$(my -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema IN ($(printf "'%s'," $dbs | sed 's/,$//'))")
echo "== done: $count tables in $(printf '%s\n' "$dbs" | wc -l) databases"
echo "   EKOS connects as: mysql://bird_reader:<password>@<host>:<port>"
