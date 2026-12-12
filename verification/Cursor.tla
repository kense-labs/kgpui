---------------------------- MODULE Cursor ----------------------------
EXTENDS Naturals
CONSTANT Windows
VARIABLES focus, intent, cache, hidden, invalid, synced
Vars == <<focus, intent, cache, hidden, invalid, synced>>
Init == /\ focus = {} /\ intent = {} /\ cache = {} /\ hidden = {}
        /\ invalid = Windows /\ synced = Windows
\* The platform immediately restores visibility on blur. The parent may
\* receive blur, focus and new text together before its next flush.
Blur(w) ==
    /\ focus' = focus \ {w} /\ intent' = intent \ {w}
    /\ hidden' = hidden \ {w} /\ invalid' = invalid \cup {w}
    /\ synced' = synced \cup {w} /\ UNCHANGED cache
Focus(w) ==
    /\ focus' = focus \cup {w}
    /\ UNCHANGED <<intent, cache, hidden, invalid, synced>>
Input(w,hide) ==
    /\ w \in focus
    /\ intent' = IF hide THEN intent \cup {w} ELSE intent \ {w}
    /\ synced' = synced \ {w}
    /\ UNCHANGED <<focus,cache,hidden,invalid>>
Flush(w) ==
    LET desired == IF w \in intent THEN {w} ELSE {}
        send == w \in invalid \/ ((w \in cache) # (w \in intent))
    IN /\ hidden' = IF send THEN (hidden \ {w}) \cup desired ELSE hidden
       /\ cache' = (cache \ {w}) \cup desired
       /\ invalid' = invalid \ {w} /\ synced' = synced \cup {w}
       /\ UNCHANGED <<focus,intent>>
Next == \E w \in Windows : Blur(w) \/ Focus(w) \/ Input(w,TRUE) \/ Input(w,FALSE) \/ Flush(w)
Restored == hidden \subseteq focus
Correct == (hidden \cap synced) = (intent \cap synced)
=============================================================================
