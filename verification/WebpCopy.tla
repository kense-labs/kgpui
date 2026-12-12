------------------------- MODULE WebpCopy -------------------------
EXTENDS Naturals, Sequences
\* A back-reference may consume pixels written earlier in the same run.
\* Compare forward copying with periodic repetition of the original suffix.
VARIABLES seed, distance, out
Init ==
    /\ seed \in [1..5 -> 0..2] /\ distance \in 1..5
    /\ out = seed
Next ==
    /\ UNCHANGED <<seed, distance>>
    /\ out' = IF Len(out) < 16 THEN Append(out, out[Len(out)+1-distance]) ELSE out
Correct ==
    /\ SubSeq(out,1,5) = seed
    /\ \A i \in 6..Len(out) : out[i] = seed[6-distance+((i-6)%distance)]
===================================================================
