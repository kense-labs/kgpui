------------------------- MODULE KeyedState -------------------------
EXTENDS Naturals, Sequences, FiniteSets
Keys == {1,2,3}
VARIABLES rows, before, marked, fresh, base, building, safe
vars == <<rows,before,marked,fresh,base,building,safe>>
Names(s) == {s[i][1]: i \in DOMAIN s}
Handles(s) == {s[i][2]: i \in DOMAIN s}
Init == /\ rows = <<>> /\ before = <<>> /\ marked = {}
        /\ fresh = 1 /\ base = 1 /\ building = FALSE /\ safe = TRUE
Begin == /\ ~building /\ fresh <= 6
         /\ building' = TRUE /\ before' = rows /\ base' = fresh
         /\ UNCHANGED <<rows,marked,fresh,safe>>
Use(k) ==
    LET found == k \in Names(rows)
    IN /\ building
       /\ rows' = IF found THEN rows ELSE Append(rows,<<k,fresh>>)
       /\ fresh' = IF found THEN fresh ELSE fresh+1
       /\ marked' = marked \cup {k}
       /\ UNCHANGED <<before,base,building,safe>>
Finish(commit) ==
    LET keep(i) == IF commit THEN rows[i][1] \in marked ELSE i <= Len(before)
        positions == SelectSeq([i \in DOMAIN rows |-> i],keep)
        result == [i \in DOMAIN positions |-> rows[positions[i]]]
        retained == SelectSeq(before,LAMBDA r: r[1] \in marked)
    IN /\ building /\ building' = FALSE
       /\ rows' = result /\ marked' = {}
       /\ safe' = (safe /\ IF commit THEN
                   /\ Names(result) = marked
                   /\ SubSeq(result,1,Len(retained)) = retained
                   /\ Handles(result) \cap (1..(base-1)) = Handles(retained)
                   ELSE result = before)
       /\ UNCHANGED <<before,base,fresh>>
Next == Begin \/ (\E k \in Keys: Use(k)) \/ (\E ok \in BOOLEAN: Finish(ok)) \/ UNCHANGED vars
Unique == Cardinality(Names(rows)) = Len(rows) /\ Cardinality(Handles(rows)) = Len(rows)
OneInit == ~building \/ fresh = base + Cardinality(marked \ Names(before))
Lifetime == safe /\ Handles(rows) \subseteq 1..(fresh-1)
======================================================================
