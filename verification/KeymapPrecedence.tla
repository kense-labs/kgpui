---------------------- MODULE KeymapPrecedence ----------------------
EXTENDS Naturals

\* Models domain/interaction/keymap.k::matches_for extension precedence
\* and Unbind/Disable suppression across context depths and actions.

Depths == 1..2
Indices == 1..3
Actions == 1..2

VARIABLES exactDepth, exactIdx, extDepth, extIdx, extAction,
          supKind, supDepth, supIdx, supAction, pending

vars == <<exactDepth, exactIdx, extDepth, extIdx, extAction,
          supKind, supDepth, supIdx, supAction, pending>>

Outranks(d1, i1, d2, i2) ==
    (d1 > d2) \/ (d1 = d2 /\ i1 > i2)

Suppressed(eD, eI, eA, sK, sD, sI, sA) ==
    /\ sK # 0
    /\ Outranks(sD, sI, eD, eI)
    /\ (sK = 1 \/ (sK = 2 /\ sA = eA))

Init ==
    /\ exactDepth \in Depths
    /\ exactIdx \in Indices
    /\ extDepth \in Depths
    /\ extIdx \in Indices
    /\ extIdx # exactIdx
    /\ extAction \in Actions
    /\ supKind \in 0..2 \* 0=none, 1=Disable, 2=Unbind
    /\ supDepth \in Depths
    /\ supIdx \in Indices
    /\ supIdx # extIdx /\ supIdx # exactIdx
    /\ supAction \in Actions
    /\ pending = (Outranks(extDepth, extIdx, exactDepth, exactIdx)
                  /\ ~Suppressed(extDepth, extIdx, extAction, supKind, supDepth, supIdx, supAction))

Next == UNCHANGED vars

\* A shallower chord extension can never hijack a deeper local exact binding.
LocalExactWinsOverShallowChord ==
    (extDepth < exactDepth) => ~pending

\* Unbinding a different action never suppresses an otherwise winning extension.
UnbindOtherActionKeepsLive ==
    (Outranks(extDepth, extIdx, exactDepth, exactIdx)
     /\ supKind = 2 /\ supAction # extAction) => pending

======================================================================
