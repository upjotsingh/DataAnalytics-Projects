from fitness_toolkit.activity_scoring import (
    counted_minutes,
    total_minutes,
    active_log_count,
)
from fitness_toolkit.challenge_insights import (
    completed_challenges,
    leaderboard,
    minutes_by_challenge,
)
from fitness_toolkit.progress_reports import export_summary, display_challenge_totals


def main():
    logs = [
        ("Maya", "April Endurance", "Cycling", 80),
        ("Noah", "Core Builder", "Yoga", 50),  # capped to 45
        ("Liam", "April Endurance", "Running", 30),
        ("Maya", "Core Builder", "Strength", 40),
        ("", "Core Builder", "Running", 20),  # invalid participant
        ("Olivia", "April Endurance", "Walking", 25),
        ("Ethan", "Core Builder", "Running", "forty"),
        ("Ava", None, "Cycling", 60),
        ("Lucas", "Core Builder", "Strength", 35,"Extra"),
        ("Sophia", "April Endurance", "Walking", 30),
        ("David", "Core Builder", "Yoga", None),
    ]

    caps = {"Running": 60, "Cycling": 70, "Yoga": 45, "Strength": 50}
    goals = {"April Endurance": 120, "Core Builder": 80}

    print("=== FITNESS CHALLENGE TRACKER DEMO ===\n")

    print("1) counted_minutes")
    if isinstance(logs, (tuple, list)):
        print("  ", counted_minutes(logs[0], caps=caps))
    else:
        print(0.0)
    print()

    print("2) total_minutes")
    print("  ", total_minutes(logs, caps=caps))
    print()

    print("3) active_log_count")
    print("  ", active_log_count(logs, caps=caps))
    print()

    print("4) minutes_by_challenge")
    print("  ", minutes_by_challenge(logs, caps=caps))
    print()

    print("5) completed_challenges")
    print("  ", completed_challenges(logs, caps=caps, goals=goals))
    print()

    print("6) leaderboard")
    print("  ", leaderboard(logs, caps=caps))
    print()

    print("7) display_challenge_totals")
    display_challenge_totals(logs, caps=caps)
    print()

    print("8) export_summary")
    export_summary(logs, "outputs/fitness_summary.txt", caps=caps, goals=goals)

    print()

    print("=== DONE ===")


if __name__ == "__main__":
    main()
