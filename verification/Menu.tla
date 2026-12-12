------------------------------- MODULE Menu -------------------------------
EXTENDS Naturals, Sequences
\* An item index is reused by every installation. Native references can
\* outlive it. A replacement window can also occupy the same slot.
VARIABLES epoch, owner, window, active, enabled, queue, delivered
Vars == <<epoch, owner, window, active, enabled, queue, delivered>>
Init == /\ epoch = 0 /\ owner = 0 /\ window = 1
        /\ active = TRUE /\ enabled = FALSE /\ queue = <<>> /\ delivered = <<>>
Install ==
    /\ active /\ epoch < 3 /\ epoch' = epoch + 1
    /\ owner' = window /\ enabled' \in BOOLEAN /\ queue' = <<>>
    /\ delivered' = <<>> /\ UNCHANGED <<window,active>>
Change ==
    /\ \/ /\ window < 3 /\ window' = window + 1 /\ active' = TRUE
       \/ /\ window' = window /\ active' = ~active
    /\ delivered' = <<>> /\ UNCHANGED <<epoch,owner,enabled,queue>>
Invoke(t) ==
    /\ Len(queue) < 2
    /\ queue' = IF enabled /\ t = epoch THEN Append(queue,t) ELSE queue
    /\ delivered' = <<>>
    /\ UNCHANGED <<epoch,owner,window,active,enabled>>
Drain ==
    /\ delivered' = IF active /\ owner = window THEN queue ELSE <<>>
    /\ queue' = <<>> /\ UNCHANGED <<epoch,owner,window,active,enabled>>
Next == Install \/ Change \/ Drain \/ (\E t \in 1..epoch : Invoke(t))
Current == \A i \in 1..Len(delivered) : delivered[i] = epoch
Live == Len(delivered) > 0 => active /\ enabled /\ owner = window
Consumed == Len(delivered) > 0 => Len(queue) = 0
=============================================================================
