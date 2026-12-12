--------------------------- MODULE FontMatch ---------------------------
EXTENDS Integers
\* Check the optimized numeric ranking against an ordered weight search.
Weights == {1, 300, 399, 400, 450, 500, 501, 700, 1000}
VARIABLES want, first, second, chosen
vars == <<want, first, second, chosen>>
Rank(w) ==
    IF want < 400 THEN (IF w <= want THEN want-w ELSE w)
    ELSE IF want > 500 THEN (IF w >= want THEN w-want ELSE 1001-w)
    ELSE IF w >= want /\ w <= 500 THEN w-want
    ELSE IF w < want THEN 500-w ELSE w
\* Each group is searched in order, and only the first nonempty one wins.
Group(w) ==
    IF want < 400 THEN (IF w <= want THEN 1 ELSE 2)
    ELSE IF want > 500 THEN (IF w >= want THEN 1 ELSE 2)
    ELSE IF w \in want..500 THEN 1 ELSE IF w < want THEN 2 ELSE 3
Better(a,b) ==
    IF Group(a) # Group(b) THEN Group(a) < Group(b)
    ELSE IF want < 400 THEN (IF a <= want THEN a > b ELSE a < b)
    ELSE IF want > 500 THEN (IF a >= want THEN a < b ELSE a > b)
    ELSE IF a < want THEN a > b ELSE a < b
Init ==
    /\ want \in Weights /\ first \in Weights /\ second \in Weights
    /\ chosen = 0
Next ==
    /\ UNCHANGED <<want, first, second>>
    /\ chosen' = IF Rank(second) < Rank(first) THEN 2 ELSE 1
Correct ==
    /\ Rank(first) \in 0..1000
    /\ chosen = 0 \/ chosen = (IF Better(second,first) THEN 2 ELSE 1)
========================================================================
