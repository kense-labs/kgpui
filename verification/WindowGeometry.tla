------------------------ MODULE WindowGeometry ------------------------
EXTENDS Naturals
\* A native request is asynchronous. Only a complete report may change
\* the parent's observed mode or display for the live generation.
VARIABLES gen, mode, screen, pending, seen, last, changed, moved, ok
vars == <<gen,mode,screen,pending,seen,last,changed,moved,ok>>
Modes == 1..4
Init ==
    /\ gen = 1 /\ mode = 1 /\ screen = 1 /\ pending = 0
    /\ seen = <<0,0,0>> /\ last = seen
    /\ changed = FALSE /\ moved = FALSE /\ ok = TRUE
Request(m) ==
    /\ pending' = m
    /\ UNCHANGED <<gen,mode,screen,seen,last,changed,moved,ok>>
Apply ==
    /\ pending # 0 /\ mode' = pending /\ pending' = 0
    /\ UNCHANGED <<gen,screen,seen,last,changed,moved,ok>>
Move ==
    /\ screen' = 3 - screen
    /\ UNCHANGED <<gen,mode,pending,seen,last,changed,moved,ok>>
Report(sender, complete) ==
    LET valid == complete /\ sender = gen
        sample == <<sender,mode,screen>>
    IN /\ IF valid
          THEN /\ seen' = sample
               /\ changed' = (seen # sample)
               /\ moved' = (seen[3] # screen)
          ELSE UNCHANGED <<seen,changed,moved>>
       /\ last' = IF complete /\ sender = gen THEN sample ELSE last
       /\ ok' = (ok /\ (valid => (changed' = (last # sample) /\ moved' = (last[3] # screen))))
       /\ UNCHANGED <<gen,mode,screen,pending>>
Replace ==
    /\ gen = 1 /\ gen' = 2 /\ pending' = 0
    /\ mode' = 1 /\ screen' = 1
    /\ seen' = <<0,0,0>> /\ last' = seen'
    /\ changed' = FALSE /\ moved' = FALSE /\ UNCHANGED ok
Next == Apply \/ Move \/ Replace \/ (\E m \in Modes : Request(m))
    \/ (\E g \in 1..gen, complete \in BOOLEAN : Report(g,complete))
Observed == seen = last /\ seen[1] \in {0,gen}
Notifications == ok /\ (moved => changed)
=======================================================================
