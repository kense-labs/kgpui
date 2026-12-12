------------------------ MODULE CursivePosition ------------------------
EXTENDS Integers
\* A connected chain of three glyphs with independent anchor coordinates.
\* Walk away from the fixed baseline. Each pair changes the pen and offset
\* on opposite sides so the already placed neighboring join stays closed.
N == 3
VARIABLES rtl, reverse, entry, exit, ey, xy, initial, step, adv, dx, dy
vars == <<rtl, reverse, entry, exit, ey, xy, initial, step, adv, dx, dy>>
Init ==
    /\ rtl \in BOOLEAN /\ reverse \in BOOLEAN
    /\ entry \in [2..N -> {1, 3}]
    /\ exit \in [1..(N-1) -> {-1, 1}]
    /\ ey \in [2..N -> {-2, 0}] /\ xy \in [1..N-1 -> {0, 2}]
    /\ step = 0
    /\ adv = [i \in 1..N |-> 5]
    /\ initial \in [1..N -> {0, 1}]
    /\ dx = initial /\ dy = [i \in 1..N |-> 0]
Connect ==
    LET a == IF reverse THEN N-step-1 ELSE step+1
        b == a+1
        x == exit[a]
        u == entry[b]
    IN /\ step < N-1
       /\ step' = step+1
       /\ adv' = IF rtl THEN [adv EXCEPT ![b] = u+dx[b], ![a] = @-x-dx[a]]
                        ELSE [adv EXCEPT ![a] = x+dx[a], ![b] = @-u-dx[b]]
       /\ dx' = IF rtl THEN [dx EXCEPT ![a] = -x] ELSE [dx EXCEPT ![b] = -u]
       /\ dy' = IF reverse THEN [dy EXCEPT ![a] = dy[b]+ey[b]-xy[a]]
                           ELSE [dy EXCEPT ![b] = dy[a]+xy[a]-ey[b]]
       /\ UNCHANGED <<rtl,reverse,entry,exit,ey,xy,initial>>
Next == Connect \/ (step = N-1 /\ UNCHANGED vars)
Joined ==
    /\ dy[IF reverse THEN N ELSE 1] = 0
    /\ LET outer == IF rtl THEN 1 ELSE N
       IN adv[outer]-dx[outer] = 5-initial[outer]
    /\ \A i \in 1..(N-1) :
        (IF reverse THEN i >= N-step ELSE i <= step) =>
            /\ dy[i]+xy[i] = dy[i+1]+ey[i+1]
            /\ IF rtl THEN adv[i+1]+dx[i]+exit[i] = dx[i+1]+entry[i+1]
                      ELSE dx[i]+exit[i] = adv[i]+dx[i+1]+entry[i+1]
========================================================================
