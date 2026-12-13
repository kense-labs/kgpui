------------------------- MODULE ViewEvents -------------------------
EXTENDS Naturals, Sequences
\* A listener captures source, target, attachment revision, owner and token.
\* Replacing any one invalidates its pending requests. A nested write
\* during a callback supersedes its tentative result.
VARIABLES live, writes, queue, active, before, dirty, commits, ok
vars == <<live,writes,queue,active,before,dirty,commits,ok>>
Ids == {"source","model","revision","window","token"}
Init == /\ live = Ids /\ writes = 0 /\ queue = 2 /\ active = FALSE
        /\ before = 0 /\ dirty = FALSE /\ commits = 0 /\ ok = TRUE
Invalidate ==
    /\ \E id \in live : live' = live \ {id}
    /\ UNCHANGED <<writes,queue,active,before,dirty,commits,ok>>
NestedWrite ==
    /\ active /\ writes < 3 /\ writes' = writes+1
    /\ UNCHANGED <<live,queue,active,before,dirty,commits,ok>>
Begin ==
    /\ ~active /\ queue > 0 /\ queue' = queue-1
    /\ active' = (live = Ids) /\ before' = writes
    /\ ok' = (ok /\ (~active' \/ live = Ids))
    /\ UNCHANGED <<live,writes,dirty,commits>>
Finish ==
    /\ active /\ active' = FALSE
    /\ LET accept == "source" \in live /\ "model" \in live
                     /\ "revision" \in live /\ "window" \in live
                     /\ "token" \in live /\ writes = before
           expected == live = Ids /\ before = writes
       IN /\ commits' = IF accept THEN commits+1 ELSE commits
          /\ writes' = IF accept THEN writes+1 ELSE writes
          /\ dirty' = (dirty \/ accept)
          /\ ok' = (ok /\ (accept = expected))
    /\ UNCHANGED <<live,queue,before>>
TakeFrame ==
    /\ dirty /\ dirty' = FALSE
    /\ UNCHANGED <<live,writes,queue,active,before,commits,ok>>
Next == Invalidate \/ NestedWrite \/ Begin \/ Finish \/ TakeFrame \/ UNCHANGED vars
OnlyLive == ok
Once == commits + queue + (IF active THEN 1 ELSE 0) <= 2
Repaint == [][(commits' > commits => dirty') /\ (~dirty /\ dirty' => commits' > commits)]_vars
=====================================================================
