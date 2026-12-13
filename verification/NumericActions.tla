--------------------------- MODULE NumericActions ---------------------------
EXTENDS Integers, Sequences
\* A slider starts at two and has five discrete positions. A native
\* request can move one step or set either out-of-range endpoint.
VARIABLES queue, expected, value, fresh, consumed, commits
vars == <<queue,expected,value,fresh,consumed,commits>>
Ops == {"up","down","low","high"}
Init == /\ queue = <<>> /\ expected = 2 /\ value = 2
        /\ fresh = TRUE /\ consumed = FALSE /\ commits = 0
Receive(op) ==
    /\ ~consumed /\ fresh /\ Len(queue) < 4
    /\ queue' = Append(queue,op)
    /\ expected' = CASE op = "up" -> IF expected < 4 THEN expected+1 ELSE 4
                     [] op = "down" -> IF expected > 0 THEN expected-1 ELSE 0
                     [] op = "low" -> 0
                     [] OTHER -> 4
    /\ UNCHANGED <<value,fresh,consumed,commits>>
Replace ==
    /\ fresh /\ ~consumed
    /\ value' \in 0..4 /\ fresh' = FALSE
    /\ expected' = value' /\ UNCHANGED <<queue,consumed,commits>>
Step(n,op) ==
    LET proposed == CASE op = "up" -> n+1 [] op = "down" -> n-1
                      [] op = "low" -> 0-9 [] OTHER -> 9
    IN IF proposed < 0 THEN 0 ELSE IF proposed > 4 THEN 4 ELSE proposed
RECURSIVE Apply(_,_)
Apply(n,q) == IF q = <<>> THEN n ELSE Apply(Step(n,Head(q)),Tail(q))
Drain ==
    /\ Len(queue) > 0
    /\ value' = IF fresh THEN Apply(value,queue) ELSE value
    /\ commits' = IF fresh /\ value' # value THEN commits+1 ELSE commits
    /\ queue' = <<>> /\ consumed' = TRUE
    /\ UNCHANGED <<fresh,expected>>
Next == (\E op \in Ops : Receive(op)) \/ Replace \/ Drain \/ UNCHANGED vars
Bounded == value \in 0..4
Once == commits <= 1 /\ (consumed => queue = <<>>)
Ordered == (consumed /\ fresh) => (value = expected /\ (commits = 1 <=> expected # 2))
Stale == ~fresh => (commits = 0 /\ value = expected)
=============================================================================
