--------------------- MODULE DragDrop ---------------------
EXTENDS Naturals

\* Phases: 0 = Idle, 1 = Armed, 2 = Active
\* Kinds: 1, 2; Targets: 0 (none), 1 (accepts kind 1), 2 (accepts kind 2)
VARIABLES phase, srcKind, overTarget, terminals, droppedKind, droppedTarget

vars == <<phase, srcKind, overTarget, terminals, droppedKind, droppedTarget>>

Compatible(t, k) == (t # 0) /\ (t = k)

Init ==
    /\ phase = 0
    /\ srcKind = 0
    /\ overTarget = 0
    /\ terminals = 0
    /\ droppedKind = 0
    /\ droppedTarget = 0

Press(k) ==
    /\ phase = 0
    /\ k \in {1, 2}
    /\ phase' = 1
    /\ srcKind' = k
    /\ overTarget' = 0
    /\ terminals' = 0
    /\ droppedKind' = 0
    /\ droppedTarget' = 0

ReleaseArmed ==
    /\ phase = 1
    /\ phase' = 0
    /\ srcKind' = 0
    /\ overTarget' = 0
    /\ UNCHANGED <<terminals, droppedKind, droppedTarget>>

CrossThreshold(t) ==
    /\ phase = 1
    /\ t \in {0, 1, 2}
    /\ phase' = 2
    /\ overTarget' = IF Compatible(t, srcKind) THEN t ELSE 0
    /\ UNCHANGED <<srcKind, terminals, droppedKind, droppedTarget>>

MoveActive(t) ==
    /\ phase = 2
    /\ t \in {0, 1, 2}
    /\ overTarget' = IF Compatible(t, srcKind) THEN t ELSE 0
    /\ UNCHANGED <<phase, srcKind, terminals, droppedKind, droppedTarget>>

ReleaseActive(t) ==
    /\ phase = 2
    /\ t \in {0, 1, 2}
    /\ phase' = 0
    /\ srcKind' = 0
    /\ overTarget' = 0
    /\ terminals' = terminals + 1
    /\ droppedKind' = IF Compatible(t, srcKind) THEN srcKind ELSE 0
    /\ droppedTarget' = IF Compatible(t, srcKind) THEN t ELSE 0

BlurOrUnmount ==
    /\ phase \in {1, 2}
    /\ phase' = 0
    /\ srcKind' = 0
    /\ overTarget' = 0
    /\ terminals' = IF phase = 2 THEN terminals + 1 ELSE terminals
    /\ droppedKind' = 0
    /\ droppedTarget' = 0

Next ==
    \/ (\E k \in {1, 2} : Press(k))
    \/ ReleaseArmed
    \/ (\E t \in {0, 1, 2} : CrossThreshold(t))
    \/ (\E t \in {0, 1, 2} : MoveActive(t))
    \/ (\E t \in {0, 1, 2} : ReleaseActive(t))
    \/ BlurOrUnmount

IdleClean ==
    phase = 0 => (srcKind = 0 /\ overTarget = 0)

OverAlwaysCompatible ==
    overTarget # 0 => (phase = 2 /\ Compatible(overTarget, srcKind))

DropAlwaysCompatible ==
    droppedTarget # 0 => Compatible(droppedTarget, droppedKind)

AtMostOneTerminal ==
    terminals <= 1

=================================================================
