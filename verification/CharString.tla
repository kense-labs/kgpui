------------------------- MODULE CharString -------------------------
EXTENDS Integers, Sequences
\* The active program has a private end cursor. Calls save the caller's
\* continuation, including its exact end. CFF2 can return at that boundary.
VARIABLES wide, stack, pc, limit, fuel, status, published
vars == <<wide, stack, pc, limit, fuel, status, published>>
Init ==
    /\ wide \in BOOLEAN /\ stack = <<>> /\ pc = 0 /\ limit = 3
    /\ fuel = 8 /\ status = "run" /\ published = "old"
Reject ==
    /\ status' = "error"
    /\ UNCHANGED <<stack,pc,limit,published>>
Commit ==
    /\ status' = "done" /\ published' = "new"
    /\ UNCHANGED <<stack,pc,limit>>
Return ==
    IF Len(stack) = 0 THEN (IF wide /\ pc = limit THEN Commit ELSE Reject)
    ELSE /\ pc' = Head(stack)[1] /\ limit' = Head(stack)[2]
         /\ stack' = Tail(stack)
         /\ UNCHANGED <<status,published>>
Call ==
    IF Len(stack) = 2 THEN Reject
    ELSE /\ stack' = << <<pc+1, limit>> >> \o stack
         /\ pc' = 10 /\ limit' = 12
         /\ UNCHANGED <<status,published>>
Read ==
    \E size \in {1,2,5} :
        IF pc+size > limit THEN Reject
        ELSE /\ pc' = pc+size /\ UNCHANGED <<stack,limit,status,published>>
Step ==
    /\ status = "run" /\ UNCHANGED wide
    /\ fuel' = fuel-1
    /\ IF fuel = 0 THEN Reject
       ELSE IF pc = limit THEN (IF wide THEN Return ELSE Reject)
       ELSE Read \/ Call \/ Return \/ (IF wide THEN Reject ELSE Commit)
Next == Step \/ (status # "run" /\ UNCHANGED vars)
Bounded ==
    /\ Len(stack) <= 2 /\ fuel >= -1
    /\ IF Len(stack) = 0 THEN limit = 3 /\ pc \in 0..3 ELSE limit = 12 /\ pc \in 10..12
    /\ \A i \in 1..Len(stack) :
          IF i = Len(stack) THEN stack[i][2] = 3 /\ stack[i][1] \in 1..3
          ELSE stack[i][2] = 12 /\ stack[i][1] \in 11..12
    /\ (published = "new") = (status = "done")
    /\ (wide /\ status = "done") => (pc = 3 /\ Len(stack) = 0)
========================================================================
