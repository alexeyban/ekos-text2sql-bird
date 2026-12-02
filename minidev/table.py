#!/usr/bin/env python3
"""The BIRD Mini-Dev table from run reports: EKOS K2 per model and edition.

    python3 minidev/table.py <results_dir> <N|all>  > README.md

<results_dir>/<edition>/<model>-<N>/reports/*-all.json are the reports `ekos eval bench run`
wrote (through run.sh). EX per cell is correct answers over questions answered. Overall is over
every question answered in the row's editions, so a row with a missing edition says so. Nothing
is entered by hand: a cell with no report is "—".
"""

import glob
import json
import math
import os
import sys

EDITIONS = [("sqlite", "SQLite"), ("mysql", "MySQL"), ("postgresql", "PostgreSQL")]
MODELS = [
    ("haiku", "EKOS + Claude Haiku 5.5"),
    ("sonnet", "EKOS + Claude Sonnet 5.5"),
    ("opus", "EKOS + Claude Opus 5.5"),
]


def latest_report(cell_dir):
    paths = [
        p
        for p in glob.glob(os.path.join(cell_dir, "reports", "*-all.json"))
        if not p.endswith(".partial.json")
    ]
    if not paths:
        return None
    with open(max(paths, key=os.path.getmtime), encoding="utf-8") as f:
        return json.load(f)


def wilson(correct, n, z=1.96):
    """95% Wilson interval, in percent."""
    if n == 0:
        return (0.0, 0.0)
    p = correct / n
    d = 1 + z * z / n
    c = (p + z * z / (2 * n)) / d
    h = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / d
    return (100 * (c - h), 100 * (c + h))


def cell(report):
    qs = report["questions"]
    return {
        "n": len(qs),
        "planned": report.get("planned", len(qs)),
        "correct": sum(1 for q in qs if q["score"].get("ex")),
        "cost": report["metrics"].get("cost_usd") or 0.0,
        "input": report["metrics"].get("input_tokens", 0),
        "stopped": report.get("budget_stopped"),
        "config": report.get("config_hash", "")[:12],
        "model": report.get("model", ""),
        "unscored": sum(1 for q in qs if q["score"].get("gold_error")),
    }


def pct(c):
    return f"{100 * c['correct'] / c['n']:.1f}" if c["n"] else "—"


def main():
    root, size = sys.argv[1], sys.argv[2]
    cells = {}
    for m, _ in MODELS:
        for e, _ in EDITIONS:
            r = latest_report(os.path.join(root, e, f"{m}-{size}"))
            if r:
                cells[(m, e)] = cell(r)

    label = "all 500 questions" if size == "all" else f"a fixed sample of {size} questions"
    out = [
        "# EKOS on BIRD Mini-Dev 1024: SQLite, MySQL and PostgreSQL",
        "",
        f"Execution accuracy (EX, %) of EKOS K2 with each model, on {label} per edition. Every",
        "number below is read from a run report in this directory; a cell with no report is \"—\".",
        "",
        "| Model | SQLite | MySQL | PostgreSQL | Overall |",
        "|---|---|---|---|---|",
    ]
    notes = []
    for m, name in MODELS:
        row = [name]
        tot_c = tot_n = 0
        missing = []
        for e, ename in EDITIONS:
            c = cells.get((m, e))
            if not c:
                row.append("—")
                missing.append(ename)
                continue
            mark = ""
            if c["stopped"] or c["n"] < c["planned"]:
                mark = " ‡"
                notes.append(f"{name}, {ename}: {c['n']} of {c['planned']} answered (stopped: {c['stopped'] or 'not finished'}).")
            row.append(pct(c) + mark)
            tot_c += c["correct"]
            tot_n += c["n"]
        overall = f"{100 * tot_c / tot_n:.1f}" if tot_n else "—"
        if tot_n and missing:
            overall += " †"
        row.append(overall)
        out.append("| " + " | ".join(row) + " |")
    out.append("")
    out.append("Overall is correct answers over all questions answered in the row's editions.")
    if any("†" in line for line in out):
        out.append("† Overall over the editions that have a result only.")
    if notes:
        out.append("‡ Not complete: " + " ".join(notes))
    out += [
        "",
        "## Details",
        "",
        "| Model | Edition | EX | Correct | Questions | 95% CI (Wilson) | Cost (list price) | Input tokens / question | Config |",
        "|---|---|---|---|---|---|---|---|---|",
    ]
    for m, name in MODELS:
        for e, ename in EDITIONS:
            c = cells.get((m, e))
            if not c:
                continue
            lo, hi = wilson(c["correct"], c["n"])
            out.append(
                f"| {name} | {ename} | {pct(c)} | {c['correct']} | {c['n']} | {lo:.1f}–{hi:.1f} "
                f"| ${c['cost']:.2f} | {c['input'] // max(c['n'], 1):,} | `{c['config']}` |"
            )
    unscored = {(m, e): c["unscored"] for (m, e), c in cells.items() if c["unscored"]}
    out += [
        "",
        "## How it was run",
        "",
        "- Method: EKOS K2 (`cells/k2.toml`, the BIRD-Test submission's method), one candidate per",
        "  question, BIRD's evidence (Oracle Knowledge) on, no fine-tuning, no few-shot examples.",
        "- Models through Anthropic's API: `cells/k2-haiku-anthropic.toml`,",
        "  `cells/k2-sonnet-anthropic.toml`, `cells/k2-opus-anthropic.toml`. Only the model differs.",
        "- Questions: BIRD Mini-Dev 1024 (Hugging Face `birdsql/bird_mini_dev` @ `5b256b5a`), the",
        "  edition's own gold SQL. Data: BIRD's `minidev.zip` (SQLite files, MySQL and PostgreSQL",
        "  dumps), read by a user that can only `SELECT`.",
        "- Scoring: EX, values compared as BIRD's own scorer compares them for that engine",
        "  (sqlite3, pymysql, psycopg2); a gold query past the 30-second limit counts as wrong.",
        "- Code: `minidev/matrix.sh` (this run), `fetch-minidev.sh`, `{sqlite,mysql,pg}/minidev.sh`,",
        "  `run.sh`; EKOS RFC 0240 / 0271 / 0272.",
    ]
    if unscored:
        out.append(
            "- Questions whose gold SQL could not be scored (counted as wrong): "
            + ", ".join(f"{m}/{e}: {n}" for (m, e), n in sorted(unscored.items()))
            + "."
        )
    print("\n".join(out))


if __name__ == "__main__":
    main()
