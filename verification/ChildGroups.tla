-------------------------- MODULE ChildGroups --------------------------
EXTENDS Naturals, Sequences
\* One-based record indices. A panel at 2 lives under a window at 1.
\* Model two callback iterations and an optional nested group in each.
\* Check the compact (parent, first) representation against explicit
\* sets of writable parents, grown independently on every append.
VARIABLES draft, live, iteration, parent, first, allowed, outer, phase
vars == <<draft,live,iteration,parent,first,allowed,outer,phase>>
Previous == <<0,1,2>>
Init == /\ draft = <<0,1>> /\ live = Previous /\ iteration = 1
        /\ parent = 2 /\ first = 3 /\ allowed = {2}
        /\ outer = <<>> /\ phase = "open"
Accept(p) == p = parent \/ p >= first
AppendAt(p) ==
    /\ Len(draft) < 6 /\ Accept(p)
    /\ draft' = Append(draft,p)
    /\ allowed' = allowed \cup {Len(draft)+1}
    /\ outer' = IF outer = <<>> THEN outer
                ELSE <<outer[1],outer[2],outer[3] \cup {Len(draft)+1}>>
    /\ UNCHANGED <<live,iteration,parent,first,phase>>
Enter(p) ==
    /\ outer = <<>> /\ Accept(p)
    /\ outer' = <<parent,first,allowed>> /\ allowed' = {p}
    /\ parent' = p /\ first' = Len(draft)+1
    /\ UNCHANGED <<draft,live,iteration,phase>>
Leave ==
    /\ outer # <<>> /\ parent' = outer[1] /\ first' = outer[2]
    /\ allowed' = outer[3] /\ outer' = <<>>
    /\ UNCHANGED <<draft,live,iteration,phase>>
Advance ==
    /\ outer = <<>> /\ iteration = 1
    /\ iteration' = 2 /\ first' = Len(draft)+1 /\ allowed' = {2}
    /\ UNCHANGED <<draft,live,parent,outer,phase>>
Reject(p) ==
    /\ ~Accept(p) /\ phase' = "failed"
    /\ UNCHANGED <<draft,live,iteration,parent,first,allowed,outer>>
Commit ==
    /\ outer = <<>> /\ iteration = 2 /\ phase' = "committed"
    /\ live' = draft
    /\ UNCHANGED <<draft,iteration,parent,first,allowed,outer>>
Next == (phase = "open" /\
          ((\E p \in DOMAIN draft : AppendAt(p) \/ Enter(p) \/ Reject(p))
           \/ Leave \/ Advance \/ Commit)) \/ UNCHANGED vars
Scope == {p \in DOMAIN draft : Accept(p)} = allowed
Ordered == \A i \in 2..Len(draft) : draft[i] \in 1..(i-1)
Atomic == live = (IF phase = "committed" THEN draft ELSE Previous)
========================================================================
