--------------------- MODULE ActionDispatch ---------------------
EXTENDS Naturals, Sequences

\* Path of length 3 from outer (1) to inner (3), with optional scope boundary,
\* per-node disabled flags, and capture/bubble stop flags.
Path == <<1, 2, 3>>
Nodes == 1..3

VARIABLES scopeIdx, disabled, stopCap, stopBub, trace, stopped, done

vars == <<scopeIdx, disabled, stopCap, stopBub, trace, stopped, done>>

ActiveNodes(s) == s..3

Init ==
    /\ scopeIdx \in 1..3
    /\ disabled \in SUBSET Nodes
    /\ stopCap \in SUBSET Nodes
    /\ stopBub \in SUBSET Nodes
    /\ trace = <<>>
    /\ stopped = FALSE
    /\ done = FALSE

RECURSIVE RunCapture(_, _, _, _)
RunCapture(idx, d, sc, acc) ==
    IF idx > 3 THEN [tr |-> acc, st |-> FALSE]
    ELSE IF idx \in d THEN RunCapture(idx + 1, d, sc, acc)
    ELSE LET next == Append(acc, <<0, idx>>)
         IN IF idx \in sc THEN [tr |-> next, st |-> TRUE]
            ELSE RunCapture(idx + 1, d, sc, next)

RECURSIVE RunBubble(_, _, _, _, _)
RunBubble(idx, lo, d, sb, acc) ==
    IF idx < lo THEN [tr |-> acc, st |-> FALSE]
    ELSE IF idx \in d THEN RunBubble(idx - 1, lo, d, sb, acc)
    ELSE LET next == Append(acc, <<1, idx>>)
         IN IF idx \in sb THEN [tr |-> next, st |-> TRUE]
            ELSE RunBubble(idx - 1, lo, d, sb, next)

Dispatch ==
    /\ ~done
    /\ LET cap == RunCapture(scopeIdx, disabled, stopCap, <<>>)
       IN IF cap.st THEN
            /\ trace' = cap.tr
            /\ stopped' = TRUE
            /\ done' = TRUE
          ELSE
            LET bub == RunBubble(3, scopeIdx, disabled, stopBub, cap.tr)
            IN /\ trace' = bub.tr
               /\ stopped' = bub.st
               /\ done' = TRUE
    /\ UNCHANGED <<scopeIdx, disabled, stopCap, stopBub>>

Finish == done /\ UNCHANGED vars

Next == Dispatch \/ Finish

NoDisabledInvoked ==
    \A i \in 1..Len(trace) : trace[i][2] \notin disabled

RespectsScope ==
    \A i \in 1..Len(trace) : trace[i][2] >= scopeIdx

CaptureBeforeBubble ==
    \A i, j \in 1..Len(trace) :
        (i < j) =>
            (trace[i][1] < trace[j][1]
             \/ (trace[i][1] = 0 /\ trace[j][1] = 0 /\ trace[i][2] < trace[j][2])
             \/ (trace[i][1] = 1 /\ trace[j][1] = 1 /\ trace[i][2] > trace[j][2]))

StopTerminates ==
    done =>
        (stopped <=> (\E i \in 1..Len(trace) :
            (trace[i][1] = 0 /\ trace[i][2] \in stopCap)
            \/ (trace[i][1] = 1 /\ trace[i][2] \in stopBub)))
        /\ (\A i \in 1..Len(trace) :
            ((trace[i][1] = 0 /\ trace[i][2] \in stopCap)
             \/ (trace[i][1] = 1 /\ trace[i][2] \in stopBub)) => i = Len(trace))

=================================================================
