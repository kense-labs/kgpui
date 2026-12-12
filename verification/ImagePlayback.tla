------------------------- MODULE ImagePlayback -------------------------
EXTENDS Integers, Sequences
\* Delays of 1, 2, 3 and 4 ticks. Compare direct seek against sequential
\* advancement for every wake up to tick 24, with zero to two repeats.
VARIABLES plays, time, frame, stop, cycle
vars == <<plays,time,frame,stop,cycle>>
Init == /\ plays \in 0..3 /\ time = 0 /\ frame = 1 /\ stop = 1 /\ cycle = 1
Final == plays # 0 /\ cycle = plays /\ frame = 4
Step ==
    /\ time < 24 /\ time' = time + 1 /\ UNCHANGED plays
    /\ IF time' < stop \/ Final THEN UNCHANGED <<frame,stop,cycle>>
       ELSE /\ frame' = IF frame = 4 THEN 1 ELSE frame + 1
            /\ cycle' = IF frame = 4 THEN cycle + 1 ELSE cycle
            /\ stop' = stop + frame'
Next == Step \/ (time = 24 /\ UNCHANGED vars)
Phase == time % 10
Index == IF plays # 0 /\ time \div 10 >= plays THEN 4
         ELSE IF Phase < 3 THEN (IF Phase < 1 THEN 1 ELSE 2)
         ELSE IF Phase < 6 THEN 3 ELSE 4
Wait == IF plays # 0 /\ time \div 10 >= plays - 1 /\ Index = 4 THEN -1
        ELSE <<1,3,6,10>>[Index] - Phase
Correct == /\ frame = Index
           /\ Wait = IF Final THEN -1 ELSE stop - time
========================================================================
