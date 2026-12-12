----------------------------- MODULE Dock -----------------------------
EXTENDS Naturals, Sequences
Channels == {"main", "dock"}
VARIABLES history, live, pending, delegate
vars == <<history,live,pending,delegate>>
Init == /\ history = <<>>
        /\ live = [c \in Channels |-> 0]
        /\ pending = [c \in Channels |-> 0]
        /\ delegate = "original"
Install(c) ==
    /\ Len(history) < 4
    /\ c = "dock" => delegate # "external"
    /\ history' = Append(history,c)
    /\ live' = [live EXCEPT ![c] = Len(history')]
    /\ pending' = [pending EXCEPT ![c] = 0]
    /\ delegate' = IF c = "dock" THEN "proxy" ELSE delegate
Close(c) ==
    /\ live[c] # 0
    /\ live' = [live EXCEPT ![c] = 0]
    /\ pending' = [pending EXCEPT ![c] = 0]
    /\ delegate' = IF c = "dock" /\ delegate = "proxy" THEN "original" ELSE delegate
    /\ UNCHANGED history
Invoke(t) ==
    /\ pending' = [c \in Channels |-> IF live[c] = t THEN t ELSE pending[c]]
    /\ UNCHANGED <<history,live,delegate>>
Drain(c) ==
    /\ c = "dock" => delegate = "proxy"
    /\ pending' = [pending EXCEPT ![c] = 0]
    /\ UNCHANGED <<history,live,delegate>>
Replace == /\ delegate' = "external" /\ UNCHANGED <<history,live,pending>>
Next == Replace \/ (\E t \in 1..Len(history) : Invoke(t))
        \/ (\E c \in Channels : Install(c) \/ Close(c) \/ Drain(c))
Isolated == \A c \in Channels : pending[c] # 0 =>
    (pending[c] = live[c] /\ history[pending[c]] = c)
Ownership == delegate # "external" => ((delegate = "proxy") = (live["dock"] # 0))
Preserve == [][delegate = "external" => delegate' = "external"]_vars
=======================================================================
