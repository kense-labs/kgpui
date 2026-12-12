---------------------------- MODULE Surfaces ----------------------------
EXTENDS Naturals
\* Two logical slots each support two generations. Closing a logical
\* window can precede the renderer noticing the lost ownership.
Slots == 1..2
VARIABLES gen, live, child, drawing, cached, stale, lost
vars == <<gen,live,child,drawing,cached,stale,lost>>
Init == /\ gen = [s \in Slots |-> 0] /\ live = {}
        /\ child = gen /\ drawing = {} /\ cached = {}
        /\ stale = FALSE /\ lost = FALSE
Bound(s) == s \in live /\ child[s] = gen[s]
Open(s) ==
    /\ s \notin live /\ gen[s] < 2
    /\ gen' = [gen EXCEPT ![s] = @+1] /\ live' = live \cup {s}
    /\ child' = IF child[s] = 0 THEN [child EXCEPT ![s] = gen'[s]] ELSE child
    /\ UNCHANGED <<drawing,cached,stale,lost>>
Retire(s) ==
    /\ s \in live /\ live' = live \ {s}
    /\ UNCHANGED <<gen,child,drawing,cached,stale,lost>>
Begin(s) ==
    /\ Bound(s) /\ s \notin drawing /\ drawing' = drawing \cup {s}
    /\ UNCHANGED <<gen,live,child,cached,stale,lost>>
Finish(s,replay) ==
    /\ s \in drawing /\ Bound(s) /\ (~replay \/ s \in cached)
    /\ stale' = (stale \/ child[s] # gen[s] \/ s \notin live \/ (replay /\ s \notin cached))
    /\ cached' = cached \cup {s} /\ drawing' = drawing \ {s}
    /\ UNCHANGED <<gen,live,child,lost>>
Disconnect(s) ==
    /\ child[s] # 0 /\ child' = [child EXCEPT ![s] = 0]
    /\ live' = IF Bound(s) THEN live \ {s} ELSE live
    /\ lost' = (lost \/ \E t \in live : t \notin live' /\ (t # s \/ child[s] # gen[s]))
    /\ drawing' = drawing \ {s} /\ cached' = cached \ {s}
    /\ UNCHANGED <<gen,stale>>
Next == \/ \E s \in Slots : Open(s) \/ Retire(s) \/ Begin(s) \/ Disconnect(s)
                             \/ Finish(s,TRUE) \/ Finish(s,FALSE)
        \/ UNCHANGED vars
NoStaleDraw == ~stale
OnlyOwnerClosed == ~lost
ChildOwnsFrame == \A s \in drawing \cup cached : child[s] # 0
=========================================================================
