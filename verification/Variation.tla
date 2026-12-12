--------------------------- MODULE Variation ---------------------------
EXTENDS Integers
\* Two axes in quarter units. In this fixture the positive weight half
\* maps 0,2,4 to 0,1,4. Use eighths for the remapped coordinate.
Clamp(x) == IF x < -4 THEN -4 ELSE IF x > 4 THEN 4 ELSE x
Remap(x) == IF x <= 0 THEN 2*x ELSE IF x <= 2 THEN x ELSE 2+3*(x-2)
Tent(x) == IF x <= 0 THEN 0 ELSE IF x < 4 THEN x ELSE 8-x
Reference == <<-8,-8,-6,-4,-2,0,1,2,5,8,8>>
VARIABLES weight, size, stage, coord, factor, advance, edge
vars == <<weight, size, stage, coord, factor, advance, edge>>
Init ==
    /\ weight \in -5..5 /\ size \in -5..5
    /\ stage = 0 /\ coord = 0 /\ factor = 0
    /\ advance = 800 /\ edge = 700
Normalize ==
    /\ stage = 0 /\ stage' = 1
    /\ coord' = Remap(Clamp(weight))
    /\ UNCHANGED <<weight,size,factor,advance,edge>>
Scale ==
    /\ stage = 1 /\ stage' = 2
    /\ factor' = Tent(coord)*Tent(2*Clamp(size))
    /\ UNCHANGED <<weight,size,coord,advance,edge>>
Blend ==
    /\ stage = 2 /\ stage' = 3
    /\ advance' = 800+10*factor /\ edge' = 700+10*factor
    /\ UNCHANGED <<weight,size,coord,factor>>
Next == Normalize \/ Scale \/ Blend \/ (stage = 3 /\ UNCHANGED vars)
Correct ==
    /\ coord \in -8..8 /\ factor \in 0..16
    /\ (stage >= 1 => coord = Reference[weight+6])
    /\ (stage >= 2 => factor = <<0,0,0,0,0,0,1,2,3,0,0>>[weight+6] *
                               <<0,0,0,0,0,0,2,4,2,0,0>>[size+6])
    /\ advance-edge = 100
    /\ (stage = 3 => edge = 700+10*factor)
========================================================================
