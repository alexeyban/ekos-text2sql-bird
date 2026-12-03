# EKOS on BIRD — text-to-SQL with a compiled schema and a small model

This repository runs [EKOS](https://github.com/alexeyban/EKOS) on a BIRD question file and writes
predictions in BIRD's format. It is the code of a **BIRD-Test** submission, and a package anyone
can use to repeat the result: one Docker image, one command.

| | |
|---|---|
| **Test result** | **70.15% EX on the BIRD test set** (1,789 questions), evaluated by BIRD's team on 2026-12-01. Soft-F1 71.79, R-VES 62.00 |
| Dev result | 66.23% EX on BIRD dev (New Dev 2025-11-06, all 1,534 questions; 95% CI 63.89–68.64), scored locally |
| Mini-Dev, Claude Sonnet 5.5 | 88.3% EX over BIRD Mini-Dev 1024's three editions (SQLite 92.2, MySQL 84.8, PostgreSQL 88.0; 1,500 questions), scored locally; [details](#bird-mini-dev-results-sqlite-mysql-and-postgresql) |
| Method | **EKOS K2**: EKOS compiles each database into a described, profiled schema; a model writes the SQL; EKOS checks the SQL against the schema and the data, and the model corrects it |
| Model | Claude Haiku 5.5 (Anthropic), through an API. One candidate per question |
| Training | none: no fine-tuning and no few-shot examples |
| Evidence (Oracle Knowledge) | **used** |
| `column_meaning.json` | **not used**: descriptions come from each database's `database_description/*.csv` |
| Hardware | CPU only, no GPU |
| Cost | **$9.36 for the whole test set** ($0.0052 per question); $3.20 for the dev set ($0.0021 and 15,243 input tokens per question) |

Contents: [Try it](#try-it-in-ten-minutes) · [Results](#results) ·
[Test result](#bird-test-set-evaluated-by-birds-team) ·
[Mini-Dev results](#bird-mini-dev-results-sqlite-mysql-and-postgresql) ·
[Compared with the leaderboard](#compared-with-the-bird-leaderboard) ·
[How the SQL is generated](#how-the-sql-is-generated) · [Test method](#test-method) ·
[Tokens and cost](#tokens-and-cost) · [Running the test set](#running-the-test-set) ·
[Data handling](#data-handling) · [Disclosure](#disclosure)

## Try it in ten minutes

You need Docker and a model key: an [OpenCode Zen](https://opencode.ai) key in `OPENCODE_API_KEY`,
or an Anthropic key (see [below](#with-a-direct-anthropic-key)).

```bash
docker run --rm -e OPENCODE_API_KEY -v "$PWD/demo":/data ghcr.io/alexeyban/ekos-text2sql-bird demo 20
```

That uses the published image (154 MB). To build it yourself from this repository instead:

```bash
git clone https://github.com/alexeyban/ekos-text2sql-bird && cd ekos-text2sql-bird
docker build -t ekos-bird .
docker run --rm -e OPENCODE_API_KEY -v "$PWD/demo":/data ekos-bird demo 20
```

The `demo 20` command:

1. downloads BIRD's public dev set into `./demo/bird-dev`, once (330 MB, checked against pinned
   SHA-256 sums);
2. compiles and profiles the 11 databases with EKOS, once (about 4 minutes, no model call);
3. answers a fixed sample of 20 questions, spread over the databases, and scores them against
   the gold SQL (about 2 minutes and **$0.04**).

It ends with the score, the tokens and the cost:

```
n = 20 of 20 planned
EX         55.00%   95% CI [35.00, 75.00]
…
Calls 49 (0 from the LLM cache) · billed tokens 336473 in / 25135 out
== done: /data/output-20/predict.json
```

A sample of 20 has a wide confidence interval, as the output shows; it demonstrates the method,
it does not measure it. Give a larger number for a tighter figure (`demo 200`: about $0.40 and
25 minutes), or `demo all` for the whole dev set (about $3.20 and 3 hours).

To see steps 1 and 2 without a key and at no cost:

```bash
docker run --rm -e PREPARE_ONLY=1 -v "$PWD/demo":/data ekos-bird demo
```

Without Docker, on Linux x86_64: `./install-ekos.sh && ./demo.sh 20`.

## Results

BIRD dev, the cleaned "New Dev" release of 2025-11-06, all 1,534 questions, with evidence.

| | Run 2 (2026-11-27, through this package) | Run 1 (2026-11-05) |
|---|---|---|
| **EX** | **66.23%** (95% CI 63.89–68.64) | **65.84%** (95% CI 63.56–68.25) |
| Soft-F1 | 73.06% | 72.09% |
| R-VES | 61.02 | 60.67 |
| simple (n=860) | 76.6% | 75.8% |
| moderate (n=443) | 60.7% | 61.4% |
| challenging (n=231) | 38.1% | 37.2% |
| Correct answers | 1,016 | 1,010 |
| Predictions | [dev/run-2026-11-27/](dev/run-2026-11-27/) | [dev/](dev/) |

The two runs use the same method, prompt and EKOS release. They differ by 0.39 points because a
model's answers are not fully repeatable between calls; the difference is well inside either
confidence interval. Run 2 is the one made exactly as BIRD's team would run the test set:
`install-ekos.sh`, the prepare-only step, then `run.sh`, in one pass.

By database (run 2):

| Database | Questions | EX | | Database | Questions | EX |
|---|---|---|---|---|---|---|
| superhero | 129 | 81.4% | | formula_1 | 174 | 66.1% |
| codebase_community | 186 | 80.1% | | toxicology | 145 | 63.4% |
| european_football_2 | 129 | 79.1% | | thrombosis_prediction | 163 | 52.8% |
| debit_card_specializing | 64 | 78.1% | | california_schools | 89 | 43.8% |
| student_club | 158 | 77.8% | | financial | 106 | 24.5% |
| card_games | 191 | 67.5% | | | | |

Where the 518 wrong answers went (run 2): 222 return the wrong values, 172 the wrong columns,
121 the wrong rows, and 3 could not be scored because the gold SQL ran past the 30-second limit.
99.8% of the predicted queries executed. `financial` is the weak spot: 24.5%.

### BIRD test set, evaluated by BIRD's team

The submission was run by BIRD's team on the hidden test set, 1,789 questions, and scored with
their own evaluator. EKOS K2 with Claude Haiku 5.5, the same package and cell as the dev runs
(`cells/k2.toml`), was evaluated on 2026-12-01.

| BIRD test (1,789 questions) | simple (949) | moderate (555) | challenging (285) | **total** |
|---|---|---|---|---|
| **EX** | 76.82 | 66.49 | 55.09 | **70.15** |
| Soft-F1 | 77.88 | 68.24 | 58.42 | 71.79 |
| R-VES | 69.13 | 57.43 | 47.18 | 62.00 |

The test score is 3.9 points above the dev score (66.23%). EKOS was tuned on BIRD Mini-Dev, which
is drawn from dev, and no test data was seen, so the test figure is the measure of the method.

## BIRD Mini-Dev results: SQLite, MySQL and PostgreSQL

BIRD Mini-Dev 1024 asks the same 500 questions in three editions, each with its own engine and
gold SQL. EKOS K2 with Claude Sonnet 5.5 answered all 500 in each edition on 2026-12-02 (EKOS
1.8.3, `cells/k2-sonnet-anthropic.toml`). Every figure below is read from the run reports in
[minidev/results/](minidev/results/). The Haiku and Opus rows have not been run.

| Model | SQLite | MySQL | PostgreSQL | Overall |
|---|---|---|---|---|
| EKOS + Claude Haiku 5.5 | — | — | — | — |
| **EKOS + Claude Sonnet 5.5** | **92.2** | **84.8** | **88.0** | **88.3** |
| EKOS + Claude Opus 5.5 | — | — | — | — |

EX, %. Overall is correct answers over all three editions: 1,325 of 1,500.

| Edition | EX | Correct | 95% CI (Wilson) | Soft-F1 | R-VES | challenging (460) | moderate (32) | simple (8) | Cost |
|---|---|---|---|---|---|---|---|---|---|
| SQLite | 92.2 | 461 of 500 | 89.5–94.2 | 91.38 | 85.42 | 92.4 | 90.6 | 87.5 | $10.10 |
| MySQL | 84.8 | 424 of 500 | 81.4–87.7 | 83.14 | 79.30 | 85.0 | 81.2 | 87.5 | $10.59 |
| PostgreSQL | 88.0 | 440 of 500 | 84.9–90.6 | 86.42 | 83.67 | 87.8 | 90.6 | 87.5 | $10.09 |

- **Cost: $30.78 for all 1,500 questions ($0.021 a question).**
  - 91.6% of the input was read from Anthropic's prompt cache (EKOS RFC 0273): the schema is
    shared by every question on a database.
  - Without the cache, the same run would have cost about $89.
- **Every predicted query executed.** One MySQL question (486) could not be scored: its gold query
  runs past the official 30-second limit, so it counts as wrong.
- **Mini-Dev was used to tune EKOS, on its SQLite questions.** None of these is a held-out figure,
  and the SQLite one is the most optimistic. The BIRD test result above is the measure.
- **Not comparable with the dev or test results above.** Mini-Dev 1024 is 92% "challenging";
  BIRD dev is 56% "simple". The model is also Sonnet 5.5, not Haiku 5.5.
- **The engines differ more than the noise.** MySQL loses the most, mostly to wrong values (64,
  against 30 on SQLite).

Full results, predictions, per-question reports and code links:
[minidev/results/](minidev/results/). To repeat: `docker compose -f docker-compose.minidev.yml run
--rm -e MODELS=sonnet bird minidev-matrix all` ([REPRODUCE.md](REPRODUCE.md), section H). An
earlier 20-question PostgreSQL sample, made before prompt caching:
[minidev/postgresql-sonnet-20/](minidev/postgresql-sonnet-20/).

## Compared with the BIRD leaderboard

The numbers below are copied from the [BIRD leaderboard](https://bird-bench.github.io/) as it
stood on 2026-11-27. EKOS's test figure was computed by BIRD's team on 2026-12-01; its dev figure
was scored locally.

**Entries the leaderboard marks "New Dev"**, the same dev release EKOS was run on:

| Entry | Dev EX | Test EX |
|---|---|---|
| flash-sqlite-4b (Qwen3.5-4B) | 71.41 | 75.68 |
| Claude Opus 4.6 (Baseline) | 68.77 | 70.15 |
| flash-sqlite (Qwen3.5-2B) | 67.49 | 73.73 |
| Claude 4.5 Sonnet (Baseline) | 67.34 | 66.85 |
| **EKOS K2 + Claude Haiku 5.5 (this repository)** | **66.23** | **70.15** |
| Qwen3-Coder-480B-A35B (Baseline) | 66.17 | 68.14 |
| GLM-4.7 (Baseline) | 63.82 | 62.94 |
| DeepSeek-R1 (Baseline) | 61.67 | 60.93 |
| Kimi-K2-Thinking (Baseline) | 60.63 | 59.87 |

**Other entries, for scale.** The leaderboard does not mark these "New Dev", so their dev
figures may be on the earlier dev release and are not a like-for-like comparison:

| Entry | Dev EX | Test EX |
|---|---|---|
| Human performance (data engineers and database students) | — | 92.96 |
| AskData (AT&T), first place | 78.49 | 83.40 |
| CHASE-SQL + Gemini (Google Cloud) | 74.90 | 76.02 |
| XiYan-SQL (Alibaba Cloud) | 73.34 | 75.63 |
| Distillery + GPT-4o | 67.21 | 71.83 |
| E-SQL + GPT-4o | 65.58 | 66.29 |
| MAC-SQL + GPT-4 | 57.56 | 59.59 |
| DAIL-SQL + GPT-4 | 54.76 | 57.41 |

How to read this:

- **EKOS is in the middle of the table, not at the top.** The leading systems score about 13
  points higher on test (AskData 83.40).
- **On test, EKOS with Claude Haiku 5.5 equals the leaderboard's Claude Opus 4.6 baseline**
  (70.15 against 70.15).
  - It is 3.3 points above the Claude Sonnet 4.5 baseline (66.85) and 2.0 above the
    Qwen3-Coder 480B baseline (68.14).
  - It is below the two flash-sqlite entries (73.73 and 75.68).
- **What EKOS shows is what a compiled, checked schema adds to a small model.** Haiku 5.5 is the
  small model of its family, with one candidate per question and no training.
- **The same model without EKOS scores far lower.** On BIRD Mini-Dev (302 hold-out questions),
  Claude Haiku 5.5 with BIRD's baseline prompt over the raw `CREATE TABLE` text scored 53.3%;
  with the EKOS schema and the checks described below it scored 76.2% (+22.9 points, 95% CI
  +16.9 to +28.8, p < 0.001). That measurement is in
  [EKOS RFC 0242](https://github.com/alexeyban/EKOS/blob/main/ekos/docs/rfcs/0242-text-to-sql-agent.md).
  Mini-Dev was used for tuning; see [Disclosure](#disclosure).
- **Cost is part of the result.** A test question cost $0.0052 ($9.36 for 1,789), a dev
  question $0.0021. The leaderboard does not list cost, so no comparison is made here.

### The same method on a larger model: Claude Sonnet 5.5

To see how much of the result is the model, the same method was run with Claude Sonnet 5.5
(`cells/k2-sonnet.toml`: only the model differs) on a fixed sample of 300 dev questions,
spread over all 11 databases (`SAMPLE=300`). The table compares both models on exactly those
300 questions; the Haiku figures are taken from the full run above. Predictions and details:
[dev/sonnet-300/](dev/sonnet-300/).

| On the same 300 dev questions | EX | Cost per question | Input tokens per question |
|---|---|---|---|
| EKOS K2 + Claude Sonnet 5.5 | **74.3%** (223 correct; 95% CI 69.7–79.3) | $0.048 | 20,176 |
| EKOS K2 + Claude Haiku 5.5 | 66.0% (198 correct) | $0.0021 | 15,255 |

| Difficulty | Questions | Sonnet 5.5 | Haiku 5.5 |
|---|---|---|---|
| simple | 162 | 80.2% | 75.3% |
| moderate | 95 | 71.6% | 58.9% |
| challenging | 43 | 58.1% | 46.5% |

- Sonnet answered 30 questions right that Haiku had wrong, and 5 the other way: +8.3 points
  (exact McNemar test, p < 0.001). Sonnet was at least as good on every database.
- Sonnet cost 23 times more per question: $14.52 for 300 questions (6,052,788 input and
  243,022 output tokens, 864 model calls).
- The run was made in two parts: it stopped at 223 questions when the API balance ran out and
  was resumed for the other 77. No question was asked twice.
- This is a 300-question sample, not a dev-set score, and its confidence interval is ten
  points wide. It must not be read beside the leaderboard rows above, which are on all 1,534
  questions. Haiku's 66.0% on this sample against 66.23% on the full set suggests the sample
  is not an easy one.

## How the SQL is generated

There are two phases. The first reads the databases and calls no model. The second answers the
questions.

```
   per database, once, no model                      per question
 ┌──────────────────────────────┐   ┌────────────────────────────────────────────────┐
 │ CREATE TABLE + description   │   │ question + evidence                            │
 │ CSVs ──► EKOS compiles a     │   │   + compiled schema with profiles              │
 │ ledger: tables, columns,     ├──►│   + stored values the question names           │
 │ keys, meanings, join paths   │   │        │                                       │
 │                              │   │        ▼                                       │
 │ the data ──► column profiles │   │  model writes SQL ──► EKOS checks it           │
 │ and a value index            │   │        ▲                 │ findings            │
 └──────────────────────────────┘   │        └─────────────────┘                     │
                                    │  clean SQL ──► its result is shown once ──►    │
                                    │  model confirms or corrects ──► prediction     │
                                    └────────────────────────────────────────────────┘
```

### Phase 1: prepare (per database, no model call)

1. **EKOS compiles the schema.** The `CREATE TABLE` statements of the SQLite file and the column
   descriptions from `database_description/*.csv` are written as one SQL file (DDL plus
   `COMMENT ON` statements) and compiled by EKOS. The result is an EKOS ledger: every table and
   column as an object with its type, keys and description, and every foreign key as a join
   path.
2. **Every column is profiled from the data.** For each column: the row count, the NULL count,
   the empty-string count, the distinct count and three example values. Two things are detected:
   - *list columns*, such as `"Artifact,Creature"`, which must be matched with `LIKE`;
   - *sentinel values*, such as `0` or `-1` standing for "unknown" in a numeric column.

   Each profile query is capped at 60 seconds, so a very large table never blocks the run.
3. **Distinct text values are indexed** for every column with few enough distinct values. The
   index is used at question time to find the values a question names.

Profiles and the value index are kept beside the ledger, not in it. No question, evidence or
gold SQL is read in this phase; a leakage scan checks the ledgers for them and must come back
clean.

### Phase 2: answer (per question)

4. **The prompt is assembled.** It is BIRD's published baseline prompt with five instructions
   on columns, row grain, value spelling and computation form. It holds:
   - the question and its evidence;
   - the **whole compiled schema** of the database. Nothing is pruned, so a needed table is
     never missing. It is rendered from the ledger in this shape (made-up names):

     ```sql
     -- One row per order line
     -- 51234 rows
     CREATE TABLE "order_line" (
         "order_id" INTEGER, -- the order this line belongs to | 12011 distinct; e.g. '17', '18', '22'
         "line_no" INTEGER, -- 9 distinct; e.g. '1', '2', '3'
         "status" TEXT, -- A = active, C = cancelled | 214 null; 2 distinct; e.g. 'A', 'C'
         "tags" TEXT, -- 31 distinct; comma-separated list: match one element with LIKE '%x%'; e.g. 'gift,fragile'
         PRIMARY KEY ("order_id", "line_no")
     );

     -- Join paths (foreign keys):
     --   order_line.order_id = orders.id
     ```
   - **the stored values the question names**, found in the value index, with the columns that
     hold them:

     ```sql
     -- Values in the database that the question mentions:
     --   'Chinese Simplified' in "set_translations"."language"
     ```
   - the list of tools (step 5) and the reply limit.
5. **The model answers, or looks things up first.** It may reply with tool calls in place of an
   answer. All tools are read-only:

   | Tool | What it returns |
   |---|---|
   | `search_schema` | tables and columns whose names, comments or example values mention the words |
   | `describe_table` | every column of a table with its type, keys, counts and examples |
   | `join_path` | the foreign-key joins that connect two tables |
   | `find_values` | stored values containing a text, and the columns that hold them |
   | `run_sql` | the first 20 rows of a read-only query |
   | `check_sql` | the findings of step 6 for a query, before submitting it |

   At most 4 tool calls run per reply, and a tool's output is cut at 3,000 characters.
6. **Every SQL the model submits is checked, without gold.** Two kinds of check:

   | Code | Static check against the compiled schema |
   |---|---|
   | `L001` | unknown table or column; the nearest names are suggested |
   | `L003` | `=` or `IN` on a list column |
   | `L004` | a string compared with `=` to a column that does not hold that value; close spellings are offered |
   | `L005` | `/` between two integers, which SQLite truncates |
   | `L006` | `AVG`, `MIN` or `SUM` over a column with a frequent sentinel value |
   | `L007` | `ORDER BY x LIMIT n` on a nullable `x`, where NULLs sort first |
   | `L008` | a date compared with a text column whose dates have another format |

   | Code | Probe: the query is run, read-only |
   |---|---|
   | `E000` | the query fails or runs out of time |
   | `P001` | it returns no rows |
   | `P002` | it returns a single NULL |
   | `P003` | a compared value matches no row exactly, but matches case-insensitively or as a substring |
   | `P004` | a join repeats rows under an aggregate: `COUNT(*)` differs from the count of distinct keys |
   | `P005` | `ORDER BY … LIMIT 1` has a tie at the top |

   Findings are sent back with the first rows of the result, and the model corrects the query
   or repeats it if it is right as it stands.
7. **The first clean answer is verified once.** The first 10 rows of its result are shown to
   the model with one question: does this have exactly the columns asked for, one row per thing
   asked about, and values in the form asked? The model repeats the SQL or corrects it.
8. **The last SQL submitted is the prediction.** A question gets at most 6 model replies.

Every query the model asks to run is first checked to be a single `SELECT`, and the database is
opened read-only.

### What happened in practice (run 2)

| Replies used | Questions | Share | EX | Input tokens per question |
|---|---|---|---|---|
| 2 (answer, then verify) | 1,371 | 89.4% | 66.1% | 13,710 |
| 3 | 102 | 6.6% | 67.6% | 18,557 |
| 4 | 22 | 1.4% | 45.5% | 29,384 |
| 5 | 14 | 0.9% | 71.4% | 43,924 |
| 6 (the limit) | 25 | 1.6% | 84.0% | 57,238 |

Nine questions in ten took exactly two replies: the model answered from the prompt, the checks
found nothing, and the verify step confirmed or adjusted the answer. For those questions, what
helps is what the first prompt holds (descriptions, profiles, join paths, value spellings) and
the verify step. Tools and corrections were used for the remaining tenth.

## Test method

| | |
|---|---|
| Questions | BIRD dev, release `dev_20251106.json` ("New Dev"), all 1,534 questions; no subset, no question skipped |
| Databases | the 11 dev databases from BIRD's `dev.zip`, with their `database_description/*.csv` |
| Inputs pinned | both files are checked against SHA-256 sums written in `fetch-dev.sh` |
| Evidence | given to the model with each question (the "with Oracle Knowledge" setting) |
| Gold SQL | never shown to the model or the checks; read only by the scorer, after the prediction is final |
| Candidates | one per question; no self-consistency, no voting, no second model |
| Examples | none: no few-shot examples and no retrieval of solved questions |
| Order | questions one after another on one machine; each starts a fresh conversation |
| Metric | execution accuracy (EX): the predicted and the gold SQL return the same set of rows |
| Time limit | 30 seconds per query |
| Scorer | EKOS's local BIRD scorer, written to mirror the official Python evaluator; its verdicts were compared with the official evaluator's on 704 predictions and agree |
| Confidence interval | 95%, bootstrap over questions |
| Failures | none hidden: a question with no SQL, an SQL error or an unscorable gold query counts as wrong |
| Records | every model call is logged with tokens and cost; the report keeps the SQL, tokens and reply count per question |
| Settings | the cell (`cells/k2.toml`), the prompt hash and the configuration hash are recorded with the predictions |

The official evaluator can be run on the predictions directly: `dev/run-2026-11-27/predict_dev.json`
is in the format of BIRD's `evaluation_utils.package_sqls`.

## Tokens and cost

Measured on the whole dev set (run 2), from the usage log, which has one line per model call.

| | Total | Per question |
|---|---|---|
| Model calls | 3,356 | 2.19 |
| Input (prompt) tokens | 23,382,607 | 15,243 (median 12,543; 90th percentile 26,120; largest 80,293) |
| Output tokens | 1,727,256 | 1,126 (median 935; 90th percentile 1,968) |
| Cost | **$3.20** | **$0.0021** |
| Time | 2 h 53 min | 6.5 s on average, 13.3 s at the 95th percentile |

- **Price used:** Claude Haiku 5.5 on OpenCode Zen, $0.10 per million input tokens and $0.50 per
  million output tokens. $2.34 of the cost is input and $0.86 is output.
- **Why the input is large:** the whole schema is in every call, and a question usually takes
  two calls. Input per question follows schema size: from 4,571 tokens for `toxicology` to
  31,772 for `european_football_2`.
- **No prompt caching was used**, and no answer came from the local answer cache: every token
  above was billed.
- **Prepare** costs nothing: no model is called. It took about 4 minutes for the 11 databases.

Estimate for the test set, scaled by the number of questions:

| | Dev, measured (1,534 questions) | Test, estimated (1,789 questions) |
|---|---|---|
| Input tokens | 23.4M | ≈ 27.3M |
| Output tokens | 1.73M | ≈ 2.0M |
| Model calls | 3,356 | ≈ 3,900 |
| Cost | $3.20 | ≈ $3.75 |
| Wall time | 2 h 53 min | ≈ 3.4 h |

**Measured on the test set:** the run cost **$9.36**, 2.5 times this estimate. The run stops by
itself at **$10** (`budget-usd` in `cells/k2.toml`) and says so.

## Running the test set

**[REPRODUCE.md](REPRODUCE.md) is the step-by-step guide.** In short, with Docker:

```bash
docker build -t ekos-bird .
docker run --rm -e OPENCODE_API_KEY \
  -v /path/to/test.json:/in/test.json:ro \
  -v /path/to/test_databases:/in/test_databases:ro \
  -v "$PWD/output":/out \
  ekos-bird /in/test.json /in/test_databases /out
```

Without Docker (Linux x86_64):

```bash
./install-ekos.sh                      # EKOS 1.3.0 into ./ekos-bin, checksum verified; nothing outside this directory
PREPARE_ONLY=1 ./run.sh /path/to/test.json /path/to/test_databases ./output   # optional: read the databases, no model call, no key
export OPENCODE_API_KEY=...
./run.sh /path/to/test.json /path/to/test_databases ./output
```

A question whose `SQL` is empty, as in `test.json`, is predicted and not scored.

`install-ekos.sh` is an installer for this run only: one program in `./ekos-bin/`, no `sudo`, no
`PATH` change, no service. The offline bundle on the
[releases page](https://github.com/alexeyban/ekos-text2sql-bird/releases) holds this repository
and the EKOS archive, so the installer downloads nothing.

### With a direct Anthropic key

`cells/k2-anthropic.toml` is the same method through Anthropic's API instead of OpenCode Zen:

```bash
docker run --rm -e ANTHROPIC_API_KEY -e CELL=cells/k2-anthropic.toml \
  -v /path/to/test.json:/in/test.json:ro -v /path/to/test_databases:/in/test_databases:ro \
  -v "$PWD/output":/out ekos-bird /in/test.json /in/test_databases /out
```

The demo takes the same two variables: `-e ANTHROPIC_API_KEY -e CELL=cells/k2-anthropic.toml`.

### Output

| File | What |
|---|---|
| `output/predict.json` | **The predictions**: `{"<question_id>": "<SQL>\t----- bird -----\t<db_id>", …}` in question order, the format of BIRD's evaluation scripts |
| `output/predict_*.metadata.json` | Method, model, settings, configuration hashes |
| `output/reports/*.json` | The run report: per question, the SQL, tokens and model calls |
| `output/logs/run-*.log` | The complete console log of each invocation |
| `output/work/` | The EKOS projects, profiles, value indexes, model-answer cache and usage log (`work/bench/bird-submission/data/llm/llm-usage.jsonl`: one line per model call, with tokens and cost) |

### If it stops

Run the same command again. It **resumes**: every answered question is in
`output/reports/*.partial.jsonl`, and those questions are not asked again. Model answers already
received are also served from the local cache. Nothing is paid for twice.

## Files

| File | What |
|---|---|
| `Dockerfile` | The image, also published as `ghcr.io/alexeyban/ekos-text2sql-bird` by `.github/workflows/image.yml`: Debian slim, the EKOS 1.3.0 static binary (checked against its SHA-256) and the scripts below. CPU only |
| `run.sh` | A run on given files: prepare, answer, export `predict.json` |
| `demo.sh` | The quick scored run on BIRD dev |
| `fetch-dev.sh` | Downloads BIRD dev, checked against pinned SHA-256 sums |
| `install-ekos.sh` | Puts EKOS 1.3.0 into `./ekos-bin` for a run without Docker |
| `cells/k2.toml`, `cells/k2-anthropic.toml` | The method's settings, for an OpenCode Zen key and for an Anthropic key |
| `cells/k2-sonnet.toml` | The same method on Claude Sonnet 5.5: a comparison, not the submission |
| `dev/` | The dev predictions and results of both runs |
| `dev/sonnet-300/` | The Sonnet 5.5 comparison: predictions and results on the 300-question sample |
| `minidev/results/` | BIRD Mini-Dev, all three editions × 500 questions with Sonnet 5.5: the table, predictions, per-question reports |
| `minidev/postgresql-sonnet-20/` | BIRD Mini-Dev on PostgreSQL with Sonnet 5.5: the earlier 20-question sample |
| `cells/k2-sonnet-anthropic.toml` | The same method on Claude Sonnet 5.5 through Anthropic's API (used for Mini-Dev on PostgreSQL) |
| `fetch-minidev.sh` | Downloads one BIRD Mini-Dev edition (SQLite, MySQL or PostgreSQL), checked against pinned SHA-256 sums |
| `pg/load-minidev.sh`, `pg/minidev.sh`, `docker-compose.pg.yml` | BIRD Mini-Dev on PostgreSQL: load (one schema per database, a read-only role), run; REPRODUCE.md section E |
| `mysql/load-minidev.sh`, `mysql/minidev.sh` | BIRD Mini-Dev on MySQL: load (one database per BIRD database, a SELECT-only user), run; REPRODUCE.md section F |
| `sqlite/minidev.sh` | BIRD Mini-Dev on SQLite; REPRODUCE.md section G |
| `minidev/matrix.sh`, `minidev/table.py`, `docker-compose.minidev.yml`, `cells/k2-{haiku,sonnet,opus}-anthropic.toml` | The Mini-Dev table: Haiku, Sonnet and Opus 5.5 × SQLite, MySQL and PostgreSQL, and the table built from the reports; REPRODUCE.md section H |
| `REPRODUCE.md` | The step-by-step guide |

## Data handling

- **One network destination during a run: the model API** (`opencode.ai`, OpenCode Zen, in
  front of Anthropic's Claude Haiku 5.5; or Anthropic's API with the Anthropic cell). The
  model sees what any API-based entry's model sees: the schema, column profiles and example
  values, the question with its evidence, and the results of its own read-only queries (at most
  20 rows each).
- **Nothing else is sent anywhere:** no telemetry, and no upload of a database or a file. The
  demo also downloads BIRD's public dev set, from Hugging Face and from BIRD's own storage.
- **The databases are opened read-only.** Every query the model asks to run is checked to be a
  single `SELECT` before it is executed.
- **The EKOS binary is a public, checksummed release** built from
  [github.com/alexeyban/EKOS](https://github.com/alexeyban/EKOS) (MIT). Its source is open, as is
  this repository.

## Disclosure

- EKOS's prompt, checks and agent were tuned on BIRD **Mini-Dev**, whose questions were derived
  from BIRD dev. The dev score is therefore optimistic. **The test score is the measure**, and
  no test data was seen before BIRD's team ran it.
- The test figures (70.15% EX) were computed by BIRD's team on 2026-12-01. The dev and Mini-Dev
  figures were scored locally, with EKOS's own scorer.
- The leaderboard figures were copied on 2026-11-27 and will change.

## License

MIT. BIRD's data is CC BY-SA 4.0; it is not included in this repository and is downloaded from
BIRD's own sources by `fetch-dev.sh`.
