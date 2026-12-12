------------------------- MODULE BoxShadow -------------------------
EXTENDS Naturals, Sequences, FiniteSets
\* Three ordered layers. Each layer is skipped (0), a scene hit (1),
\* a fresh image (2), or a conflicting key (3). The pass can add at most
\* one new image. Existing commands and cached images must survive failure.
VARIABLES kinds, index, pending, fresh, phase, commands, images
vars == <<kinds,index,pending,fresh,phase,commands,images>>
Slots == 1..3
Old == {i \in Slots : kinds[i] \in {1,3}}
Added == {i \in Slots : kinds[i] = 2}
Init ==
    /\ kinds \in [Slots -> 0..3]
    /\ index = 1 /\ pending = <<>> /\ fresh = {}
    /\ phase = "check" /\ commands = <<0>> /\ images = Old
Check ==
    /\ phase = "check" /\ index <= 3
    /\ UNCHANGED <<commands,images,kinds>>
    /\ index' = index + 1
    /\ phase' = IF kinds[index] = 3 \/ (kinds[index] = 2 /\ fresh # {})
                THEN "reject" ELSE "check"
    /\ pending' = IF kinds[index] = 0 THEN pending ELSE Append(pending,index)
    /\ fresh' = IF kinds[index] = 2 THEN fresh \cup {index} ELSE fresh
Commit ==
    /\ phase = "check" /\ index = 4
    /\ commands' = commands \o pending /\ images' = images \cup fresh
    /\ phase' = "done" /\ UNCHANGED <<index,pending,fresh,kinds>>
Next == Check \/ Commit \/ (phase # "check" /\ UNCHANGED vars)
Allowed == Cardinality(Added) <= 1 /\ \A i \in Slots : kinds[i] # 3
Correct ==
    IF phase = "done"
    THEN /\ Allowed /\ images = Old \cup Added
         /\ commands = <<0>> \o SelectSeq(<<1,2,3>>, LAMBDA i : kinds[i] # 0)
    ELSE /\ commands = <<0>> /\ images = Old
         /\ (phase = "reject" => ~Allowed)
========================================================================
