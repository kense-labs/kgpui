------------------------------ MODULE Atlas ------------------------------
EXTENDS Naturals
\* One tile per page forces replacement under pressure. A queued draw
\* snapshots the glyph it expects to find when the frame is submitted.
Pages == 1..2
Glyphs == 1..3
VARIABLES contents, queued, pinned, pending
vars == <<contents,queued,pinned,pending>>
Empty == [p \in Pages |-> 0]
Init == /\ contents = Empty /\ queued = Empty /\ pinned = {} /\ pending = 0
Hit(p) == /\ pending = 0 /\ contents[p] # 0
          /\ queued' = [queued EXCEPT ![p] = contents[p]]
          /\ pinned' = pinned \cup {p}
          /\ UNCHANGED <<contents,pending>>
Reserve(p) == /\ pending = 0 /\ p \notin pinned
              /\ pending' = p /\ contents' = [contents EXCEPT ![p] = 0]
              /\ UNCHANGED <<queued,pinned>>
Commit(g) == /\ pending # 0
             /\ contents' = [contents EXCEPT ![pending] = g]
             /\ queued' = [queued EXCEPT ![pending] = g]
             /\ pinned' = pinned \cup {pending} /\ pending' = 0
Fail == /\ pending # 0 /\ pending' = 0
        /\ UNCHANGED <<contents,queued,pinned>>
Submit == /\ pending = 0 /\ queued' = Empty /\ pinned' = {}
          /\ contents' \in {contents,Empty} /\ UNCHANGED pending
Next == (\E p \in Pages : Hit(p) \/ Reserve(p)) \/ (\E g \in Glyphs : Commit(g)) \/ Fail \/ Submit
Stable == \A p \in Pages : queued[p] # 0 => contents[p] = queued[p]
Unpublished == pending # 0 => contents[pending] = 0
==========================================================================
