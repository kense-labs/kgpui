------------------------- MODULE AxisMapping -------------------------
EXTENDS Integers
\* Coordinates in sixteenths. The width contribution uses only positive
\* width, and the weight contribution uses only positive weight.
VARIABLES weight, width, pending, output
vars == <<weight,width,pending,output>>
Positive(x) == IF x > 0 THEN x ELSE 0
Clamp(x) == IF x > 16 THEN 16 ELSE IF x < -16 THEN -16 ELSE x
Init ==
    /\ weight \in -16..16 /\ width \in -16..16
    /\ pending = {1,2} /\ output = <<weight,width>>
MapAxis(i) ==
    LET input == <<weight,width>>
        rows == <<Positive(input[1]) \div 4, Positive(input[2]) \div 2>>
        row == 3-i
    IN /\ i \in pending
       /\ output' = [output EXCEPT ![i] = Clamp(@ + rows[row])]
       /\ pending' = pending \ {i}
       /\ UNCHANGED <<weight,width>>
Next == (\E i \in {1,2} : MapAxis(i)) \/ (pending = {} /\ UNCHANGED vars)
Correct ==
    /\ output[1] = (IF 1 \in pending THEN weight ELSE Clamp(weight + Positive(width) \div 2))
    /\ output[2] = (IF 2 \in pending THEN width ELSE Clamp(width + Positive(weight) \div 4))
    /\ output[1] \in -16..16 /\ output[2] \in -16..16
========================================================================
