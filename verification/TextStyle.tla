----------------------------- MODULE TextStyle -----------------------------
EXTENDS Naturals, Sequences
\* Each field can inherit independently. The final row is a sibling of
\* the second row, after a grandchild with its own overrides.
Parent == <<0,1,2,1>>
Fields == {"weight", "leading", "ink", "size"}
Choices == { {}, {"weight"}, {"ink","size"}, {"leading"}, Fields }
VARIABLES local, resolved
vars == <<local, resolved>>
Init == /\ local = <<>> /\ resolved = <<>>
Next ==
    LET i == Len(local)+1
    IN IF i > 4 THEN UNCHANGED vars
       ELSE \E changes \in Choices :
            /\ local' = Append(local, changes)
            /\ resolved' = Append(resolved, [f \in Fields |->
                  IF f \in changes THEN i ELSE IF i = 1 THEN 0 ELSE resolved[Parent[i]][f]])
Ancestors == <<{1}, {1,2}, {1,2,3}, {1,4}>>
Nearest == \A i \in DOMAIN resolved : \A f \in Fields :
    LET candidates == {0} \cup {j \in Ancestors[i] : f \in local[j]}
    IN /\ resolved[i][f] \in candidates
       /\ \A j \in candidates : j <= resolved[i][f]
=============================================================================
