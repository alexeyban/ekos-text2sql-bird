# Repeating the run, step by step

Eight runs are described here:

- **A. The test run**: predictions for a BIRD question file whose gold SQL is not given
  (`test.json`). This is what BIRD's team runs.
- **B. The dev run**: the results in [dev/](dev/) (66.23% and 65.84% EX), repeated and scored on
  the public dev set.
- **C. The quick demo**: a scored sample of the dev set in a few minutes, for about $0.04.
- **D. The Sonnet 5.5 comparison**: the same method on a larger model, on 300 dev questions.
- **E. BIRD Mini-Dev on PostgreSQL**: the same method on BIRD's PostgreSQL edition, with Claude
  Sonnet 5.5 through Anthropic's API.
- **F. BIRD Mini-Dev on MySQL**: the same on the MySQL edition.
- **G. BIRD Mini-Dev on SQLite**: the same on the SQLite edition, no server.
- **H. The Mini-Dev table**: Claude Haiku, Sonnet and Opus 5.5 on all three editions, with the
  table built from the reports.

A to D use the same EKOS release (1.3.0). E needs EKOS 1.8.1 or later (EKOS RFC 0271:
PostgreSQL in `ekos eval bench`). `docker-compose.pg.yml` builds an image `ekos-bird-pg` with
1.8.1, checked against its SHA-256; without Docker, give `EKOS_BIN` a 1.8.1 binary. None needs a
GPU.

## What you need

| | |
|---|---|
| Machine | Linux x86_64, or any machine with Docker |
| Disk | The databases, plus about 10% of their size for profiles and value indexes |
| Network | One destination during the run: the model API. The installer also downloads one file from GitHub, unless you use the offline bundle |
| Model key | An OpenCode Zen key (`OPENCODE_API_KEY`) or an Anthropic key (`ANTHROPIC_API_KEY`) with access to Claude Haiku 5.5 |
| Budget | About $3.75 for the test set. The run stops at $10 |
| Time | About 3.5 hours for 1,789 questions, one after another |

## A. The test run

### 1. Get the code

```bash
git clone https://github.com/alexeyban/ekos-text2sql-bird && cd ekos-text2sql-bird
```

Or unpack the offline bundle (`ekos-bird-submission-1.3.0.zip`, attached to the repository's
release): it holds this repository and the EKOS archive in `vendor/`, so the next step downloads
nothing.

### 2. Install EKOS for this run

```bash
./install-ekos.sh
```

This puts one program, `ekos` 1.3.0, into `./ekos-bin/`, after checking it against a SHA-256
written in the script. It changes nothing outside this directory: no `sudo`, no `PATH`, no
service. `rm -rf ekos-bin` removes it.

With Docker, skip this step: `docker build -t ekos-bird .` does the same inside the image.

### 3. Check the inputs, without calling the model

```bash
PREPARE_ONLY=1 ./run.sh /path/to/test.json /path/to/test_databases ./output
```

This compiles and profiles every database and then stops. It needs no key and costs nothing.
Expect one line per database, ending with:

```
Prepared <N> databases for bird-submission; leakage scan clean (…)
== PREPARE_ONLY: the databases are compiled and profiled; no model was called.
```

The expected layout is BIRD's own: `<databases>/<db_id>/<db_id>.sqlite` and
`<databases>/<db_id>/database_description/*.csv`. A database without description files still
works; its columns then have no descriptions. Each profile query is capped at 60 seconds, so a
very large table is profiled in part and never blocks the run.

### 4. Answer the questions

```bash
export OPENCODE_API_KEY=...          # or: export ANTHROPIC_API_KEY=... CELL=cells/k2-anthropic.toml
./run.sh /path/to/test.json /path/to/test_databases ./output
```

Step 3's work is reused. Progress is printed per question and copied to `output/logs/`.

With Docker:

```bash
docker run --rm -e OPENCODE_API_KEY \
  -v /path/to/test.json:/in/test.json:ro \
  -v /path/to/test_databases:/in/test_databases:ro \
  -v "$PWD/output":/out \
  ekos-bird /in/test.json /in/test_databases /out
```

### 5. If it stops

