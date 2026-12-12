---------------------------- MODULE FileDrop ----------------------------
EXTENDS Naturals
\* A drag may outlive the hovered control. The pasteboard and layout
\* can independently change before and after native acceptance.
VARIABLES serial, active, submitted, over, hit, paths, original, pending,
          delivered, valid, once
vars == <<serial,active,submitted,over,hit,paths,original,pending,delivered,valid,once>>
Init == /\ serial = 0 /\ active = FALSE /\ submitted = FALSE
        /\ over = 0 /\ hit = 0 /\ paths = 1 /\ original = 0
        /\ pending = 0 /\ delivered = FALSE /\ valid = TRUE /\ once = TRUE
Enter ==
    /\ ~active /\ serial < 3 /\ pending = 0
    /\ serial' = serial+1 /\ active' = TRUE /\ submitted' = FALSE
    /\ original' = paths /\ over' = hit /\ delivered' = FALSE
    /\ UNCHANGED <<hit,paths,pending,valid,once>>
Change ==
    /\ hit' \in 0..2 /\ paths' \in 1..2
    /\ UNCHANGED <<serial,active,submitted,over,original,pending,delivered,valid,once>>
Hover ==
    /\ active /\ ~submitted /\ over' = hit
    /\ UNCHANGED <<serial,active,submitted,hit,paths,original,pending,delivered,valid,once>>
Submit(sender) ==
    /\ active /\ ~submitted /\ sender = serial
    /\ hit # 0 /\ hit = over /\ paths = original
    /\ submitted' = TRUE /\ pending' = hit
    /\ valid' = (valid /\ sender = serial /\ hit = over /\ paths = original)
    /\ UNCHANGED <<serial,active,over,hit,paths,original,delivered,once>>
Exit ==
    /\ active /\ active' = FALSE
    /\ UNCHANGED <<serial,submitted,over,hit,paths,original,pending,delivered,valid,once>>
Take ==
    /\ pending # 0 /\ pending' = 0
    /\ LET accept == hit = pending
       IN /\ delivered' = accept
          /\ once' = (once /\ (accept => ~delivered))
          /\ valid' = (valid /\ (accept => hit = over))
    /\ UNCHANGED <<serial,active,submitted,over,hit,paths,original>>
Next == Enter \/ Change \/ Hover \/ Exit \/ Take \/ (\E sender \in 1..serial : Submit(sender))
Current == valid
SingleDelivery == once
==========================================================================
