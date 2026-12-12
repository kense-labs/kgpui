------------------------- MODULE WindowFiles -------------------------
EXTENDS Naturals
\* Two surfaces have identical target IDs. Each child may be replaced
\* once. Removal or closure must invalidate both pending queues.
Windows == {1, 2}
VARIABLES generation, enabled, child, parent, accepted
vars == <<generation, enabled, child, parent, accepted>>
Empty == [w \in Windows |-> 0]
Init ==
    /\ generation = [w \in Windows |-> 1]
    /\ enabled = {}
    /\ child = Empty /\ parent = Empty
    /\ accepted = {}
Token(w) == 2 * (w - 1) + generation[w]
Install(w) ==
    /\ w \notin enabled
    /\ enabled' = enabled \cup {w}
    /\ UNCHANGED <<generation, child, parent, accepted>>
Submit(w) ==
    /\ w \in enabled /\ child[w] = 0 /\ parent[w] = 0
    /\ Token(w) \notin accepted
    /\ child' = [child EXCEPT ![w] = Token(w)]
    /\ UNCHANGED <<generation, enabled, parent, accepted>>
Frame(w) ==
    /\ w \in enabled /\ child[w] # 0
    /\ parent' = [parent EXCEPT ![w] = child[w]]
    /\ child' = [child EXCEPT ![w] = 0]
    /\ UNCHANGED <<generation, enabled, accepted>>
Drain(w) ==
    /\ w \in enabled /\ parent[w] # 0
    /\ accepted' = accepted \cup {parent[w]}
    /\ parent' = [parent EXCEPT ![w] = 0]
    /\ UNCHANGED <<generation, enabled, child>>
Retire(w, replace) ==
    /\ w \in enabled
    /\ generation[w] + replace <= 2
    /\ generation' = [generation EXCEPT ![w] = @ + replace]
    /\ enabled' = enabled \ {w}
    /\ child' = [child EXCEPT ![w] = 0]
    /\ parent' = [parent EXCEPT ![w] = 0]
    /\ UNCHANGED accepted
Next == \E w \in Windows : Install(w) \/ Submit(w) \/ Frame(w) \/ Drain(w) \/ Retire(w,0) \/ Retire(w,1)
Owned == \A w \in Windows : \A q \in {parent,child} :
    q[w] = 0 \/ (w \in enabled /\ q[w] = Token(w) /\ q[w] \notin accepted)
Exclusive == \A w \in Windows : child[w] = 0 \/ parent[w] = 0
======================================================================
