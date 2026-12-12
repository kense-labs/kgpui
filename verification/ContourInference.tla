----------------------- MODULE ContourInference -----------------------
EXTENDS Integers, FiniteSets
\* Four points on a closed contour. Verify the sweep against the nearest
\* explicit anchors in both directions. Coordinates are scaled by six
\* so every interpolation between the four positions is exact.
N == 4
P == 1..N
At(i,k) == 1+((i-1+k+N) % N)
VARIABLES anchors, shifts, cursor, left, done, result
vars == <<anchors, shifts, cursor, left, done, result>>
Nearest(i,d) ==
    CHOOSE k \in 0..(N-1) : /\ At(i,k*d) \in anchors
                            /\ \A j \in 0..(k-1) : At(i,j*d) \notin anchors
Blend(i,a,b) ==
    IF a=b THEN shifts[a]
    ELSE IF i <= a /\ i <= b THEN shifts[IF a < b THEN a ELSE b]
    ELSE IF i >= a /\ i >= b THEN shifts[IF a > b THEN a ELSE b]
    ELSE shifts[a] + ((i-a)*(shifts[b]-shifts[a])) \div (b-a)
Reference(i) ==
    IF anchors = {} THEN 0
    ELSE Blend(i,At(i,-Nearest(i,-1)),At(i,Nearest(i,1)))
Init ==
    /\ anchors \in SUBSET P /\ shifts \in [P -> {-6,0,6}]
    /\ cursor = IF anchors = {} THEN 1 ELSE CHOOSE i \in anchors : TRUE
    /\ left = cursor /\ done = {}
    /\ result = [i \in P |-> 0]
Sweep ==
    LET right == IF anchors = {} THEN cursor ELSE At(cursor,Nearest(cursor,1))
        a == IF cursor \in anchors THEN cursor ELSE left
    IN /\ done # P
       /\ left' = a
       /\ result' = [result EXCEPT ![cursor] = IF anchors = {} THEN 0 ELSE Blend(cursor,a,right)]
       /\ done' = done \cup {cursor}
       /\ cursor' = At(cursor,1)
       /\ UNCHANGED <<anchors,shifts>>
Next == Sweep \/ (done = P /\ UNCHANGED vars)
Correct ==
    /\ (done # P => cursor \notin done)
    /\ \A i \in done : result[i] = Reference(i)
========================================================================
