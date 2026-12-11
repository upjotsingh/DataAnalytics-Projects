# Fitness Challenge Tracker (Python)

A modular Python package, `fitness_toolkit`, that validates, scores and
summarises fitness challenge activity logs. Standard library only, no
installs needed.

## Features
- Validates every log entry and skips malformed ones (blank names, missing
  challenge, non-numeric or missing minutes, entries that are too short)
  instead of raising errors
- Per-activity caps on counted minutes (for example, Yoga counts at most 45)
- Totals: counted minutes, active log count, minutes per challenge
- Challenge completion checked against goals
- Leaderboard ranked by minutes, ties broken by first appearance
- Console summary of challenge totals and the top 3 participants
- Text report export

A log entry is `(participant, challenge, activity, minutes)`. Extra fields
are ignored.

## Modules

| Module | Contents |
|--------|----------|
| `activity_scoring.py` | Validation helpers, `counted_minutes`, `total_minutes`, `active_log_count` |
| `challenge_insights.py` | `minutes_by_challenge`, `completed_challenges`, `leaderboard` |
| `progress_reports.py` | `display_challenge_totals`, `export_summary` |

## Example
```python
from fitness_toolkit.activity_scoring import total_minutes

logs = [("Maya", "April Endurance", "Cycling", 80)]
caps = {"Cycling": 70}
print(total_minutes(logs, caps=caps))  # 70.0
```

## Run the demo
From this folder:

    python main.py

![Demo output](outputs/demo_output.png)

The demo also writes `fitness_summary.txt` (a text report of totals and
completed challenges).

## Tools
Python 3