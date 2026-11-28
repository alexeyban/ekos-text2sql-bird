# EKOS K2 + Claude Sonnet 5.5 on a 300-question sample of BIRD dev, 2026-11-28

A comparison run, not the submission. The method is the submission's (`cells/k2.toml`); only the
model differs (`cells/k2-sonnet.toml`). The 300 questions are the fixed sample `SAMPLE=300`
picks from BIRD dev (New Dev 2025-11-06), spread over all 11 databases.

| | Sonnet 5.5 | Haiku 5.5, same 300 questions |
|---|---|---|
| **EX** | **74.33%** (223 correct; 95% CI 69.67–79.33) | 66.00% (198 correct) |
| simple (n=162) | 80.2% | 75.3% |
| moderate (n=95) | 71.6% | 58.9% |
| challenging (n=43) | 58.1% | 46.5% |
| Model calls | 864 (2.88 per question) | 666 (2.22 per question) |
| Input tokens | 6,052,788 (20,176 per question) | 4,576,610 (15,255 per question) |
| Output tokens | 243,022 (810 per question) | 327,087 (1,090 per question) |
| Cost at list price | $14.52 ($0.048 per question) | $0.62 ($0.0021 per question) |

The Haiku column is taken from the full run in [../run-2026-11-27/](../run-2026-11-27/),
restricted to these 300 questions.

Paired on the same questions: Sonnet right and Haiku wrong on 30, Haiku right and Sonnet wrong
on 5; +8.33 points, exact McNemar test p < 0.001.

Correct answers by database (Sonnet / Haiku of n): california_schools 9 / 7 of 16 · card_games
21 / 19 of 32 · codebase_community 36 / 34 of 47 · debit_card_specializing 10 / 10 of 12 ·
european_football_2 21 / 20 of 26 · financial 9 / 7 of 13 · formula_1 24 / 21 of 34 ·
student_club 25 / 20 of 31 · superhero 25 / 24 of 28 · thrombosis_prediction 24 / 19 of 35 ·
toxicology 19 / 17 of 26

Sonnet outcomes: correct 223 · wrong_values 41 · wrong_rows 20 · wrong_columns 15 · unscored 1.
Soft-F1 77.25%; R-VES 69.18; the SQL was grounded in the schema and executed for 99.67% of
questions. Time per question: 7.6 s on average, 14.0 s at the 95th percentile.

## How to read it

- It is a sample. The confidence interval is ten points wide, so the figure must not be put
  beside leaderboard rows, which are on all 1,534 questions.
- Haiku scores 66.00% on this sample and 66.23% on the whole dev set, so the sample is not an
  easy one.
- The run was made in two parts. It stopped at 223 questions on 2026-11-27 when the API balance
  ran out, and the other 77 were answered on 2026-11-28 from the checkpoint. No question was
  asked twice.

Configuration hash 2c88ad54acf9; prompt hash 8bff895880e1 (the submission's prompt). Scored
locally with EKOS's BIRD scorer, whose verdicts match the official BIRD evaluator (checked on
704 predictions).

## Repeat it

```bash
./fetch-dev.sh ./bird-dev
CELL=cells/k2-sonnet.toml SAMPLE=300 ./run.sh ./bird-dev/dev.json ./bird-dev/databases ./output-sonnet
```

About $15 and 40 minutes.
