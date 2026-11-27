# EKOS on BIRD — text-to-SQL submission

This repository runs [EKOS](https://github.com/alexeyban/EKOS) on a BIRD question file and writes
predictions in BIRD's format. It is the code for a **BIRD-Test** submission, following the BIRD-Test
Submission Guidelines, track 3/4: an API model with a pipeline around it.

| | |
|---|---|
| Method | **EKOS K2**: a knowledge pack compiled by EKOS from each database, plus a tool-using agent that checks its SQL before answering |
| Model | Claude Haiku 5.5 (Anthropic), through the OpenCode Zen API |
| Evidence (Oracle Knowledge) | **used** |
| `column_meaning.json` | **not used**: descriptions come from each database's `database_description/*.csv` |
| GPU | none: CPU only |
| Dev result (BIRD New Dev 2025-11-06, 1,534 questions) | 65.84% EX (see [dev/](dev/)) |

## What it does

For each database (`prepare`, no model calls):

1. **Compiles the schema with EKOS.** The `CREATE TABLE` statements and the column descriptions
   from `database_description/*.csv` become one EKOS project. EKOS builds a ledger of tables,
   columns, keys, descriptions and foreign-key join paths. The prompt is rendered from that ledger.
2. **Profiles every column:** row counts, NULL and empty-string counts, distinct counts, three
   example values, list-valued columns, sentinel values. It also indexes distinct text values, for
   question-time value lookup.

For each question (`run`):

3. **Prompts** with the question and its evidence, the compiled schema with profiles, and the
   database values the question mentions.
4. **Lets the agent use tools.** The model may call read-only tools: search the schema, describe a
   table, find a join path, find stored values, run a read-only `SELECT` (first 20 rows), check its
   own SQL.
5. **Checks every submitted SQL without gold.** The checks:
   - static lint: unknown names, `=` on list columns, values not in the column, integer division,
     NULL ordering, date formats;
   - probes: empty or NULL results, value spellings, rows repeated by joins, ties at the top.

   Findings go back to the model while turns remain.
6. **Shows the first clean answer's result once**, asking whether it answers the question as asked.
   Up to 6 model replies per question.
7. **Records the last SQL submitted** as the prediction.

No gold SQL is read at any point. A question whose `SQL` is empty, as in `test.json`, is
predicted and not scored.

## Running it

### Docker (recommended)

```bash
docker build -t ekos-bird .
docker run --rm -e OPENCODE_API_KEY \
  -v /path/to/test.json:/in/test.json:ro \
  -v /path/to/test_databases:/in/test_databases:ro \
  -v "$PWD/output":/out \
  ekos-bird /in/test.json /in/test_databases /out
```

### Without Docker (Linux x86_64)

```bash
./install-ekos.sh                      # EKOS 1.3.0 into ./ekos-bin, checksum verified; nothing outside this directory
PREPARE_ONLY=1 ./run.sh /path/to/test.json /path/to/test_databases ./output   # optional: read the databases, no model call, no key
export OPENCODE_API_KEY=...            # an OpenCode Zen key (or use the Anthropic cell below)
./run.sh /path/to/test.json /path/to/test_databases ./output
```

`install-ekos.sh` is an installer for this run only: one program in `./ekos-bin/`, no `sudo`, no
`PATH` change, no service. The offline bundle on the
[releases page](https://github.com/alexeyban/ekos-text2sql-bird/releases) holds this repository
and the EKOS archive, so the installer downloads nothing.

**[REPRODUCE.md](REPRODUCE.md) is the step-by-step guide**: requirements, the input check, the
run, resuming, reading the spend, and repeating the dev result.

### With a direct Anthropic key

`cells/k2-anthropic.toml` is the same method through Anthropic's API instead of OpenCode Zen:

```bash
docker run --rm -e ANTHROPIC_API_KEY -e CELL=cells/k2-anthropic.toml \
  -v /path/to/test.json:/in/test.json:ro -v /path/to/test_databases:/in/test_databases:ro \
  -v "$PWD/output":/out ekos-bird /in/test.json /in/test_databases /out
```

### Output

| File | What |
|---|---|
| `output/predict.json` | **The predictions**: `{"<question_id>": "<SQL>\t----- bird -----\t<db_id>", …}` in question order, the format of BIRD's evaluation scripts |
| `output/predict_*.metadata.json` | Method, model, settings, configuration hashes |
| `output/reports/*.json` | The run report: per question, the SQL, tokens, model calls, tools used and findings |
| `output/logs/run-*.log` | The complete console log of each invocation |
| `output/work/` | The EKOS projects, profiles, value indexes, model-answer cache and usage log (`work/bench/bird-submission/data/llm/llm-usage.jsonl`: one line per model call, with tokens and cost) |

### If it stops

Run the same command again. It **resumes**: every answered question is in
`output/reports/*.partial.jsonl`, and those questions are not asked again. Model answers already
received are also served from the local cache. Nothing needs to start over.

## Resources and cost (from the dev run)

| | Dev (1,534 questions) | Test estimate (1,789 questions) |
|---|---|---|
| Prompt (input) tokens | 23,832,439 | ≈ 27.8M |
| Output tokens | 1,752,472 | ≈ 2.04M |
| Model calls | 3,409 | ≈ 3,976 |
| Cost (Claude Haiku 5.5 at $0.10 / $0.50 per million tokens) | $3.24 | ≈ $3.78 |
| Wall time (one machine, questions in sequence) | 3.0 h | ≈ 3.5 h |
| `prepare` (all databases) | 4 min | longer for the giant databases; each profile query is capped at 60 s |

`cells/k2.toml` caps the spend at **$10** (`budget-usd`). The run stops cleanly at the cap and says
so; nothing beyond it is spent.

## Data handling

- **One network destination: the model API** (`opencode.ai`, OpenCode Zen, in front of
  Anthropic's Claude Haiku 5.5). The model sees what any API-based entry's model sees: the
  schema, column profiles and sample values, the question with its evidence, and the results of
  its own read-only queries (at most 20 rows each).
- **Nothing else is sent anywhere:** no telemetry, and no upload of a database or a file.
- **The databases are opened read-only.** Every query the agent runs is checked to be a single
  `SELECT` before it is executed.
- **The EKOS binary is a public, checksummed release** built from
  [github.com/alexeyban/EKOS](https://github.com/alexeyban/EKOS) (MIT). Its source is open, as is
  this repository.

## Reproducing the dev result

The dev run uses EKOS's own benchmark suite: it downloads BIRD's dev set, checks it against pinned
SHA-256 sums, and scores locally with a scorer whose verdicts match BIRD's official evaluator.

```bash
git clone https://github.com/alexeyban/EKOS && cd EKOS
ekos eval bench prepare --suite bird-dev
ekos eval bench run --suite bird-dev --cell zen-haiku/k2-dev --split all --allow-metered
```

[dev/](dev/) holds the predictions (`predict_dev.json`), their metadata and the results summary
([dev/RESULTS.md](dev/RESULTS.md)).

## Disclosure

EKOS's agent design was tuned on BIRD **Mini-Dev**, whose questions were derived from BIRD dev, so
the dev score is optimistic. The test score is the measure.

## License

MIT. BIRD data is not included and is not redistributed here.
