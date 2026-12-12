----------------------------- MODULE VirtualList -----------------------------
EXTENDS Integers
\* A viewport of two units. Track tail following across user and content changes.
VARIABLES size, pos, mode, following, event, old
vars == <<size,pos,mode,following,event,old>>
Limit(n) == IF n > 2 THEN n-2 ELSE 0
Snap == <<size,pos,mode,following>>
Init == /\ size = 0 /\ pos = 0 /\ mode = FALSE /\ following = FALSE
        /\ event = "init" /\ old = Snap
Configure(tail) ==
    /\ event' = "mode" /\ mode' = tail /\ following' = tail
    /\ pos' = IF tail THEN Limit(size) ELSE pos
    /\ size' = size
User(y) ==
    /\ event' = "user" /\ pos' = y /\ following' = (mode /\ y = Limit(size))
    /\ UNCHANGED <<mode,size>>
Pause == /\ event' = "pause" /\ following' = FALSE /\ UNCHANGED <<size,pos,mode>>
Content(n) ==
    /\ size' = n /\ event' = "content"
    /\ pos' = IF following \/ pos > Limit(n) THEN Limit(n) ELSE pos
    /\ UNCHANGED <<mode,following>>
Next == /\ old' = Snap
        /\ (Pause \/ (\E tail \in BOOLEAN : Configure(tail))
            \/ (\E n \in 0..7 : Content(n)) \/ (\E y \in 0..Limit(size) : User(y)))
Correct ==
    /\ pos \in 0..Limit(size)
    /\ (following => mode /\ pos = Limit(size))
    /\ (event = "pause" => ~following /\ mode = old[3] /\ pos = old[2])
    /\ (event = "mode" => mode = following)
    /\ (event = "user" => (following <=> mode /\ pos = Limit(size)))
    /\ (event = "content" =>
       /\ following = old[4] /\ mode = old[3]
       /\ (~old[4] /\ old[2] <= Limit(size) => pos = old[2])
       /\ (old[2] > Limit(size) => pos = Limit(size)))
=============================================================================
