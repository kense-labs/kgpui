--------------------------- MODULE TiffTiles ---------------------------
EXTENDS Naturals, FiniteSets
\* Walk a planar directory in storage order. Check that clipped border
\* tiles write each sample once and never mix channels or rows.
VARIABLES w,h,tw,th,n,part,seen
Cols == ((w-1) \div tw)+1
Rows == ((h-1) \div th)+1
Total == Cols*Rows*n
Samples == (0..(w-1)) \X (0..(h-1)) \X (0..(n-1))
Patch ==
    LET x == (part%Cols)*tw
        y == ((part \div Cols)%Rows)*th
        channel == part \div (Cols*Rows)
    IN ((x..(x+tw-1) \cap 0..(w-1)) \X (y..(y+th-1) \cap 0..(h-1)) \X {channel})
Init ==
    /\ w \in 1..5 /\ h \in 1..4 /\ tw \in 1..4 /\ th \in 1..3
    /\ n \in {1,3,4} /\ part = 0 /\ seen = {}
Next ==
    IF part=Total THEN UNCHANGED <<w,h,tw,th,n,part,seen>>
    ELSE /\ seen' = seen \cup Patch /\ part' = part+1
         /\ UNCHANGED <<w,h,tw,th,n>>
Correct ==
    /\ seen \subseteq Samples
    /\ IF part=Total THEN seen=Samples
       ELSE /\ Patch # {} /\ seen \cap Patch = {}
            /\ \A s \in Patch :
                 (s[3]*Rows+(s[2] \div th))*Cols+(s[1] \div tw) = part
========================================================================
