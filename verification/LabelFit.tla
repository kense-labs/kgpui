---------------------------- MODULE LabelFit ----------------------------
EXTENDS Naturals
\* A candidate index denotes an entire grapheme prefix plus the ellipsis.
\* Width can decrease after substitutions. Require a fitting prefix and
\* progress even then, and maximal retention for monotone widths.
VARIABLES fits, lo, hi, remaining
vars == <<fits,lo,hi,remaining>>
N == 10
Init == /\ fits \in SUBSET (0..(N-1))
        /\ 0 \in fits
        /\ lo = 0 /\ hi = N /\ remaining = 4
Search ==
    /\ lo+1 < hi
    /\ LET mid == (lo+hi) \div 2
       IN /\ lo' = IF mid \in fits THEN mid ELSE lo
          /\ hi' = IF mid \in fits THEN hi ELSE mid
    /\ remaining' = remaining-1
    /\ UNCHANGED fits
Done == /\ lo+1 = hi /\ UNCHANGED vars
Next == Search \/ Done
Fits == lo \in fits /\ hi \notin fits /\ lo < hi /\ hi <= N
Progress == remaining \in 0..4 /\ (remaining = 0 => lo+1 = hi)
Monotone == \A i \in fits : 0..i \subseteq fits
Optimal == (Monotone /\ lo+1 = hi) => (\A i \in fits : i <= lo)
==========================================================================
