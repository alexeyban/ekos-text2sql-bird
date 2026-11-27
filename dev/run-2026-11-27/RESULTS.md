# EKOS K2 on BIRD dev (New Dev 2025-11-06) — the repeat through this package, 2026-11-27

The whole dev set, run as BIRD's team would run the test set: `./install-ekos.sh`, the
prepare-only step, then `./run.sh dev_20251106.json <databases> ./output`, in one pass, with no
restart and no cached model answer.

| | |
|---|---|
| Questions | 1534 |
| **EX** | **66.23%** (95% CI 63.89–68.64) |
| Soft-F1 | 73.06% (95% CI 71.07–75.07) |
| R-VES | 61.02 |
| By difficulty | simple 76.6% (n=860) · moderate 60.7% (n=443) · challenging 38.1% (n=231) |
| Model | claude-haiku-5-5 (OpenCode Zen), evidence used, no few-shot examples, one candidate per question |
| Model calls | 3,356 (2.19 per question) |
| Tokens | 23,382,607 input (15,243 per question) / 1,727,256 output (1,126 per question) |
| Cost | $3.20 at list price ($0.0021 per question) |
| Time per question | 6.5 s on average, 13.3 s at the 95th percentile |
| Wall time | 2 h 53 min on one machine, questions in sequence |

By database: california_schools 43.8% (n=89) · card_games 67.5% (n=191) · codebase_community 80.1% (n=186) · debit_card_specializing 78.1% (n=64) · european_football_2 79.1% (n=129) · financial 24.5% (n=106) · formula_1 66.1% (n=174) · student_club 77.8% (n=158) · superhero 81.4% (n=129) · thrombosis_prediction 52.8% (n=163) · toxicology 63.4% (n=145)

Outcomes: correct 1016 · wrong_values 222 · wrong_columns 172 · wrong_rows 121 · unscored 3
(`unscored`: 3 questions whose gold SQL exceeded the 30-second limit when scored; they count as wrong.)

Every predicted SQL was grounded in the schema for 99.61% of questions and executed for 99.80%.

Scored locally with EKOS's BIRD scorer, whose verdicts match the official BIRD evaluator (checked
on 704 predictions, EKOS RFC 0240). Configuration hash 546024b48703; prompt hash 8bff895880e1 (the
same prompt as the first run; the configuration hash differs only by the cell's name, description
and spending cap).

The metadata file says `"new_dev": false` because `run.sh` builds its suite from local files and
cannot know which release they are. The question file was BIRD's `dev_20251106.json`
(SHA-256 `ffd80183…a03feb`), the New Dev release.
