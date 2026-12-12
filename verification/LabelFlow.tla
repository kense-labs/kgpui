---------------------------- MODULE LabelFlow ----------------------------
EXTENDS Naturals, Sequences
\* Unit clusters, optional soft breaks, explicit separators and row limits.
CONSTANT N
VARIABLES input, width, cap, first, pos, split, rows, done, ellipsis
vars == <<input,width,cap,first,pos,split,rows,done,ellipsis>>
Init == /\ input \in [1..N -> {"word","soft","hard"}]
        /\ width \in 1..3 /\ cap \in 1..4
        /\ first = 1 /\ pos = 1 /\ split = 1 /\ rows = <<>>
        /\ done = FALSE /\ ellipsis = FALSE
Emit(stop,next,more) ==
    /\ rows' = Append(rows, <<first,stop>>)
    /\ first' = next /\ pos' = next /\ split' = next
    /\ done' = (~more \/ Len(rows') = cap)
    /\ ellipsis' = (done' /\ more)
Next ==
    IF done THEN UNCHANGED vars
    ELSE /\ UNCHANGED <<input,width,cap>>
         /\ IF pos > N THEN Emit(pos,pos,FALSE)
            ELSE IF input[pos] = "hard" THEN Emit(pos,pos+1,TRUE)
            ELSE IF pos - first >= width THEN
                LET end == IF split > first THEN split ELSE pos
                IN Emit(end,end,TRUE)
            ELSE /\ pos' = pos+1
                 /\ split' = IF input[pos] = "soft" THEN pos+1 ELSE split
                 /\ UNCHANGED <<first,rows,done,ellipsis>>
\* Independent search for the first mandatory break or last legal separator.
Max(S) == CHOOSE a \in S : \A b \in S : b <= a
Min(S) == CHOOSE a \in S : \A b \in S : b >= a
End(start) ==
    LET hard == Min({N+1} \cup {j \in start..N : input[j] = "hard"})
        soft == {j \in start..(start+width-1) : j <= N /\ input[j] = "soft"}
    IN IF hard <= start+width THEN hard
       ELSE IF soft = {} THEN start+width ELSE Max(soft)+1
After(stop) == IF stop <= N /\ input[stop] = "hard" THEN stop+1 ELSE stop
Ordered == \A k \in DOMAIN rows :
    /\ rows[k][1] = (IF k = 1 THEN 1 ELSE After(rows[k-1][2]))
    /\ rows[k][2] = End(rows[k][1])
Bounded == /\ Len(rows) <= cap
           /\ (done => (Len(rows) = cap \/ rows[Len(rows)][2] = N+1))
           /\ (done => ellipsis = (rows[Len(rows)][2] <= N))
=============================================================================
