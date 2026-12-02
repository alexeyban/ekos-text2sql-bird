#!/usr/bin/env bash
# BIRD Mini-Dev on PostgreSQL: load the published dump into a PostgreSQL server, one schema per
# BIRD database, and create the read-only role EKOS connects as.
#
#   pg/load-minidev.sh <minidev.zip> <admin_url> [reader_password]
#
#   minidev.zip      BIRD's Mini-Dev package (https://bird-bench.oss-cn-beijing.aliyuncs.com/minidev.zip);
#                    its MINIDEV_postgresql/BIRD_dev.sql is restored as published
#   admin_url        a superuser connection, e.g. postgresql://postgres:secret@localhost:5432/postgres
#   reader_password  the password of the role bird_reader (default: bird_reader)
#
# What it does, in order:
#   1. creates the database `bird` (it refuses to touch one that already has tables, unless
#      BIRD_PG_RELOAD=1, which drops and recreates it);
#   2. restores the dump as published: all 75 tables land in `public`;
#   3. moves each table into a schema named after its BIRD database. Which database a table
#      belongs to is read from the package itself: dev_databases/<db_id>/database_description/
#      <table>.csv (one file per table, 75 files for 75 tables). Queries name tables without a
#      schema, so with search_path set to the db_id the gold SQL runs unchanged, and a question
#      sees only its own database's tables;
#   4. creates bird_reader: LOGIN, SELECT on those schemas, nothing else (no CREATE, no TEMP);
#   5. ANALYZE.
#
# Needs: psql and unzip. Nothing is downloaded.
set -euo pipefail

if [ $# -lt 2 ]; then
  sed -n '2,24p' "$0"
  exit 2
fi
ZIP=$1
ADMIN_URL=$2
READER_PASSWORD=${3:-bird_reader}
DUMP=minidev/MINIDEV_postgresql/BIRD_dev.sql
DESC_RE='^minidev/MINIDEV/dev_databases/([^/]+)/database_description/([^/.][^/]*)\.csv$'

[ -f "$ZIP" ] || { echo "no archive $ZIP" >&2; exit 2; }
command -v psql >/dev/null || { echo "psql not found" >&2; exit 2; }
command -v unzip >/dev/null || { echo "unzip not found" >&2; exit 2; }

# The same server, database `bird`.
BIRD_URL=$(printf '%s' "$ADMIN_URL" | sed -E 's#^(postgres(ql)?://[^/]+)/[^?]*#\1/bird#')
if [[ "$BIRD_URL" != */bird* ]]; then
  echo "cannot derive the bird database URL from $ADMIN_URL (expected postgresql://…/<db>)" >&2
  exit 2
fi
psql_admin() { psql "$ADMIN_URL" -v ON_ERROR_STOP=1 -qAt "$@"; }
psql_bird() { psql "$BIRD_URL" -v ON_ERROR_STOP=1 -qAt "$@"; }

exists=$(psql_admin -c "SELECT 1 FROM pg_database WHERE datname = 'bird'")
if [ "$exists" = "1" ]; then
  tables=$(psql_bird -c "SELECT count(*) FROM pg_tables WHERE schemaname NOT IN ('pg_catalog','information_schema')")
  if [ "$tables" != "0" ] && [ -z "${BIRD_PG_RELOAD:-}" ]; then
    echo "database bird already holds $tables tables; set BIRD_PG_RELOAD=1 to drop and reload it" >&2
    exit 3
  fi
  psql_admin -c "DROP DATABASE bird"
fi
psql_admin -c "CREATE DATABASE bird ENCODING 'UTF8' TEMPLATE template0"
# The dump names its owner; a role without login stands in for it.
psql_admin -c "DO \$\$BEGIN IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'xiaolongli') THEN CREATE ROLE xiaolongli NOLOGIN; END IF; END\$\$"

echo "== restoring $DUMP (about 1 GB; a few minutes)"
start=$(date +%s)
unzip -p "$ZIP" "$DUMP" | psql_bird >/dev/null
echo "   restored in $(( $(date +%s) - start ))s"

echo "== one schema per BIRD database"
mapping=$(unzip -Z1 "$ZIP" | sed -nE "s#${DESC_RE}#\1 \2#p")
[ -n "$mapping" ] || { echo "no database_description files in $ZIP" >&2; exit 4; }
sql="BEGIN;"
for db in $(printf '%s\n' "$mapping" | awk '{print $1}' | sort -u); do
  sql+="CREATE SCHEMA \"$db\";"
done
while read -r db table; do
  t=$(printf '%s' "$table" | tr '[:upper:]' '[:lower:]')
  sql+="ALTER TABLE public.\"$t\" SET SCHEMA \"$db\";"
done <<< "$mapping"
sql+="COMMIT;"
psql_bird -c "$sql"
left=$(psql_bird -c "SELECT string_agg(tablename, ', ') FROM pg_tables WHERE schemaname = 'public'")
if [ -n "$left" ]; then
  echo "tables with no BIRD database: $left" >&2
  exit 4
fi

echo "== role bird_reader (SELECT only)"
schemas=$(printf '%s\n' "$mapping" | awk '{print "\""$1"\""}' | sort -u | paste -sd, -)
psql_admin -v pw="$READER_PASSWORD" <<'SQL'
SELECT format('CREATE ROLE bird_reader LOGIN PASSWORD %L', :'pw')
WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'bird_reader') \gexec
SELECT format('ALTER ROLE bird_reader LOGIN PASSWORD %L NOSUPERUSER NOCREATEDB NOCREATEROLE', :'pw') \gexec
SQL
psql_bird -c "REVOKE ALL ON DATABASE bird FROM PUBLIC;
  GRANT CONNECT ON DATABASE bird TO bird_reader;
  REVOKE CREATE ON SCHEMA public FROM PUBLIC;
  GRANT USAGE ON SCHEMA $schemas TO bird_reader;
  GRANT SELECT ON ALL TABLES IN SCHEMA $schemas TO bird_reader;
  ALTER ROLE bird_reader SET default_transaction_read_only = on;"

echo "== ANALYZE"
psql_bird -c "ANALYZE"
count=$(psql_bird -c "SELECT count(*) FROM pg_tables WHERE schemaname NOT IN ('pg_catalog','information_schema')")
echo "== done: $count tables in $(printf '%s\n' "$mapping" | awk '{print $1}' | sort -u | wc -l) schemas of database bird"
echo "   EKOS connects as: postgresql://bird_reader:<password>@<host>:<port>/bird"
