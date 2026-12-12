--------------------------- MODULE Clusters ---------------------------
EXTENDS Naturals, Sequences
\* Zero-based byte offsets for an input with mixed UTF-8 scalar lengths.
Edges == <<0,1,3,7,10,11,13,14,15>>
N == Len(Edges)-1
VARIABLES run, pos, limit
vars == <<run,pos,limit>>
Init == /\ run = [i \in 1..N |-> <<Edges[i],Edges[i+1]>>]
        /\ pos = 1 /\ limit \in 1..N
\* A matched contextual rule may invoke a nested ligature that consumes
\* additional lookahead. The next cursor must still make progress.
Merge(at,k) ==
    /\ at \in pos..limit /\ k \in 2..(Len(run)-at+1)
    /\ run' = [j \in 1..(Len(run)-k+1) |->
        IF j < at THEN run[j]
        ELSE IF j = at THEN <<run[at][1],run[at+k-1][2]>>
        ELSE run[j+k-1]]
    /\ limit' = IF limit+1 >= pos+k THEN limit-k+1 ELSE pos-1
    /\ UNCHANGED pos
Advance == /\ pos <= Len(run)
           /\ pos' = IF limit < pos THEN pos+1 ELSE limit+1
           /\ limit' \in (pos'-1)..Len(run)
           /\ UNCHANGED run
Done == /\ pos > Len(run) /\ UNCHANGED vars
Next == Advance \/ Done \/ \E i,k \in 1..N : Merge(i,k)
Range == /\ pos \in 1..(Len(run)+1) /\ limit \in (pos-1)..Len(run)
Coverage == /\ run[1][1] = 0 /\ run[Len(run)][2] = Edges[N+1]
            /\ \A i \in 1..Len(run) :
                /\ run[i][1] < run[i][2]
                /\ run[i][2] \in {Edges[j] : j \in 2..(N+1)}
                /\ i = 1 \/ run[i-1][2] = run[i][1]
=======================================================================
