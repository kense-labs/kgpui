-------------------------- MODULE ImageCache --------------------------
EXTENDS Naturals, FiniteSets
VARIABLES serial, state, outstanding, live, waiting, writes, wake
vars == <<serial,state,outstanding,live,waiting,writes,wake>>
Owners == {1,2}
Init == /\ serial = 0 /\ state = "empty" /\ outstanding = {}
        /\ live = Owners /\ waiting = {} /\ writes = <<>> /\ wake = {}
Fetch == /\ state = "empty" /\ serial < 3
         /\ serial' = serial+1 /\ state' = "pending"
         /\ outstanding' = outstanding \cup {serial'}
         /\ UNCHANGED <<live,waiting,writes,wake>>
Watch(w) == /\ state = "pending" /\ w \in live
            /\ waiting' = waiting \cup {w}
            /\ UNCHANGED <<serial,state,outstanding,live,writes,wake>>
Recycle == /\ 1 \in live /\ live' = (live \ {1}) \cup {3}
           /\ UNCHANGED <<serial,state,outstanding,waiting,writes,wake>>
Notify == /\ waiting' = {}
          /\ wake' = wake \cup {<<serial,w,live,waiting>> : w \in waiting \cap live}
Remove == /\ state # "empty" /\ state' = "empty" /\ Notify
          /\ UNCHANGED <<serial,outstanding,live,writes>>
Complete(t) ==
    /\ t \in outstanding /\ outstanding' = outstanding \ {t}
    /\ UNCHANGED <<serial,live>>
    /\ IF t = serial /\ state = "pending"
          THEN /\ state' \in {"ready","failed"} /\ Notify
               /\ writes' = <<t,serial>>
          ELSE UNCHANGED <<state,writes,waiting,wake>>
Next == Fetch \/ Recycle \/ Remove \/ (\E w \in 1..3 : Watch(w))
        \/ (\E t \in outstanding : Complete(t)) \/ UNCHANGED vars
Correct == /\ ((state = "pending") <=> (serial \in outstanding /\ state # "empty"))
           /\ (state # "pending" => waiting = {})
           /\ (writes = <<>> \/ writes[1] = writes[2])
           /\ \A e \in wake : e[2] \in e[3] \cap e[4]
           /\ Cardinality(wake) = Cardinality({<<e[1],e[2]>> : e \in wake})
=======================================================================
