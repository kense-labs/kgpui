----------------------------- MODULE Preedit -----------------------------
EXTENDS Naturals, Sequences
\* A raw SDL batch and its two projections. The watch records each mark
\* against the count of preceding graphics anchors. Compare replay to the
\* original stream, including focus transitions and consecutive marks.
VARIABLES raw, graphics, marks, focus, observed, i, j, replay, owner
vars == <<raw,graphics,marks,focus,observed,i,j,replay,owner>>
Types == {"mark","clear","commit","tab","key"}
Switch(f,t) == IF t = "tab" THEN 3-f ELSE f
Init == /\ raw = <<>> /\ graphics = <<>> /\ marks = <<>>
        /\ focus = 1 /\ observed = <<>> /\ i = 0 /\ j = 0
        /\ replay = <<>> /\ owner = 1
Record(t) ==
    /\ Len(raw) < 5 /\ replay = <<>>
    /\ raw' = Append(raw,t)
    /\ observed' = Append(observed,<<focus,t>>)
    /\ focus' = Switch(focus,t)
    /\ IF t \in {"mark","clear"}
          THEN /\ marks' = Append(marks,<<Len(graphics),t>>)
               /\ UNCHANGED graphics
          ELSE /\ graphics' = Append(graphics,t)
               /\ UNCHANGED marks
    /\ UNCHANGED <<i,j,replay,owner>>
Ready == j < Len(marks) /\ marks[j+1][1] = i
Step ==
    /\ Len(replay) < Len(raw)
    /\ LET t == IF Ready THEN marks[j+1][2] ELSE graphics[i+1]
       IN /\ replay' = Append(replay,<<owner,t>>)
          /\ owner' = Switch(owner,t)
    /\ i' = IF Ready THEN i ELSE i+1
    /\ j' = IF Ready THEN j+1 ELSE j
    /\ UNCHANGED <<raw,graphics,marks,focus,observed>>
Next == (\E t \in Types : Record(t)) \/ Step \/ (replay = observed /\ UNCHANGED vars)
Routed == replay = SubSeq(observed,1,Len(replay))
Complete == Len(replay) = Len(raw) => (owner = focus /\ i = Len(graphics) /\ j = Len(marks))
===========================================================================
