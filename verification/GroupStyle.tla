--------------------- MODULE GroupStyle ---------------------
EXTENDS Naturals

\* 3-level hierarchy: 1 (outer group "card") -> 2 (inner group "card") -> 3 (child).
\* Precedence levels: 0=base, 1=group_focus, 2=focus_within, 3=group_hover, 4=hover,
\*                    5=group_active, 6=pressed, 7=group_drag, 8=drag_over, 9=disabled.
VARIABLES disabled, dragOwn, dragGrp, pressOwn, pressGrp, hoverOwn, hoverGrp, focusOwn, focusGrp, hoverNode

vars == <<disabled, dragOwn, dragGrp, pressOwn, pressGrp, hoverOwn, hoverGrp, focusOwn, focusGrp, hoverNode>>

\* Nearest ancestor of node 3 with group "card" is node 2 (shadows node 1).
NearestGroupFor3 == 2
Subtree(g) == IF g = 1 THEN {1, 2, 3} ELSE {2, 3}

Init ==
    /\ disabled \in BOOLEAN
    /\ dragOwn \in BOOLEAN
    /\ dragGrp \in BOOLEAN
    /\ pressOwn \in BOOLEAN
    /\ pressGrp \in BOOLEAN
    /\ hoverOwn \in BOOLEAN
    /\ hoverGrp \in BOOLEAN
    /\ focusOwn \in BOOLEAN
    /\ focusGrp \in BOOLEAN
    /\ hoverNode \in {0, 1, 2, 3}

Next == UNCHANGED vars

Chosen ==
    IF disabled THEN 9
    ELSE IF dragOwn THEN 8
    ELSE IF dragGrp THEN 7
    ELSE IF pressOwn THEN 6
    ELSE IF pressGrp THEN 5
    ELSE IF hoverOwn THEN 4
    ELSE IF hoverGrp THEN 3
    ELSE IF focusOwn THEN 2
    ELSE IF focusGrp THEN 1
    ELSE 0

DisabledWins == disabled => Chosen = 9
OwnBeatsGroup ==
    /\ (~disabled /\ dragOwn) => Chosen = 8
    /\ (~disabled /\ ~dragOwn /\ ~dragGrp /\ pressOwn) => Chosen = 6
    /\ (~disabled /\ ~dragOwn /\ ~dragGrp /\ ~pressOwn /\ ~pressGrp /\ hoverOwn) => Chosen = 4
    /\ (~disabled /\ ~dragOwn /\ ~dragGrp /\ ~pressOwn /\ ~pressGrp /\ ~hoverOwn /\ ~hoverGrp /\ focusOwn) => Chosen = 2
ShadowedOuterIgnored ==
    hoverNode = 1 => (hoverNode \notin Subtree(NearestGroupFor3))

=================================================================
