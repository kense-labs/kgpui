------------------------- MODULE QuadClip -------------------------
EXTENDS Integers, FiniteSets
\* Logical half pixels times twice the scale yield quarter device pixels.
VARIABLES origin, width, cut, scale, todo, drawn
vars == <<origin,width,cut,scale,todo,drawn>>
Snap(n) == IF n < 0 THEN -((1-n) \div 4) ELSE (n+1) \div 4
Edge(i) == Snap((origin + i) * scale)
Init ==
    /\ origin \in -4..4 /\ width \in 1..7 /\ cut \in 0..width /\ scale \in {2,3,4}
    /\ todo = {1,2} /\ drawn = {}
Clip(i) ==
    LET lo == IF i = 1 THEN Edge(0) ELSE Edge(cut)
        hi == IF i = 1 THEN Edge(cut) ELSE Edge(width)
        pixels == {<<x, x-Edge(0), ((lo % 4) + x-lo) % 4>> : x \in lo..(hi-1)}
    IN /\ i \in todo /\ todo' = todo \ {i}
       /\ drawn' = drawn \cup pixels
       /\ UNCHANGED <<origin,width,cut,scale>>
Next == (\E i \in todo : Clip(i)) \/ (todo = {} /\ UNCHANGED vars)
Abs(n) == IF n < 0 THEN -n ELSE n
Nearest(n) == CHOOSE x \in -5..12 :
    \A y \in -5..12 : Abs(n-4*x) < Abs(n-4*y)
        \/ (Abs(n-4*x) = Abs(n-4*y) /\ Abs(x) <= Abs(y))
Expected == {<<x, x-Edge(0), x % 4>> : x \in Edge(0)..(Edge(width)-1)}
Correct ==
    /\ Edge(cut) = Nearest((origin + cut) * scale)
    /\ Edge(0) <= Edge(cut) /\ Edge(cut) <= Edge(width)
    /\ drawn \subseteq Expected
    /\ (todo = {} => drawn = Expected)
========================================================================
