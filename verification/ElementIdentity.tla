----------------------- MODULE ElementIdentity -----------------------
EXTENDS Naturals, Sequences, FiniteSets
\* Two parents have a child with the same local name. A numeric
\* element has already reserved handle 3 in the allocation range.
Keys == {1,2}
Reserved == 3
Limit == 7
Orders == {<<>>,<<1>>,<<2>>,<<1,2>>,<<2,1>>,<<1,1>>}
Present(s) == {s[i]: i \in DOMAIN s}
Distinct(s) == Cardinality(Present(s)) = Len(s)
VARIABLES live, order, cursor, retired, ok
vars == <<live,order,cursor,retired,ok>>
Init == /\ live = [k \in Keys |-> 0] /\ order = <<>>
        /\ cursor = 1 /\ retired = {} /\ ok = TRUE
Handle(n) == IF n = Reserved THEN n+1 ELSE n
Issued(s) == {live[k] : k \in Present(s)}
RECURSIVE Stage(_)
Stage(s) ==
    IF Len(s) = 0 THEN [next |-> cursor, ids |-> [k \in Keys |-> 0]]
    ELSE LET prior == Stage(SubSeq(s,1,Len(s)-1))
             k == s[Len(s)]
             old == IF prior.ids[k] # 0 THEN prior.ids[k] ELSE live[k]
             id == IF old # 0 THEN old ELSE Handle(prior.next)
         IN [next |-> IF old # 0 THEN prior.next ELSE id+1,
             ids |-> [prior.ids EXCEPT ![k] = id]]
Build(s,valid) ==
    LET draft == Stage(s)
        commit == valid /\ Distinct(s) /\ draft.next <= Limit+1
        surviving == Present(s) \cap Present(order)
        burned == (cursor..(draft.next-1)) \ {Reserved}
    IN /\ cursor <= Limit+1
       /\ cursor' = IF draft.next > Limit+1 THEN Limit+1 ELSE draft.next
       /\ live' = IF commit THEN draft.ids ELSE live
       /\ order' = IF commit THEN s ELSE order
       /\ retired' = IF commit THEN retired \cup (Issued(order) \ Issued(s))
                      ELSE retired \cup burned
       /\ ok' = (ok /\ IF commit THEN
                   (\A k \in surviving: live'[k] = live[k]) /\
                   (\A k \in Present(s) \ surviving: live'[k] >= cursor)
                  ELSE live' = live /\ order' = order)
Next == (\E s \in Orders, valid \in BOOLEAN : Build(s,valid)) \/ UNCHANGED vars
Stable == ok
Separate == Cardinality(Issued(order)) = Len(order) /\ Distinct(order)
NoReuse == Issued(order) \cap (retired \cup {0,Reserved}) = {}
Bounded == Issued(order) \subseteq 1..Limit
======================================================================
