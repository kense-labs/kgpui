---------------------------- MODULE Opacity ----------------------------
EXTENDS Naturals, Sequences
\* A root, two siblings and a child of the first sibling. Render root,
\* second sibling, first sibling, then grandchild. Each has two commands.
Parent == <<0, 1, 1, 2>>
Order == <<1, 3, 2, 4>>
Scale == 8
VARIABLES factors, effective, commands
vars == <<factors, effective, commands>>
Init == /\ factors = <<>> /\ effective = <<>> /\ commands = <<>>
Build ==
    LET i == Len(factors) + 1
        p == IF i = 1 THEN Scale ELSE effective[Parent[i]]
    IN /\ i <= 4
       /\ \E a \in 0..2 :
            /\ factors' = Append(factors, a)
            /\ effective' = Append(effective, (p * a) \div 2)
       /\ UNCHANGED commands
Paint ==
    /\ Len(factors) = 4 /\ Len(commands) < 8
    /\ LET i == Order[1 + Len(commands) \div 2]
       IN commands' = Append(commands, effective[i])
    /\ UNCHANGED <<factors, effective>>
Next == Build \/ Paint \/ (Len(commands) = 8 /\ UNCHANGED vars)
Reference(i) == CASE i = 1 -> factors[1] * 4
                  [] i = 4 -> factors[1] * factors[2] * factors[4]
                  [] OTHER -> factors[1] * factors[i] * 2
Inherited == \A i \in DOMAIN effective : effective[i] = Reference(i)
Painted == \A j \in DOMAIN commands : commands[j] = Reference(Order[1 + (j-1) \div 2])
=============================================================================
