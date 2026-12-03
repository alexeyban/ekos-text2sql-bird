# EKOS on BIRD Mini-Dev 1024: SQLite, MySQL and PostgreSQL

Execution accuracy (EX, %) of EKOS K2 on **all 500 questions of each edition** of BIRD Mini-Dev
1024, with Claude Sonnet 5.5. The runs were made on 2026-12-02 with EKOS 1.8.3.

Every number on this page is read from the run reports in this directory. The table was written
by [`minidev/table.py`](../table.py) and nothing was entered by hand. The Haiku and Opus rows have
not been run yet; they show "—".

| Model | SQLite | MySQL | PostgreSQL | Overall |
|---|---|---|---|---|
| EKOS + Claude Haiku 5.5 | — | — | — | — |
| **EKOS + Claude Sonnet 5.5** | **92.2** | **84.8** | **88.0** | **88.3** |
| EKOS + Claude Opus 5.5 | — | — | — | — |

Overall is correct answers over all questions answered in the row's editions: 1,325 of 1,500.

## Details

| Edition | EX | Correct | 95% CI (Wilson) | Soft-F1 | R-VES | Cost (list price) | Model calls | Time |
|---|---|---|---|---|---|---|---|---|
| SQLite | 92.2 | 461 of 500 | 89.5–94.2 | 91.38 | 85.42 | $10.10 | 1,538 | 1 h 41 min |
| MySQL | 84.8 | 424 of 500 | 81.4–87.7 | 83.14 | 79.30 | $10.59 | 1,549 | 1 h 44 min |
| PostgreSQL | 88.0 | 440 of 500 | 84.9–90.6 | 86.42 | 83.67 | $10.09 | 1,522 | 1 h 34 min |
| **All three** | **88.3** | **1,325 of 1,500** | | | | **$30.78** | 4,609 | 5 h |

By difficulty (Mini-Dev 1024 is 460 "challenging", 32 "moderate" and 8 "simple" questions per
edition):

| Edition | challenging (460) | moderate (32) | simple (8) |
|---|---|---|---|
| SQLite | 92.4 | 90.6 | 87.5 |
| MySQL | 85.0 | 81.2 | 87.5 |
| PostgreSQL | 87.8 | 90.6 | 87.5 |

Wrong answers by kind:

| Edition | Wrong values | Wrong rows | Wrong columns | No SQL | Not scorable |
|---|---|---|---|---|---|
| SQLite | 30 | 7 | 1 | 1 | 0 |
| MySQL | 64 | 9 | 1 | 1 | 1 |
| PostgreSQL | 49 | 10 | 1 | 0 | 0 |

**Not scorable:** MySQL question 486, whose gold query ran past the official 30-second limit
(59 s on this machine). It counts as wrong.

All three runs used configuration `59ce88176029` and prompt `8bff895880e1`, the BIRD-Test
submission's prompt. Every predicted query executed. No run stopped at its spending cap.

## Tokens and cost

| | All three editions | Per question |
|---|---|---|
| Input tokens processed | 34,237,378 | 22,825 |
| … read from Anthropic's prompt cache | 31,350,547 (91.6%) | |
| … written to the cache | 2,868,395 | |
| … billed at the full input price | 18,436 | |
| Output tokens | 2,043,514 | 1,362 |
| Cost at Anthropic's list price | **$30.78** | **$0.021** |

Prices are Claude Sonnet 5.5 list prices per million tokens: input $2, output $10, cache read
$0.10, cache write $2.50.

**Prompt caching (EKOS 1.8.3, RFC 0273)** caches the schema part of the prompt, shared by every
question on the same database, and the conversation between a question's calls. The model reads
exactly the same text.
- Billed without the cache, the same tokens would have cost about $29.70 per edition, so about
  $89 instead of $30.78.
- Output is now two thirds of the bill.
- The 20-question sample made before caching
  ([../postgresql-sonnet-20/](../postgresql-sonnet-20/)) cost $0.057 a question, against $0.021
  here.

## How to read it

- **Mini-Dev was used to tune EKOS.**
  - EKOS's prompt, checks and agent were developed on BIRD Mini-Dev's **SQLite** questions (EKOS
    RFC 0241/0242, its "tune" split).
  - So the SQLite figure is optimistic, and the MySQL and PostgreSQL figures are the less tuned
    ones.
  - None of the three is a held-out measurement. BIRD's hidden test set is the measure: see the
    BIRD-Test submission in the [main README](../../README.md).
- **The three editions are the same questions with different gold SQL and engines.** The
  difference between them is the engine and its dialect as much as EKOS, so it is not noise to be
  averaged away. MySQL loses the most (wrong values: 64 against 30 on SQLite).
- **These are execution-accuracy figures from EKOS's own scorer.** On each engine it compares
  values as BIRD's official scorer does (sqlite3, pymysql, psycopg2). They were not scored by
  BIRD's team.
