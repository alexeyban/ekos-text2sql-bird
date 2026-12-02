# EKOS K2 + Claude Sonnet 5.5 on BIRD Mini-Dev (PostgreSQL), 20-question sample, 2026-12-02

The first scored run of BIRD Mini-Dev's PostgreSQL edition through this package (EKOS RFC 0271).

**This is a 20-question smoke test, not a Mini-Dev score.** Its confidence interval is 30 points
wide. The full run over all 500 questions has not been made yet.

| | |
|---|---|
| Suite | BIRD Mini-Dev 1024, PostgreSQL edition (`mini_dev_postgresql.jsonl`, Hugging Face revision `5b256b5a`) |
| Questions | the fixed sample `SAMPLE=20` picks, spread over 9 of the 11 databases |
| Database | PostgreSQL 16, BIRD's own dump loaded by `pg/load-minidev.sh`: one schema per database, read by the SELECT-only role `bird_reader` |
| Method | K2, the submission's method (`cells/k2.toml`); only the model and route differ (`cells/k2-sonnet-anthropic.toml`) |
| Model | Claude Sonnet 5.5 through Anthropic's API; one candidate per question |
| Evidence (Oracle Knowledge) | used |
| EKOS | 1.8.1 (`docker-compose.pg.yml`, image `ekos-bird-pg`) |

## Result

| | |
|---|---|
| **EX** | **85.00%** (17 of 20; 95% CI 70.00–100.00) |
| Soft-F1 | 88.65% (95% CI 75.63–98.96) |
| R-VES | 79.74 |
| challenging (n=17) | 82.4% |
| moderate (n=1) / simple (n=2) | 100% / 100% |
| Executed / grounded in the schema | 100% / 100% |

By database (correct of n):

| Database | Correct | | Database | Correct |
|---|---|---|---|---|
| california_schools | 2 of 3 | | formula_1 | 3 of 3 |
| card_games | 3 of 3 | | student_club | 1 of 1 |
| codebase_community | 1 of 1 | | superhero | 2 of 2 |
| european_football_2 | 2 of 2 | | toxicology | 2 of 3 |
| financial | 1 of 2 | | | |

The three wrong answers are all "challenging" and all ran:

| Question | Database | Outcome | Replies |
|---|---|---|---|
| 40 | california_schools | wrong values | 5 |
| 226 | financial | wrong values | 3 |
| 483 | toxicology | wrong rows | 2 |

## Tokens, cost, time

| | Total | Per question |
|---|---|---|
| Model calls | 58 | 2.9 |
| Input tokens | 443,751 | 22,188 |
| Output tokens | 24,304 | 1,215 |
| Cost at Anthropic's list price ($2 / $10 per million) | **$1.13** | $0.057 |
| Time | 4 min 11 s | 11.7 s on average, 24.2 s at the 95th percentile |

Six questions took two replies (the answer, then the verify step), eleven took three, two took
four and one took five. The model made 19 tool calls in all. No answer came from the cache.

**Scaled to all 500 questions**, the cost would be about **$28**. The cell's cap is $30, so a full
run would end close to it. 460 of the 500 questions are "challenging", the kind that used more
replies here. Raise `budget-usd` in the cell for headroom.

## How to read it

- **It is a sample of 20.** The interval runs from 70% to 100%. Nothing here supports a claim
  about Mini-Dev as a whole.
- **It is not comparable with the dev figures in the README.** The question mix differs:
  - Mini-Dev 1024's PostgreSQL edition is 92% "challenging";
  - BIRD dev is 56% "simple".
  - The engine and the gold SQL differ too.
- **What it shows is that the PostgreSQL path works with a real model:**
  - every predicted query ran on PostgreSQL;
  - every one named only tables the schema showed;
  - the scoring compares values as BIRD's own PostgreSQL scorer (psycopg2) does.

## Files

| File | What |
|---|---|
| `predict.json` | The predictions in BIRD's format, `{"<question_id>": "<SQL>\t----- bird -----\t<db_id>"}` |
| `predict.metadata.json` | Method, model, configuration and prompt hashes, ledger fingerprints |
| `report.json` | Per question: the SQL, tokens, replies, tools, findings and the score |

Configuration hash `5072af3c3354`; prompt hash `8bff895880e1` (the submission's prompt). Scored
locally with EKOS's scorer.

## Code

| What | Where |
|---|---|
| The run (download, load, answer, score) | [`pg/minidev.sh`](../../pg/minidev.sh) → [`run.sh`](../../run.sh); in Docker [`docker-compose.pg.yml`](../../docker-compose.pg.yml) |
| Loading BIRD's PostgreSQL dump (one schema per database, a SELECT-only role) | [`pg/load-minidev.sh`](../../pg/load-minidev.sh) |
| The cell (method and model) | [`cells/k2-sonnet-anthropic.toml`](../../cells/k2-sonnet-anthropic.toml). This sample ran before prompt caching was added to the cell (configuration hash `5072af3c3354`) |
| The evaluator: execution on PostgreSQL, EX / Soft-F1 / R-VES, values compared as BIRD's psycopg2 scorer compares them | EKOS 1.8.1, [`crates/evals/src/bench/pgexec.rs`](https://github.com/alexeyban/EKOS/blob/v1.8.1/ekos/crates/evals/src/bench/pgexec.rs), [`sqlexec.rs`](https://github.com/alexeyban/EKOS/blob/v1.8.1/ekos/crates/evals/src/bench/sqlexec.rs), [`bird.rs`](https://github.com/alexeyban/EKOS/blob/v1.8.1/ekos/crates/evals/src/bench/bird.rs) |
| The design | [EKOS RFC 0271](https://github.com/alexeyban/EKOS/blob/v1.8.1/ekos/docs/rfcs/0271-bird-on-postgresql.md) |

## Repeat it

```bash
export ANTHROPIC_API_KEY=...
docker compose -f docker-compose.pg.yml run --rm bird minidev-pg 20
```

`SAMPLE=20` always picks the same 20 questions. About $1.10 and 5 minutes, plus the first download
(3.5 GB) and load (about 30 seconds).
