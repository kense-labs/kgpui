--------------------- MODULE DeferredOverlay ---------------------
EXTENDS Naturals, Sequences, FiniteSets

\* Tree: root 1 with children 2, 3.
\* Node 2 has deferred children 4 (high prio), 5 (low prio).
\* Node 5 has nested deferred child 6 (medium or zero prio) and plain child 7.
\* Node 3 has deferred child 8 (same prio as 5).
Nodes == 1..8
Parent == [n \in Nodes |->
    IF n = 1 THEN 0
    ELSE IF n \in {2, 3} THEN 1
    ELSE IF n \in {4, 5} THEN 2
    ELSE IF n \in {6, 7} THEN 5
    ELSE 3]
Children(n) ==
    IF n = 1 THEN <<2, 3>>
    ELSE IF n = 2 THEN <<4, 5>>
    ELSE IF n = 5 THEN <<6, 7>>
    ELSE IF n = 3 THEN <<8>>
    ELSE <<>>
IsDeferred == [n \in Nodes |-> n \in {4, 5, 6, 8}]
PrioChoices == {0, 1, 2}

VARIABLES hidden, prio, order, pending, nextSeq, done, phase

vars == <<hidden, prio, order, pending, nextSeq, done, phase>>

RECURSIVE HasHiddenAncestor(_, _)
HasHiddenAncestor(n, h) ==
    IF n = 0 THEN FALSE
    ELSE (n \in h) \/ HasHiddenAncestor(Parent[n], h)

Visible(n, h) == ~HasHiddenAncestor(n, h)

\* Collect non-deferred subtree of root in preorder, postponing visible deferred descendants.
RECURSIVE Walk(_, _, _, _, _)
Walk(list, root, h, p, s) ==
    IF list = <<>> THEN [ord |-> <<>>, pend |-> <<>>, seq |-> s]
    ELSE
        LET n == Head(list)
            rest == Tail(list)
        IN IF n \in h THEN Walk(rest, root, h, p, s)
           ELSE IF n # root /\ IsDeferred[n] THEN
                LET r == Walk(rest, root, h, p, s + 1)
                IN [ord |-> r.ord,
                    pend |-> <<[node |-> n, prio |-> p[n], seq |-> s]>> \o r.pend,
                    seq |-> r.seq]
           ELSE
                LET sub == Walk(Children(n), root, h, p, s)
                    r == Walk(rest, root, h, p, sub.seq)
                IN [ord |-> (<<n>> \o sub.ord) \o r.ord,
                    pend |-> sub.pend \o r.pend,
                    seq |-> r.seq]

Better(a, b) ==
    a.prio < b.prio \/ (a.prio = b.prio /\ a.seq < b.seq)

Init ==
    /\ hidden \in SUBSET {2, 3, 5, 6}
    /\ prio \in [Nodes -> PrioChoices]
    /\ order = <<>>
    /\ pending = {}
    /\ nextSeq = 0
    /\ done = FALSE
    /\ phase = 0

BasePass ==
    /\ phase = 0
    /\ LET res == Walk(<<1>>, 1, hidden, prio, 0)
       IN /\ order' = res.ord
          /\ pending' = {res.pend[i] : i \in 1..Len(res.pend)}
          /\ nextSeq' = res.seq
          /\ phase' = 1
          /\ done' = (Len(res.pend) = 0)
    /\ UNCHANGED <<hidden, prio>>

DeferredStep ==
    /\ phase = 1
    /\ pending # {}
    /\ LET best == CHOOSE x \in pending : \A y \in pending : x = y \/ Better(x, y)
           res == Walk(<<best.node>>, best.node, hidden, prio, nextSeq)
           added == {res.pend[i] : i \in 1..Len(res.pend)}
       IN /\ order' = order \o res.ord
          /\ pending' = (pending \ {best}) \cup added
          /\ nextSeq' = res.seq
          /\ done' = ((pending \ {best}) \cup added = {})
    /\ UNCHANGED <<hidden, prio, phase>>

Finish ==
    /\ done
    /\ UNCHANGED vars

Next == BasePass \/ DeferredStep \/ Finish

Pos(n) == CHOOSE i \in 1..Len(order) : order[i] = n

NoDuplicates ==
    \A i, j \in 1..Len(order) : i # j => order[i] # order[j]

NoHiddenEmitted ==
    \A i \in 1..Len(order) : Visible(order[i], hidden)

ParentBeforeChild ==
    \A i \in 1..Len(order) :
        Parent[order[i]] # 0 =>
            (\E j \in 1..(i - 1) : order[j] = Parent[order[i]])

CompleteWhenDone ==
    done => (\A n \in Nodes : Visible(n, hidden) <=> (\E i \in 1..Len(order) : order[i] = n))

BaseBeforeDeferred ==
    done =>
        (\A i, j \in 1..Len(order) :
            (~IsDeferred[order[i]] /\ Parent[order[i]] \in {0, 1} /\ IsDeferred[order[j]]) => i < j)

=================================================================