- **They are not comparable with the dev-set figures in the main README.** Mini-Dev 1024 is 92%
  "challenging"; BIRD dev is 56% "simple".

## Method

| | |
|---|---|
| Method | EKOS K2, the BIRD-Test submission's method ([`cells/k2.toml`](../../cells/k2.toml)); one candidate per question; BIRD's evidence (Oracle Knowledge) on; no fine-tuning, no few-shot examples |
| Model | Claude Sonnet 5.5 through Anthropic's API ([`cells/k2-sonnet-anthropic.toml`](../../cells/k2-sonnet-anthropic.toml)) |
| Questions | BIRD Mini-Dev 1024, Hugging Face `birdsql/bird_mini_dev` @ `5b256b5a`: `mini_dev_sqlite.jsonl`, `mini_dev_mysql.jsonl`, `mini_dev_postgresql.jsonl`, each with that engine's gold SQL |
| Data | BIRD's `minidev.zip`: the SQLite files, and the MySQL and PostgreSQL dumps loaded as published, one database or schema per BIRD database, read by a user that can only `SELECT` |
| Servers | MySQL 8.4 (`lower_case_table_names=1`), PostgreSQL 16, in Docker on one machine |
| Scoring | EX, Soft-F1, R-VES; 30-second limit per query |

## Files

| Path | What |
|---|---|
| `<edition>/sonnet-all/predict.json` | The predictions in BIRD's format, `{"<question_id>": "<SQL>\t----- bird -----\t<db_id>"}` |
| `<edition>/sonnet-all/predict.metadata.json` | Method, model, configuration and prompt hashes, ledger fingerprints |
| `<edition>/sonnet-all/reports/*.json` | Per question: the SQL, tokens, model calls, tools, findings and the score |

## Code

| What | Where |
|---|---|
| The run: every model on every edition, and this table | [`minidev/matrix.sh`](../matrix.sh), [`minidev/table.py`](../table.py), [`docker-compose.minidev.yml`](../../docker-compose.minidev.yml) |
| One edition end to end | [`sqlite/minidev.sh`](../../sqlite/minidev.sh), [`mysql/minidev.sh`](../../mysql/minidev.sh), [`pg/minidev.sh`](../../pg/minidev.sh), [`run.sh`](../../run.sh), [`fetch-minidev.sh`](../../fetch-minidev.sh) |
| Loading the dumps (one database or schema per BIRD database, a read-only user) | [`mysql/load-minidev.sh`](../../mysql/load-minidev.sh), [`pg/load-minidev.sh`](../../pg/load-minidev.sh) |
| The evaluator: execution, EX / Soft-F1 / R-VES, values compared as BIRD's scorer per engine | EKOS 1.8.3: [`sqlexec.rs`](https://github.com/alexeyban/EKOS/blob/v1.8.3/ekos/crates/evals/src/bench/sqlexec.rs), [`pgexec.rs`](https://github.com/alexeyban/EKOS/blob/v1.8.3/ekos/crates/evals/src/bench/pgexec.rs), [`myexec.rs`](https://github.com/alexeyban/EKOS/blob/v1.8.3/ekos/crates/evals/src/bench/myexec.rs), [`bird.rs`](https://github.com/alexeyban/EKOS/blob/v1.8.3/ekos/crates/evals/src/bench/bird.rs) |
| The design | EKOS RFCs [0240](https://github.com/alexeyban/EKOS/blob/v1.8.3/ekos/docs/rfcs/0240-benchmark-adapters-and-bird.md) (BIRD), [0242](https://github.com/alexeyban/EKOS/blob/v1.8.3/ekos/docs/rfcs/0242-text-to-sql-agent.md) (the agent), [0271](https://github.com/alexeyban/EKOS/blob/v1.8.3/ekos/docs/rfcs/0271-bird-on-postgresql.md) (PostgreSQL), [0272](https://github.com/alexeyban/EKOS/blob/v1.8.3/ekos/docs/rfcs/0272-bird-on-mysql.md) (MySQL), [0273](https://github.com/alexeyban/EKOS/blob/v1.8.3/ekos/docs/rfcs/0273-prompt-caching-for-text-to-sql.md) (prompt caching) |

## Repeat it

```bash
git clone https://github.com/alexeyban/ekos-text2sql-bird && cd ekos-text2sql-bird
export ANTHROPIC_API_KEY=...
docker compose -f docker-compose.minidev.yml run --rm -e MODELS=sonnet bird minidev-matrix all
```

About $31 and 5 hours, plus the first download (3.5 GB) and the two database loads (about
3 minutes). A re-run of the same command resumes; nothing already answered is paid for twice.
[REPRODUCE.md](../../REPRODUCE.md), section H.
