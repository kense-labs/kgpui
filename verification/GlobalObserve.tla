--------------------- MODULE GlobalObserve ---------------------
EXTENDS Naturals, Sequences

Windows == {1, 2}
Tokens == {1, 2, 3}
Owner(t) == IF t \in {1, 3} THEN 1 ELSE 2

VARIABLES liveWin, liveTok, pending, revision, deliveredCount, badDelivery

vars == <<liveWin, liveTok, pending, revision, deliveredCount, badDelivery>>

Init ==
    /\ liveWin = {1, 2}
    /\ liveTok = {1, 2, 3}
    /\ pending = {}
    /\ revision = 0
    /\ deliveredCount = [t \in Tokens |-> 0]
    /\ badDelivery = FALSE

Update ==
    /\ revision < 3
    /\ revision' = revision + 1
    /\ pending' = {t \in liveTok : Owner(t) \in liveWin}
    /\ liveTok' = {t \in liveTok : Owner(t) \in liveWin}
    /\ UNCHANGED <<liveWin, deliveredCount, badDelivery>>

Unsub(t) ==
    /\ t \in liveTok
    /\ liveTok' = liveTok \ {t}
    /\ pending' = pending \ {t}
    /\ UNCHANGED <<liveWin, revision, deliveredCount, badDelivery>>

CloseWindow(w) ==
    /\ w \in liveWin
    /\ liveWin' = liveWin \ {w}
    /\ UNCHANGED <<liveTok, pending, revision, deliveredCount, badDelivery>>

DeliverBatch ==
    /\ pending # {}
    /\ LET eligible == {t \in pending : t \in liveTok /\ Owner(t) \in liveWin}
       IN /\ pending' = {}
          /\ liveTok' = {t \in liveTok : Owner(t) \in liveWin}
          /\ deliveredCount' = [t \in Tokens |-> IF t \in eligible THEN 1 ELSE 0]
          /\ badDelivery' = (badDelivery \/ (\E t \in eligible : t \notin liveTok \/ Owner(t) \notin liveWin))
    /\ UNCHANGED <<liveWin, revision>>

Idle ==
    /\ revision = 3
    /\ pending = {}
    /\ UNCHANGED vars

Next ==
    \/ Update
    \/ (\E t \in Tokens : Unsub(t))
    \/ (\E w \in Windows : CloseWindow(w))
    \/ DeliverBatch
    \/ Idle

Coalesced ==
    \A t \in Tokens : deliveredCount[t] <= 1

NoDeadDelivery == ~badDelivery

PendingAlwaysLiveToken ==
    \A t \in pending : t \in liveTok

=================================================================
