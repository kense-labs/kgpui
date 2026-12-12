--------------------------- MODULE ElementInput ---------------------------
EXTENDS Naturals, Sequences
\* Two controls each own two hit regions. Zero means no enabled target.
Owner(hit) == IF hit = 0 THEN 0 ELSE IF hit <= 2 THEN 1 ELSE 3
VARIABLES down, up, cancelDown, cancelUp, cancelClick, stage, capture, fired
vars == <<down,up,cancelDown,cancelUp,cancelClick,stage,capture,fired>>
Init == /\ down \in 0..4 /\ up \in 0..4
        /\ cancelDown \in BOOLEAN /\ cancelUp \in BOOLEAN /\ cancelClick \in BOOLEAN
        /\ stage = 0 /\ capture = 0 /\ fired = <<>>
Press == /\ stage = 0 /\ stage' = 1
         /\ capture' = IF cancelDown THEN 0 ELSE down
         /\ UNCHANGED fired
Release ==
    LET target == IF cancelUp \/ capture = 0 THEN 0
                  ELSE IF capture = up THEN up
                  ELSE IF Owner(capture) = Owner(up) THEN Owner(up)
                  ELSE 0
    IN /\ stage = 1 /\ stage' = 2 /\ capture' = 0
       /\ fired' = IF target = 0 \/ cancelClick THEN fired ELSE Append(fired, target)
Next == /\ UNCHANGED <<down,up,cancelDown,cancelUp,cancelClick>>
        /\ (Press \/ Release \/ (stage = 2 /\ UNCHANGED vars))
Released == stage = 2 => capture = 0
ExactlyOnce ==
    LET allowed == ~cancelDown /\ ~cancelUp /\ ~cancelClick /\
                   (\E group \in {{1,2},{3,4}} : down \in group /\ up \in group)
    IN Len(fired) = (IF stage = 2 /\ allowed THEN 1 ELSE 0)
Destination == \A i \in DOMAIN fired : fired[i] = (IF down = up THEN down ELSE Owner(down))
=============================================================================
