from .activity_scoring import active_log_count, total_minutes
from .challenge_insights import completed_challenges, leaderboard, minutes_by_challenge


def export_summary(logs, filename, *, caps=None, goals=None, default_goal=0):
    
    if not isinstance(filename,str) or filename.strip()=="":
        print("Filename not provided. No file was created.")
        return
    
    try:
        #Getting statistics using previously implemented functions
        active_count = active_log_count(logs, caps=caps)
        total_min = total_minutes(logs, caps=caps)
        challenge_stats = minutes_by_challenge(logs, caps=caps)
        completed = completed_challenges(logs, caps=caps, goals=goals, default_goal=default_goal)

        #Building summary content
        lines = []
        lines.append("FITNESS CHALLENGE SUMMARY REPORT")
        lines.append("=" * 35)
        lines.append("")
        lines.append(f"Active Logs: {active_count}")
        lines.append(f"Total Counted Minutes: {total_min}")

        lines.append("_"*30)
        
        lines.append("")

        lines.append("Counted Minutes by Challenge:")
        if challenge_stats:
            for challenge, minutes in challenge_stats.items():
                lines.append(f"- {challenge}: {minutes}")
        else:
            lines.append("- No activity recorded")
        

        lines.append("_"*30)
        lines.append("")

        lines.append("Completed Challenges:")
        if completed:
            for challenge in completed:
                lines.append(f"- {challenge}")
        else:
            lines.append("- None")
        
        lines.append("_"*30)
        lines.append("")

        # Writing to file
        with open(filename, "w", encoding="utf-8") as f:
            f.write("\n".join(lines))

        print("   Wrote "+filename+" file.")

    except (OSError, IOError, TypeError, ValueError):
        print("Something went wrong while writing the file")
        # The function must not crash if the file cannot be written or if data is bad
        pass



def display_challenge_totals(logs, *, caps=None):
    
    #Getting challenge totals from the function
    challenge_totals = minutes_by_challenge(logs, caps=caps)
    
    # Getting top 3 participants from leaderboard
    top_participants = leaderboard(logs, caps=caps)[:3]

    if challenge_totals:
        for challenge, minutes in challenge_totals.items():
            print(f"  {challenge}: {minutes}")
    else:
        print("  None")

    # Printing top 3 participants
    print("\nTop 3 participants:")
    if top_participants:
        for rank, (participant, minutes) in enumerate(top_participants, start=1):
            print(f"  {rank}. {participant}: {minutes}")
    else:
        print("  None")

