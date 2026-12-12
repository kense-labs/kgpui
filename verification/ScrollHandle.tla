----------------------------- MODULE ScrollHandle -----------------------------
EXTENDS Integers
\* Unit rows in a two-row viewport. -1 denotes a detached owner.
VARIABLES rows, offset, pending, old, command, result
vars == <<rows,offset,pending,old,command,result>>
Limit(n) == IF n > 2 THEN n-2 ELSE 0
Clamp(x,n) == IF x < 0 THEN 0 ELSE IF x > Limit(n) THEN Limit(n) ELSE x
NoCommand == -3
GoTop == -2
GoEnd == -1
Requests == {GoTop,GoEnd,0,1,2,3}
Snapshot == <<rows,offset,pending>>
Init == /\ rows = -1 /\ offset = 0 /\ pending = NoCommand
        /\ old = <<-1,0,NoCommand>> /\ command = NoCommand /\ result = "init"
Queue(q) == /\ old' = Snapshot /\ pending' = q /\ command' = q /\ result' = "queue"
            /\ UNCHANGED <<rows,offset>>
Missing(n,q) == n = -1 \/ (q \in 0..3 /\ q >= n)
Apply(q,n,x) == CASE q = NoCommand \/ Missing(n,q) -> x
                    [] q = GoEnd -> Limit(n)
                    [] q = GoTop -> 0
                    [] OTHER -> IF q < x THEN q ELSE IF q >= x+2 THEN q-1 ELSE x
Layout(n) ==
    /\ old' = Snapshot /\ command' = pending /\ rows' = n /\ result' = "layout"
    /\ pending' = IF (rows >= 0 /\ n = -1) \/ ~Missing(n,pending) THEN NoCommand ELSE pending
    /\ offset' = Clamp(Apply(pending,n,Clamp(offset,n)),n)
Reject == /\ old' = Snapshot /\ command' = pending /\ result' = "reject"
          /\ UNCHANGED <<rows,offset,pending>>
Next == (\E q \in Requests : Queue(q)) \/ (\E n \in -1..4 : Layout(n)) \/ Reject
Correct ==
    /\ offset \in 0..Limit(rows)
    /\ (result = "reject" => Snapshot = old)
    /\ (result = "queue" => pending = command /\ offset = old[2] /\ rows = old[1])
    /\ (result = "layout" =>
       /\ (rows = -1 /\ old[1] >= 0 => pending = NoCommand)
       /\ (rows = -1 /\ old[1] = -1 => pending = old[3])
       /\ (rows >= 0 =>
          /\ (command = GoEnd => offset = Limit(rows))
          /\ (command = GoTop => offset = 0)
          /\ (command \in 0..3 /\ command < rows => offset <= command /\ command < offset+2)
          /\ pending = IF command \in 0..3 /\ command >= rows THEN command ELSE NoCommand))
===============================================================================
