from .activity_scoring import counted_minutes


# Parsing goal value to integer and handling negatives.
def parse_goal(value, default_value):
    try:
        parsed_goal = int(value)
    except (TypeError, ValueError):
        return default_value
    if parsed_goal < 0:
        return 0.0
    return float(parsed_goal)


def minutes_by_challenge(logs,*,caps=None):

    totals={}
    
    # Checking for a valid logs
    if not isinstance(logs, (list, tuple)):
        return totals
    
    for entry in logs:
        # Get counted minutes for this entry
        minutes = counted_minutes(entry, caps=caps)
        if minutes <= 0:
            continue

        # Extracting challenge name and validating it
        if isinstance(entry, (list, tuple)) and len(entry) >= 2:
            challenge = entry[1]
        else:
            continue
        
        #Skipping if challenge name is not a valid non-empty string
        if not isinstance(challenge, str) or challenge.strip()=='':
            continue
        
        # Adding to challenge total
        totals[challenge] = totals.get(challenge, 0.0) + minutes

    return totals


def completed_challenges(logs, *, caps=None, goals=None, default_goal=0):

    if not isinstance(logs, (list, tuple)):
        return []
    
    #Get total minutes for each challenge
    total_by_challenge=minutes_by_challenge(logs,caps=caps)

    #Creating list to maintain order
    ordered_challenges=[]
    seen_challenges=set()

    for entry in logs:

        #Checking for valid challenge name
        if not isinstance(entry, (list, tuple)) or len(entry)<2:
            continue
        challenge=entry[1]
        if not isinstance(challenge, str) or challenge.strip()=='':
            continue

        #Adding challenge to ordered list if not seen before
        if challenge not in seen_challenges:
            ordered_challenges.append(challenge)
            seen_challenges.add(challenge)

    # Parsing default goal value
    default_goal_value = parse_goal(default_goal, 0.0)
    results = []

    # Checking for completed challenges
    for challenge in ordered_challenges:

        # Getting total minutes for this challenge
        total_min_for_challenge = total_by_challenge.get(challenge, 0.0)

        # Getting goal for this specific challenge
        if goals and isinstance(goals, dict) and challenge in goals:
            goal_value = parse_goal(goals.get(challenge), default_goal_value)
        else:
            goal_value = default_goal_value

        # A challenge is completed if total minutes > 0 and total >= goal
        if total_min_for_challenge > 0 and total_min_for_challenge >= goal_value:
            results.append(challenge)

    return results


def sort_participants(totals,order):

    #Filtering out participants with zero or negative minutes
    participants_with_minutes=[]
    for participant, total in totals.items():
        if total>0:
            participants_with_minutes.append((participant, total))
    
    # First sorting by total minutes in descending order, then by appearance
    def get_sort_key(item):
        participant, total = item
        #Using negative total for descending order, if participant is missing from order, infinity places them at the end.
        if participant in order:
            return (-total, order[participant])
        else:
            return (-total, float('inf'))
    
    ranked=sorted(participants_with_minutes, key=get_sort_key)
    return ranked


def leaderboard(logs, *, caps=None):

    #Checking for valid logs
    if not isinstance(logs, (list, tuple)):
        return []

    participant_totals={}
    ordered_participants={}
    index=0

    for entry in logs:

        #Validating fields and extracting participant
        if not isinstance(entry, (list, tuple)) or len(entry)<4:
            continue
        participant=entry[0]
        if not isinstance(participant, str) or participant.strip()=='':
            continue

        #Recording participants in order
        if participant not in ordered_participants:
            ordered_participants[participant]=index
            index += 1

        #Calculating counted minutes for this entry.
        minutes=counted_minutes(entry,caps=caps)
        if minutes<=0:
            continue

        # Adding to participant's total
        participant_totals[participant]=participant_totals.get(participant, 0.0)+minutes

    #Sorting by total minutes descending and then by order of first appearance
    sorted_leaderboard=sort_participants(participant_totals, ordered_participants)
    return sorted_leaderboard
 