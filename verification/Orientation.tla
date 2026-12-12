-------------------------- MODULE Orientation --------------------------
EXTENDS Naturals
\* Compare destination-to-source sampling with the forward transform of
\* every original pixel, including single rows and columns.
VARIABLES w,h,o,x,y
Init ==
    /\ w \in 1..6 /\ h \in 1..6 /\ o \in 1..8
    /\ x \in 0..(w-1) /\ y \in 0..(h-1)
Next == UNCHANGED <<w,h,o,x,y>>
Dest == CASE o = 1 -> <<x,y>>
          [] o = 2 -> <<w-1-x,y>>
          [] o = 3 -> <<w-1-x,h-1-y>>
          [] o = 4 -> <<x,h-1-y>>
          [] o = 5 -> <<y,x>>
          [] o = 6 -> <<h-1-y,x>>
          [] o = 7 -> <<h-1-y,w-1-x>>
          [] o = 8 -> <<y,w-1-x>>
Width == IF o >= 5 THEN h ELSE w
Height == IF o >= 5 THEN w ELSE h
U == IF o \in {2,3,6,7} THEN Width-1-Dest[1] ELSE Dest[1]
V == IF o \in {3,4,7,8} THEN Height-1-Dest[2] ELSE Dest[2]
Correct ==
    /\ Dest[1] \in 0..(Width-1) /\ Dest[2] \in 0..(Height-1)
    /\ (IF o >= 5 THEN <<V,U>> ELSE <<U,V>>) = <<x,y>>
=======================================================================
