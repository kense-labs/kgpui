---------------------------- MODULE BitmapRows ----------------------------
EXTENDS Naturals
\* Each scanline starts on a four-byte boundary. The implementation
\* walks storage order and may reverse the destination row.
VARIABLES w,h,bits,top,y
Init ==
    /\ w \in 1..35 /\ h \in 1..5 /\ bits \in {1,2,4,8,16,24,32}
    /\ top \in BOOLEAN /\ y \in 0..(h-1)
Next == UNCHANGED <<w,h,bits,top,y>>
Stride == ((w*bits+31) \div 32)*4
Row == IF top THEN y ELSE h-1-y
Correct ==
    /\ Stride % 4 = 0 /\ Stride*8 >= w*bits /\ Stride*8 < w*bits+32
    /\ Row \in 0..(h-1)
    /\ (IF top THEN Row ELSE h-1-Row) = y
    /\ \A x \in 0..(w-1) :
        LET src == y*Stride+((x*bits) \div 8)
            dst == 4*(Row*w+x)
        IN /\ src+((bits+7) \div 8) <= (y+1)*Stride
           /\ dst+4 <= w*h*4
           /\ IF bits <= 8 THEN
                 LET shift == 8-bits-((x*bits)%8)
                 IN /\ shift >= 0 /\ 8*(src-y*Stride)+8-shift-bits = x*bits
              ELSE TRUE
==========================================================================