Run the same command again. Answered questions are kept in `output/reports/*.partial.jsonl` and
are not asked again; model answers already received are served from a local cache. Nothing is paid
for twice.

If it stops with a message about the budget, the $10 cap in `cells/k2.toml` (`budget-usd`) was
reached. Raise it there and run the same command again.

### 6. Collect the result

| File | What |
|---|---|
| `output/predict.json` | The predictions, in the format of BIRD's evaluation scripts: `{"<question_id>": "<SQL>\t----- bird -----\t<db_id>"}` |
| `output/predict_*.metadata.json` | Method, model, settings, configuration hashes |
| `output/reports/*.json` | Per question: the SQL, tokens, model calls, tools used |
| `output/logs/run-*.log` | The console log of every invocation |
| `output/work/bench/bird-submission/data/llm/llm-usage.jsonl` | One line per model call, with tokens and cost |

To read the spend:

```bash
python3 - <<'PY'
import json
rows = [json.loads(l) for l in open("output/work/bench/bird-submission/data/llm/llm-usage.jsonl")]
print(len(rows), "calls,", sum(r["input_tokens"] for r in rows), "input tokens,",
      sum(r["output_tokens"] for r in rows), "output tokens, $%.2f" % sum(r["cost_usd"] for r in rows))
PY
```

The report in `output/reports/*.json` has the same totals already summed.

### 7. Check that it is the same method as the dev run

The cell that produced the dev result is in the EKOS repository at tag `v1.3.0`. Compare it with
the one used here:

```bash
diff cells/k2.toml <(curl -fsSL https://raw.githubusercontent.com/alexeyban/EKOS/v1.3.0/evals/bench/bird-dev/configs/zen-haiku/k2-dev.toml)
```

The only differences are the comment lines, the cell's `name` and `description`, and the spending
cap (`budget-usd`: 6 for the dev run, 10 here). Every setting that affects a prediction is the
same. The run's own settings and hashes are recorded in `output/predict_*.metadata.json`.

## B. The dev run, scored

The dev set is run through the same `run.sh` as the test set. Because dev questions carry their
gold SQL, the run also scores itself.

```bash
./install-ekos.sh
./fetch-dev.sh ./bird-dev            # BIRD dev (New Dev 2025-11-06), 330 MB, checked against pinned SHA-256 sums
export OPENCODE_API_KEY=...
./run.sh ./bird-dev/dev.json ./bird-dev/databases ./output-dev
```

Or in one command, with or without Docker:

```bash
./demo.sh all
docker run --rm -e OPENCODE_API_KEY -v "$PWD/demo":/data ekos-bird demo all
```

Expected: about 66% EX on 1,534 questions, about $3.20 and three hours. The two runs made so far
scored **66.23%** (95% CI 63.89–68.64; [dev/run-2026-11-27/](dev/run-2026-11-27/), made exactly
this way) and **65.84%** (95% CI 63.56–68.25; [dev/](dev/)). A repeat lands close to these
figures and not exactly on them: the model's answers are not fully repeatable between calls.

The scorer is EKOS's own; its verdicts match BIRD's official evaluator (checked on 704
predictions). To score with the official evaluator instead, give it `output-dev/predict.json`,
which is in its format.

The first run was made from the EKOS repository's own benchmark suite, which gives the same
method another entry point:

```bash
git clone --branch v1.3.0 --depth 1 https://github.com/alexeyban/EKOS && cd EKOS
../ekos-bin/ekos eval bench prepare --suite bird-dev
../ekos-bin/ekos eval bench run --suite bird-dev --cell zen-haiku/k2-dev --split all --allow-metered
```

## C. The quick demo

```bash
docker build -t ekos-bird .
docker run --rm -e OPENCODE_API_KEY -v "$PWD/demo":/data ekos-bird demo 20
```

Without Docker: `./install-ekos.sh && ./demo.sh 20`. Without building: use the published image
`ghcr.io/alexeyban/ekos-text2sql-bird` in place of `ekos-bird`.

