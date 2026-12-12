------------------------- MODULE ImageDisposal -------------------------
EXTENDS Naturals, Sequences
\* Three patches each affect one of two pixels. The implementation keeps
\* the previous canvas until after display. The reference restores a copy.
VARIABLES at, canvas, saved, visible, reference, op, pixel
vars == <<at,canvas,saved,visible,reference,op,pixel>>
Empty == <<0,0>>
Init ==
    /\ at = 1 /\ canvas = Empty /\ saved = Empty /\ reference = Empty
    /\ visible = Empty /\ op = 0 /\ pixel = 1
Display(i,d) ==
    /\ at <= 3 /\ pixel' = i /\ op' = d /\ at' = at + 1
    /\ saved' = reference
    /\ reference' = [reference EXCEPT ![i] = at]
    /\ visible' = [canvas EXCEPT ![i] = at]
    /\ canvas' = CASE d = 0 -> visible'
                   [] d = 1 -> [canvas EXCEPT ![i] = 0]
                   [] OTHER -> canvas
Dispose ==
    /\ op' = 0
    /\ reference' = IF op = 2 THEN saved ELSE [reference EXCEPT ![pixel] = 0]
    /\ UNCHANGED <<at,canvas,saved,visible,pixel>>
Next == IF op # 0 THEN Dispose ELSE
        IF at = 4 THEN UNCHANGED vars ELSE
        \E i \in 1..2, d \in 0..2 : Display(i,d)
Correct == IF op = 0 THEN canvas = reference
           ELSE visible = reference /\ canvas = (IF op = 2 THEN saved ELSE [visible EXCEPT ![pixel] = 0])
========================================================================
