---------------------------- MODULE TabTraversal ----------------------------
EXTENDS Integers, Sequences
\* Five targets in paint order 2..6. Equal index 0 keeps 5 before 6.
Order == <<3,5,6,2,4>>
Ids == 2..6
Rank(x) == CHOOSE i \in DOMAIN Order : Order[i] = x
VARIABLES scope, focusable, stops, focus, before, reverse
vars == <<scope,focusable,stops,focus,before,reverse>>
Available == scope \cap focusable
Candidates == Available \cap stops
Origin(x,back) == IF x = 0 THEN (IF back THEN 6 ELSE 0) ELSE Rank(x)
Distance(x,y,back) ==
    LET d == IF back THEN Origin(x,back)-Rank(y) ELSE Rank(y)-Origin(x,back)
    IN IF d <= 0 THEN d+5 ELSE d
Destination(x,back) ==
    IF Candidates = {} THEN x ELSE
    CHOOSE y \in Candidates : \A z \in Candidates : Distance(x,y,back) <= Distance(x,z,back)
Init == /\ scope \in {Ids,{2,4,6}}
        /\ focusable \in SUBSET Ids /\ stops \in SUBSET Ids
        /\ focus \in Available \cup {0} /\ before = -1 /\ reverse = FALSE
Next == /\ reverse' \in BOOLEAN /\ before' = focus
        /\ focus' = Destination(focus,reverse')
        /\ UNCHANGED <<scope,focusable,stops>>
\* Independent reference scans the circular sequence until an eligible stop.
At(x,back,k) == Order[1+((Origin(x,back)-1+(IF back THEN -k ELSE k)) % 5)]
Correct == /\ focus \in Available \cup {0}
           /\ (before # -1 =>
              /\ IF Candidates = {} THEN focus = before ELSE
                 \E k \in 1..5 :
                    /\ At(before,reverse,k) = focus /\ focus \in Candidates
                    /\ \A j \in 1..(k-1) : At(before,reverse,j) \notin Candidates
              /\ (before \in Candidates => Destination(focus,~reverse) = before))
============================================================================
