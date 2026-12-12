-------------------------- MODULE Composition --------------------------
EXTENDS Integers, Sequences
\* Model scalar-aligned ranges. UTF-16 and grapheme adjustment are tested
\* separately. Compare a provisional splice with direct visible replacements.
Original == <<1,2,3>>
VARIABLES left, right, draft, visible, depth, doc, undo, phase
vars == <<left,right,draft,visible,depth,doc,undo,phase>>
Slice(s,a,b) == SubSeq(s,a+1,b)
Replace(s,a,b,text) == Slice(s,0,a) \o text \o Slice(s,b,Len(s))
Init == /\ left = 0 /\ right = 0 /\ draft = <<>> /\ visible = Original
        /\ depth = 0 /\ doc = Original /\ undo = 0 /\ phase = "edit"
Mark(a,b,text) ==
    /\ phase = "edit" /\ depth < 3
    /\ a \in 0..Len(visible) /\ b \in a..Len(visible)
    /\ LET delta == Len(visible) - Len(Original)
           l == IF depth = 0 \/ a < left THEN a ELSE left
           r == IF depth = 0 \/ b > left+Len(draft) THEN b-delta ELSE right
       IN /\ left' = l /\ right' = r
          /\ draft' = Slice(visible,l,a) \o text \o Slice(visible,b,r+delta)
    /\ visible' = Replace(visible,a,b,text)
    /\ depth' = depth+1
    /\ UNCHANGED <<doc,undo,phase>>
End(accept) ==
    /\ phase = "edit" /\ depth > 0
    /\ doc' = IF accept THEN Replace(doc,left,right,draft) ELSE doc
    /\ undo' = IF accept /\ doc' # doc THEN 1 ELSE 0
    /\ phase' = IF accept THEN "commit" ELSE "cancel"
    /\ UNCHANGED <<left,right,draft,visible,depth>>
Undo == /\ phase = "commit" /\ undo = 1
        /\ doc' = Replace(doc,left,left+Len(draft),Slice(Original,left,right))
        /\ undo' = 0 /\ phase' = "undone"
        /\ UNCHANGED <<left,right,draft,visible,depth>>
Next == \/ \E a,b \in 0..Len(visible), t \in {<<>>,<<4>>,<<5,6>>} : Mark(a,b,t)
        \/ End(TRUE) \/ End(FALSE) \/ Undo \/ UNCHANGED vars
Equivalent == Replace(Original,left,right,draft) = visible
Untouched == phase # "commit" => (doc = Original /\ undo = 0)
Atomic == phase = "commit" => (doc = visible /\ undo = (IF visible = Original THEN 0 ELSE 1))
==========================================================================
