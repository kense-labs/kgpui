------------------------- MODULE ActiveDescendant -------------------------
EXTENDS Naturals
\* Lists 2 and 3 have interleaved children in snapshot order.
Parent == <<0,1,1,2,3,2,3>>
VARIABLES owner, busy, claims, eligible, next, reported
vars == <<owner,busy,claims,eligible,next,reported>>
Init ==
    /\ owner \in 0..4 /\ busy \in SUBSET (1..7) /\ claims \in SUBSET (4..7)
    /\ next = owner+1
    /\ eligible = IF owner \in 1..3 /\ owner \notin busy /\ 1 \notin busy THEN {owner} ELSE {}
    /\ reported = IF eligible = {} THEN 0 ELSE owner
Visit ==
    /\ next <= 7
    /\ LET ok == Parent[next] \in eligible /\ next \notin busy
       IN /\ eligible' = IF ok THEN eligible \cup {next} ELSE eligible
          /\ reported' = IF ok /\ next \in claims /\ reported = owner THEN next ELSE reported
    /\ next' = next+1
    /\ UNCHANGED <<owner,busy,claims>>
Next == Visit \/ (next = 8 /\ UNCHANGED vars)
Ancestors(i) == IF i \in {4,6} THEN {1,2} ELSE {1,3}
Candidates == {i \in claims : i < next /\ owner \in Ancestors(i)
               /\ i \notin busy /\ Ancestors(i) \cap busy = {}}
Correct == IF Candidates = {}
           THEN reported = (IF owner \in 1..3 /\ {1,owner} \cap busy = {} THEN owner ELSE 0)
           ELSE reported \in Candidates /\ (\A other \in Candidates : reported <= other)
============================================================================
