------------------------- MODULE WebpPalette -------------------------
EXTENDS Naturals, Sequences
\* Distinct symbols model original packed cells. A write replaces a cell
\* with its expanded palette index. Each row includes its own padding.
VARIABLES w,h,pack,left,buf
Stride == ((w-1) \div pack)+1
Source(i) == (i \div w)*Stride+((i%w) \div pack)
Init ==
    /\ w \in 1..13 /\ h \in 1..4 /\ pack \in {1,2,4,8}
    /\ left = w*h
    /\ buf = [i \in 0..(w*h-1) |-> IF i < h*Stride THEN i ELSE 0]
Expand ==
    /\ left' = left-1
    /\ buf' = [buf EXCEPT ![left-1] = <<buf[Source(left-1)],((left-1)%w)%pack>>]
    /\ UNCHANGED <<w,h,pack>>
Next == IF left > 0 THEN Expand ELSE UNCHANGED <<w,h,pack,left,buf>>
Correct ==
    /\ \A i \in 0..(left-1) : Source(i) \in DOMAIN buf /\ buf[Source(i)] = Source(i)
    \* Reconstruct the original x coordinate from the cell and slot,
    \* independently of the division used to choose the cell.
    /\ \A i \in left..(w*h-1) :
        LET row == i \div w
            cells == (w+pack-1) \div pack
            offset == buf[i][1] - row*cells
        IN /\ buf[i][2] \in 0..(pack-1)
           /\ offset*pack + buf[i][2] = i-row*w
======================================================================
