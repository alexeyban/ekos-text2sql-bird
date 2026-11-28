# EKOS K2 on BIRD dev (New Dev 2025-11-06)

| | |
|---|---|
| Questions | 1534 |
| **EX** | **65.84%** (95% CI 63.56–68.25) |
| Soft-F1 | 72.09% |
| R-VES | 60.67 |
| By difficulty | simple 75.8% (n=860) · moderate 61.4% (n=443) · challenging 37.2% (n=231) |
| Model | claude-haiku-5-5 (OpenCode Zen), evidence used, no few-shot examples |
| Model calls | 3,409 (2.22 per question) |
| Tokens | 23,832,439 input (15,536 per question) / 1,752,472 output (1,142 per question) |
| Cost | $3.24 at list price ($0.0021 per question) |
| Wall time | 3.0 h on one machine, questions in sequence |

By database: california_schools 39.3% (n=89) · card_games 67.5% (n=191) · codebase_community 78.5% (n=186) · debit_card_specializing 81.2% (n=64) · european_football_2 77.5% (n=129) · financial 28.3% (n=106) · formula_1 63.2% (n=174) · student_club 77.8% (n=158) · superhero 81.4% (n=129) · thrombosis_prediction 53.4% (n=163) · toxicology 64.1% (n=145)

Outcomes: correct 1010 · exec_error 2 · no_sql 1 · unscored 4 · wrong_columns 174 · wrong_rows 123 · wrong_values 220
(`unscored`: 4 questions whose gold SQL exceeded the 30-second limit when scored.)

Scored locally with EKOS's BIRD scorer (`ekos eval bench run`), whose verdicts match the official
BIRD evaluator (checked on 704 predictions, EKOS RFC 0240). Configuration hash 95fed115966e;
prompt hash 8bff895880e1.

## The repeat

The same method was run again on 2026-11-27 through this repository's `run.sh`, as BIRD's team
would run it: **66.23% EX** (95% CI 63.89–68.64). See [run-2026-11-27/](run-2026-11-27/). The two
runs differ by 0.39 points, well inside either confidence interval: the model's answers are not
fully repeatable between calls.

## The same method on Claude Sonnet 5.5

On a fixed sample of 300 dev questions, the method with Claude Sonnet 5.5 scored **74.33% EX**
against 66.00% for Haiku 5.5 on the same questions (+8.33 points, exact McNemar test p < 0.001),
at 23 times the cost per question. See [sonnet-300/](sonnet-300/). It is a comparison on a
sample, not a dev-set score and not the submission.
