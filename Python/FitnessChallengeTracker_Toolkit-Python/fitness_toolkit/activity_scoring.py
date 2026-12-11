# Common function to check if the value is a non-empty string.
def is_non_empty_String(value):
    if isinstance(value, str) and value.strip() != "":
        return True
    return False


# Common function to check if the value is a positive integer.
def parse_positive_integer(value):
    try:
        parsed_int_value = int(value)
        if parsed_int_value > 0:
            return parsed_int_value
    except (TypeError, ValueError):
        pass
    return None


# Common function to convert cap value to integer and handling negatives.
def parse_cap(value):
    try:
        parsed_cap = int(value)
    except (TypeError, ValueError):
        return None
    if parsed_cap < 0:
        parsed_cap = 0
    return parsed_cap



#Calculating counted minutes for a single log entry.
def counted_minutes(entry, *, caps=None):

    #Checking for a valid logs
    if not isinstance(entry, (list, tuple)) or len(entry) < 4:
        return 0.0

    participant, challenge, activity, duration = entry[:4]

    #Checking for valid participant, challenge, and activity
    if (
        not is_non_empty_String(participant)
        or not is_non_empty_String(challenge)
        or not is_non_empty_String(activity)
    ):
        return 0.0
    
    #Converting duration to a positive integer
    minutes=parse_positive_integer(duration)
    if minutes is None:
        return 0.0
    
    #Applying cap if provided
    if isinstance(caps,dict):
        cap_value=caps.get(activity)
        if cap_value is not None:
            cap=parse_cap(cap_value)
            if cap is not None:
                minutes=min(minutes,cap)

    return float(minutes)



#Calculating total minutes from a list of logs.
def total_minutes(logs, *, caps=None):

    total = 0.0
    #Checking for a valid logs
    if not isinstance(logs, (list, tuple)):
        return total
    
    for entry in logs:
        total += counted_minutes(entry, caps=caps)
    return total



#Counting active logs with valid minutes.
def active_log_count(logs, *, caps=None):
    
    count = 0
    #Checking for a valid logs
    if not isinstance(logs, (list, tuple)):
        return count
        
    for entry in logs:
        if counted_minutes(entry, caps=caps) > 0:
            count += 1
    return count
    