It downloads BIRD dev into `./demo/bird-dev` (once), prepares the 11 databases (once, about 4
minutes, no model call), then answers and scores a fixed sample of 20 questions spread over the
databases: about 2 minutes and $0.04. The sample is chosen by a hash of the question ids, so the
same number always gives the same questions.

| Command | Questions | Cost | Time after the first prepare |
|---|---|---|---|
| `demo 20` | 20 | about $0.04 | about 2 minutes |
| `demo 200` | 200 | about $0.40 | about 25 minutes |
| `demo all` | 1,534 | about $3.20 | about 3 hours |
| `PREPARE_ONLY=1` with `demo` | none | nothing, no key needed | download and prepare only |

A small sample has a wide confidence interval, which the output prints beside the score. Each
sample size keeps its own output directory (`demo/output-20`, `demo/output-200`, …), so runs do
not mix. Files written by the container belong to root; add `-u "$(id -u):$(id -g)" -e HOME=/tmp`
to the `docker run` command to own them yourself.

## D. The Sonnet 5.5 comparison

The comparison in the README runs the same method on Claude Sonnet 5.5, on a fixed sample of 300
dev questions:

```bash
./fetch-dev.sh ./bird-dev
CELL=cells/k2-sonnet.toml SAMPLE=300 ./run.sh ./bird-dev/dev.json ./bird-dev/databases ./output-sonnet
```

Expected: about 74% EX on 300 questions, about $15 and 40 minutes
([dev/sonnet-300/](dev/sonnet-300/): 74.33%, 95% CI 69.67–79.33). The cell stops by itself at
$20. `SAMPLE=300` always picks the same 300 questions, so the result can be compared with the
Haiku answers to the same questions.

## E. BIRD Mini-Dev on PostgreSQL

BIRD Mini-Dev 1024 has a PostgreSQL edition:

- 500 questions with PostgreSQL gold SQL;
- a `pg_dump` of the 11 databases inside BIRD's `minidev.zip`.

This run answers the questions with the K2 method on Claude Sonnet 5.5
(`cells/k2-sonnet-anthropic.toml`) and scores them against the gold SQL. The scoring compares
values as BIRD's own PostgreSQL scorer does (psycopg2).

With Docker, the server included:

```bash
export ANTHROPIC_API_KEY=...
docker compose -f docker-compose.pg.yml run --rm bird minidev-pg 20    # a scored sample
docker compose -f docker-compose.pg.yml run --rm bird minidev-pg all   # all 500 questions
```

Against your own PostgreSQL server (Linux, `psql` installed, an EKOS 1.8.1 binary):

```bash
export EKOS_BIN=/path/to/ekos-1.8.1/ekos
export PG_ADMIN_URL=postgresql://postgres:<password>@localhost:5432/postgres
PREPARE_ONLY=1 pg/minidev.sh all ./minidev-pg       # download, load, compile: no model call
export ANTHROPIC_API_KEY=...
pg/minidev.sh all ./minidev-pg
```

What happens:

1. `fetch-minidev.sh postgresql` downloads the question file and `minidev.zip` (3.5 GB) and checks them
   against pinned SHA-256s. It unpacks only the column descriptions.
2. `pg/load-minidev.sh` (about 30 seconds) does three things:
   - restores the dump into a database `bird`;
   - moves each table into a schema named after its BIRD database;
   - creates `bird_reader`, a role that can only `SELECT`.

   The administrator URL is used for this step only.
3. `run.sh` with `PG_URL` set connects as `bird_reader` and runs each question in its own
   database's schema. EKOS refuses to run as a role that can write.

The run stops by itself at $30. Mini-Dev's questions are mostly "challenging" (460 of 500), so the
result is not comparable with the dev-set figures. The 20-question sample cost $1.13
([minidev/postgresql-sonnet-20/](minidev/postgresql-sonnet-20/): 85.0% EX). At that rate all 500
questions cost about $28, so raise `budget-usd` in the cell if you want headroom. The run resumes after an interruption like any
other run (section A.5).

## F. BIRD Mini-Dev on MySQL

The same 500 questions with MySQL gold SQL, on a MySQL 8.4 server (EKOS RFC 0272, from EKOS
1.8.2). With Docker, `docker-compose.minidev.yml` (section H) starts the server and runs it:
`docker compose -f docker-compose.minidev.yml run --rm bird minidev-mysql 20`. Without Docker:

