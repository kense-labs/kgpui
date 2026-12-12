----------------------- MODULE NativeAccessibility -----------------------
EXTENDS Naturals
\* A native element holds a snapshot generation and editor revision.
\* Requests can wait in the native queue and again in the field batch.
VARIABLES serial, root, owner, snapshot, editor, queued, staged, safe
vars == <<serial,root,owner,snapshot,editor,queued,staged,safe>>
Init == /\ serial = 0 /\ root = 0 /\ owner = "original"
        /\ snapshot = 0 /\ editor = 1 /\ queued = 0 /\ staged = 0 /\ safe = TRUE
Publish ==
    /\ serial < 3 /\ owner # "external"
    /\ serial' = serial+1 /\ root' = serial' /\ owner' = "ours"
    /\ snapshot' = editor /\ queued' = 0 /\ staged' = 0
    /\ UNCHANGED <<editor,safe>>
Request(sender) ==
    /\ root # 0 /\ sender = root
    /\ queued' = sender
    /\ UNCHANGED <<serial,root,owner,snapshot,editor,staged,safe>>
Drain ==
    /\ staged' = IF owner = "ours" THEN queued ELSE 0
    /\ queued' = 0
    /\ UNCHANGED <<serial,root,owner,snapshot,editor,safe>>
Apply ==
    /\ staged # 0 /\ editor < 3
    /\ LET accepted == owner = "ours" /\ snapshot = editor
       IN /\ safe' = (safe /\ (accepted => (owner = "ours" /\ staged = root /\ snapshot = editor)))
          /\ editor' = IF accepted THEN editor+1 ELSE editor
    /\ staged' = 0
    /\ UNCHANGED <<serial,root,owner,snapshot,queued>>
Edit ==
    /\ editor < 3 /\ editor' = editor+1
    /\ UNCHANGED <<serial,root,owner,snapshot,queued,staged,safe>>
Detach ==
    /\ owner' = "external"
    /\ UNCHANGED <<serial,root,snapshot,editor,queued,staged,safe>>
Close ==
    /\ root # 0 /\ root' = 0 /\ queued' = 0 /\ staged' = 0
    /\ owner' = IF owner = "ours" THEN "original" ELSE owner
    /\ UNCHANGED <<serial,snapshot,editor,safe>>
Next == Publish \/ (\E sender \in 1..serial : Request(sender))
        \/ Drain \/ Apply \/ Edit \/ Detach \/ Close
Current == queued \in {0,root} /\ staged \in {0,root}
ValidEdit == safe
Preserve == [][owner = "external" => owner' = "external"]_vars
==========================================================================
