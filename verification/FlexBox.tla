----------------------------- MODULE FlexBox -----------------------------
EXTENDS Naturals
\* Half-open intervals in one axis. Check both physical directions and
\* the clipping used after translating a retained subtree.
VARIABLES lead, trail, ink, clip, reversed, offset, lo, hi
vars == <<lead,trail,ink,clip,reversed,offset,lo,hi>>
Span == 8
Left == IF ink THEN lead ELSE 0
Right == IF ink THEN Span - trail ELSE Span
Viewport == 0..(Span-1)
Allowed == IF clip THEN Left..(Right-1) ELSE Viewport
Start(d) == IF reversed THEN Span - trail - 5 + d ELSE lead - d
Init == /\ lead \in 0..3 /\ trail \in 0..3
        /\ ink \in BOOLEAN /\ clip \in BOOLEAN /\ reversed \in BOOLEAN
        /\ offset = 0 /\ lo = Start(0) /\ hi = lo + 5
Next == /\ UNCHANGED <<lead,trail,ink,clip,reversed>>
        /\ offset' \in 0..6
        /\ lo' = IF reversed THEN lo + offset' - offset ELSE lo + offset - offset'
        /\ hi' = lo' + 5
Hit == {x \in Viewport : x >= lo /\ x < hi /\ (~clip \/ (x >= Left /\ x < Right))}
Paint == Allowed \cap (Start(offset)..(Start(offset)+4))
Retained == lo = Start(offset) /\ hi = Start(offset)+5
Agreement == Hit = Paint
Border == (ink /\ clip) => \A x \in Hit : x >= lead /\ x+trail < Span
=============================================================================
