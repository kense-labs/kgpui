---------------------------- MODULE RoutedInput ----------------------------
EXTENDS Naturals, Sequences
\* Three nested targets. An active modal excludes the outer node.
\* A release goes to the captured leaf even when the pointer moved away.
VARIABLES modal, inside, visited, stopped, denied, prevented, done, capture, clicks
vars == <<modal,inside,visited,stopped,denied,prevented,done,capture,clicks>>
Path == IF modal THEN <<2,3>> ELSE <<1,2,3>>
Init == /\ modal \in BOOLEAN /\ inside \in BOOLEAN
        /\ visited = <<>> /\ stopped = 0 /\ denied = {}
        /\ prevented = FALSE /\ done = FALSE /\ capture = 3 /\ clicks = 0
i == Len(visited)+1
Ready == stopped # 0 \/ i > 2*Len(Path)
Visit(stop, cancel) ==
    /\ ~done /\ ~Ready
    /\ LET next == IF i <= Len(Path) THEN <<"C", Path[i]>>
                   ELSE <<"B", Path[2*Len(Path)-i+1]>>
       IN visited' = Append(visited,next)
    /\ stopped' = IF stop THEN i ELSE 0
    /\ denied' = IF cancel THEN denied \cup {i} ELSE denied
    /\ prevented' = (prevented \/ cancel)
    /\ UNCHANGED <<modal,inside,done,capture,clicks>>
Release == /\ ~done /\ Ready /\ done' = TRUE /\ capture' = 0
           /\ clicks' = IF inside /\ ~prevented THEN 1 ELSE 0
           /\ UNCHANGED <<modal,inside,visited,stopped,denied,prevented>>
Next == (\E s,p \in BOOLEAN : Visit(s,p)) \/ Release \/ (done /\ UNCHANGED vars)
Expected == (IF modal THEN <<>> ELSE <<<<"C",1>>>>)
            \o <<<<"C",2>>,<<"C",3>>,<<"B",3>>,<<"B",2>>>>
            \o (IF modal THEN <<>> ELSE <<<<"B",1>>>>)
Correct == /\ visited = SubSeq(Expected,1,Len(visited))
           /\ (stopped # 0 => stopped = Len(visited))
           /\ (prevented <=> denied # {})
           /\ (done => (visited = Expected \/ stopped > 0))
           /\ capture = IF done THEN 0 ELSE 3
           /\ clicks = IF done /\ inside /\ denied = {} THEN 1 ELSE 0
============================================================================
