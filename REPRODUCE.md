# Repeating the run, step by step

Two runs are described here:

- **A. The test run**: predictions for a BIRD question file whose gold SQL is not given
  (`test.json`). This is what BIRD's team runs.
- **B. The dev run**: the 65.84% result in [dev/](dev/), repeated and scored on the public dev set.

Both use the same method and the same EKOS release (1.3.0). Neither needs a GPU.

## What you need

| | |
|---|---|
| Machine | Linux x86_64, or any machine with Docker |
| Disk | The databases, plus about 10% of their size for profiles and value indexes |
| Network | One destination during the run: the model API. The installer also downloads one file from GitHub, unless you use the offline bundle |
| Model key | An OpenCode Zen key (`OPENCODE_API_KEY`) or an Anthropic key (`ANTHROPIC_API_KEY`) with access to Claude Haiku 5.5 |
| Budget | About $4 for the test set. The run stops at $10 |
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

This uses EKOS's own benchmark suite, which downloads BIRD's dev set, checks every file against a
pinned SHA-256 and scores locally. The scorer's verdicts match BIRD's official evaluator (checked
on 704 predictions).

```bash
./install-ekos.sh
git clone --branch v1.3.0 --depth 1 https://github.com/alexeyban/EKOS && cd EKOS
export OPENCODE_API_KEY=...
../ekos-bin/ekos eval bench prepare --suite bird-dev
../ekos-bin/ekos eval bench run --suite bird-dev --cell zen-haiku/k2-dev --split all --allow-metered
```

Expected: 65.84% EX on 1,534 questions (95% CI 63.56–68.25), about $3.24 and three hours.
A repeat lands close to that figure and not always exactly on it: the model's answers are not
fully repeatable between calls. [dev/RESULTS.md](dev/RESULTS.md) has the breakdown by difficulty
and by database.

## What leaves the machine

Only requests to the model API. Each holds the question and its evidence, the schema with column
profiles and sample values, and the results of the model's own read-only queries (20 rows at
most). No database file is uploaded, and EKOS sends no telemetry. The databases are opened
read-only, and every query is checked to be a single `SELECT` before it runs.