```bash
export MYSQL_ADMIN_URL=mysql://root:<password>@localhost:3306
PREPARE_ONLY=1 mysql/minidev.sh all ./minidev-mysql       # download, load, compile: no model call
export ANTHROPIC_API_KEY=...
mysql/minidev.sh all ./minidev-mysql
```

- **The server** must have been created with `--lower-case-table-names=1`. The dump names tables in
  mixed case, and BIRD's gold SQL was written where table names are case-insensitive. The loader
  refuses a server without it.
- **The loader** (`mysql/load-minidev.sh`, about 2 minutes) restores the dump, moves each table
  into a database named after its BIRD database, and creates `bird_reader` with `SELECT` only.
- **The run** connects as `bird_reader`, in `utf8mb4`, as BIRD's own MySQL scorer (pymysql) does.
- **One gold query cannot be scored.** Question 486's gold query took 59 seconds on our machine,
  past the 30-second limit, so the question counts as wrong for every system.

## G. BIRD Mini-Dev on SQLite

No server: the package's `.sqlite` files are opened read-only.

```bash
export ANTHROPIC_API_KEY=...
sqlite/minidev.sh 20 ./minidev-sqlite        # a scored sample; `all` for the 500 questions
```

`fetch-minidev.sh <sqlite|mysql|postgresql> <dir>` is the download step of all three runs.

## H. The Mini-Dev table: three models × three editions

One command runs EKOS K2 with Claude Haiku 5.5, Sonnet 5.5 and Opus 5.5 on SQLite, MySQL and
PostgreSQL. It writes the table `Model | SQLite | MySQL | PostgreSQL | Overall` from the run
reports.

```bash
export ANTHROPIC_API_KEY=...
PREPARE_ONLY=1 docker compose -f docker-compose.minidev.yml run --rm bird minidev-matrix 100   # no model call
docker compose -f docker-compose.minidev.yml run --rm bird minidev-matrix 100   # 100 questions per cell
docker compose -f docker-compose.minidev.yml run --rm bird minidev-matrix all   # all 500 per cell
```

Choose a subset with `-e MODELS="haiku sonnet" -e EDITIONS="mysql"`. Without Docker:
`minidev/matrix.sh 100 ./minidev-matrix`, with `PG_ADMIN_URL` and `MYSQL_ADMIN_URL` set.

| | |
|---|---|
| Cells | `cells/k2-haiku-anthropic.toml`, `cells/k2-sonnet-anthropic.toml`, `cells/k2-opus-anthropic.toml`: the submission's method; only the model differs. Prompt caching on (EKOS RFC 0273) |
| Questions | the same fixed sample of N in every cell (or all 500), so the cells compare question for question |
| Resume | run the same command again: each cell continues from its checkpoint and nothing answered is paid for twice |
| Caps | per cell: Haiku $8, Sonnet $30, Opus $70; a cell that stops at its cap is marked ‡ in the table |
| Table | `demo/minidev-matrix/results/README.md`, built by `minidev/table.py` from the reports only; a cell with no report is "—" |
| Overall | correct answers over every question answered in the row's three editions |

Estimated cost before prompt caching, from the measured runs:

| Model | Per question | 100 per edition × 3 | 500 per edition × 3 |
|---|---|---|---|
| Haiku 5.5 | ~$0.003 | ~$1 | ~$5 |
| Sonnet 5.5 | ~$0.057 | ~$17 | ~$85 |
| Opus 5.5 | ~$0.11 | ~$34 | ~$170 |

Measured with prompt caching: Sonnet 5.5 on all 500 questions of all three editions cost $30.78
($0.021 a question, about a third of the estimate above). See
[minidev/results/](minidev/results/).

## What leaves the machine

Only requests to the model API. Each holds the question and its evidence, the schema with column
profiles and sample values, and the results of the model's own read-only queries (20 rows at
most). No database file is uploaded, and EKOS sends no telemetry. The databases are opened
read-only, and every query is checked to be a single `SELECT` before it runs.
