--------------------------- MODULE DecorationKeys ---------------------------
EXTENDS Naturals
\* Keys already used by element IDs or custom graphics are excluded.
VARIABLES used, limit, count, cursor, free, done
vars == <<used,limit,count,cursor,free,done>>
Init == /\ used \in SUBSET (1..8) /\ count \in 1..4
        /\ limit = 8 /\ cursor = limit /\ free = 0 /\ done = FALSE
Scan ==
    /\ ~done /\ free < count /\ cursor > 0
    /\ cursor' = cursor - 1
    /\ free' = IF cursor \in used THEN 0 ELSE free + 1
    /\ UNCHANGED <<used,limit,count,done>>
Stop == /\ ~done /\ (free = count \/ cursor = 0)
        /\ done' = TRUE /\ UNCHANGED <<used,limit,count,cursor,free>>
Next == Scan \/ Stop \/ (done /\ UNCHANGED vars)
Fits(k) == k + count - 1 <= limit /\ (k..(k+count-1)) \cap used = {}
Exclusive == (cursor+1)..(cursor+free) \cap used = {}
Bounded == cursor + free <= limit /\ free <= count
Highest == done => IF free = count
                    THEN Fits(cursor+1) /\ (\A k \in (cursor+2)..limit : ~Fits(k))
                    ELSE \A k \in 1..limit : ~Fits(k)
=============================================================================
