---------------------- MODULE JpegRefinement ----------------------
EXTENDS Integers, FiniteSets
\* A refinement symbol skips zero coefficients, correcting the nonzero
\* ones it passes, then inserts a signed unit. Compare with zero ranks
\* in the original band. Runs longer than the band must be rejected.
VARIABLES band, bits, run, unit, at, left, out, done
vars == <<band,bits,run,unit,at,left,out,done>>
Index == 1..4
Zeros(i) == Cardinality({j \in 1..(i-1) : band[j] = 0})
Init ==
    /\ band \in [Index -> {-2,0,2}]
    /\ bits \in [Index -> 0..1]
    /\ run \in 0..4 /\ unit \in {-1,1}
    /\ at = 1 /\ left = run /\ out = band /\ done = FALSE
Read ==
    /\ UNCHANGED <<band,bits,run,unit>>
    /\ at' = at + 1
    /\ done' = (band[at] = 0 /\ left = 0)
    /\ left' = IF band[at] = 0 /\ left > 0 THEN left - 1 ELSE left
    /\ out' = [out EXCEPT ![at] =
          IF done' THEN unit ELSE IF @ = 0 THEN 0
          ELSE IF @ > 0 THEN @ + bits[at] ELSE @ - bits[at]]
Next == IF at > 4 \/ done THEN UNCHANGED vars ELSE Read
Correct ==
    /\ done = (Zeros(at) > run)
    /\ (done \/ left = run - Zeros(at))
    /\ \A i \in Index :
        out[i] = CASE i >= at -> band[i]
                   [] band[i] = 0 -> IF Zeros(i) = run THEN unit ELSE 0
                   [] OTHER -> (band[i] * (2 + bits[i])) \div 2
==================================================================
