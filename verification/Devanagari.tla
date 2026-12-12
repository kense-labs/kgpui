------------------------- MODULE Devanagari -------------------------
EXTENDS Integers, Sequences, FiniteSets
\* One syllable with up to two explicit halants, a pre-base vowel,
\* an optional substituted reph and final modifiers.
VARIABLES gaps, reph, vowel, mods, phase, out
vars == <<gaps,reph,vowel,mods,phase,out>>
Init ==
    /\ gaps \in 0..2 /\ reph \in BOOLEAN /\ vowel \in BOOLEAN
    /\ mods \in 0..2 /\ phase = 0 /\ out = <<>>
R == IF reph THEN <<"R">> ELSE <<>>
V == IF vowel THEN <<"V">> ELSE <<>>
M == SubSeq(<<"M","N">>,1,mods)
Prefix == CASE gaps = 0 -> <<>>
            [] gaps = 1 -> <<"A","H">> \o R
            [] OTHER -> <<"A","H">> \o R \o <<"B","J">>
Next ==
    \/ /\ phase < 3 /\ phase' = phase + 1
       /\ out' = out \o (CASE phase = 0 -> Prefix
                          [] phase = 1 -> V
                          [] OTHER -> <<"C">> \o (IF gaps = 0 THEN R ELSE <<>>) \o M)
       /\ UNCHANGED <<gaps,reph,vowel,mods>>
    \/ /\ phase = 3 /\ UNCHANGED vars
Input == R \o SubSeq(<<"A","H","B","J">>,1,2*gaps) \o <<"C">> \o V \o M
Items(s) == {s[i] : i \in DOMAIN s}
Rank(g) == CASE g = "A" -> 1 [] g = "H" -> 2
             [] g = "R" -> IF gaps = 0 THEN 8 ELSE 3
             [] g = "B" -> 4 [] g = "J" -> 5 [] g = "V" -> 6
             [] g = "C" -> 7 [] g = "M" -> 9 [] OTHER -> 10
Correct ==
    /\ Items(out) \subseteq Items(Input)
    /\ Cardinality(Items(out)) = Len(out)
    /\ phase = 3 => Items(out) = Items(Input)
    /\ \A i \in 2..Len(out) : Rank(out[i-1]) < Rank(out[i])
========================================================================
