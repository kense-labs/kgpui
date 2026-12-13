--------------------------- MODULE Margins ---------------------------
EXTENDS Integers, FiniteSets
\* A horizontal pair of margins, a fixed-width child and a reversible
\* flex axis. The reference records independent physical edge setters.
VARIABLES pair, left, right, reversed, span
vars == <<pair,left,right,reversed,span>>
Auto == -99
Values == {Auto,-2,0,3}
Width == 4
Init == /\ pair = <<0,0>> /\ left = 0 /\ right = 0
        /\ reversed = FALSE /\ span \in 1..14
SetEdge(i,v) ==
    /\ pair' = [pair EXCEPT ![i] = v]
    /\ left' = IF i = 1 THEN v ELSE left
    /\ right' = IF i = 2 THEN v ELSE right
    /\ UNCHANGED <<reversed,span>>
SetBoth(v) ==
    /\ pair' = <<v,v>> /\ left' = v /\ right' = v
    /\ UNCHANGED <<reversed,span>>
Flip == /\ reversed' = ~reversed /\ UNCHANGED <<pair,left,right,span>>
Resize == /\ span' \in 1..14 /\ UNCHANGED <<pair,left,right,reversed>>
Next == Flip \/ Resize \/ (\E v \in Values : SetBoth(v) \/ SetEdge(1,v) \/ SetEdge(2,v))
\* Half-pixel units make equal shares exact.
Fixed(x) == IF x = Auto THEN 0 ELSE 2*x
Free == 2*(span-Width) - Fixed(pair[1]) - Fixed(pair[2])
Autos == Cardinality({i \in 1..2 : pair[i] = Auto})
Edge(i) == IF pair[i] = Auto /\ Free > 0 THEN Free \div Autos ELSE Fixed(pair[i])
Outer == Edge(1)+2*Width+Edge(2)
Origin == (IF reversed THEN 2*span-Outer ELSE 0)+Edge(1)
Reference ==
    IF 2*(span-Width) <= Fixed(left)+Fixed(right) \/ (left # Auto /\ right # Auto)
    THEN IF reversed THEN 2*(span-Width)-Fixed(right) ELSE Fixed(left)
    ELSE IF left = Auto /\ right = Auto THEN span-Width
         ELSE IF right = Auto THEN Fixed(left) ELSE 2*(span-Width)-Fixed(right)
Overrides == pair = <<left,right>>
Physical == Origin = Reference
Conservation == (Free >= 0 /\ Autos > 0) => Outer = 2*span
======================================================================
