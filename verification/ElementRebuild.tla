------------------------ MODULE ElementRebuild ------------------------
EXTENDS Integers, Sequences, FiniteSets
\* Two stable IDs, one possible duplicate, and one scroll container.
Orders == {<<1,2>>, <<2,1>>, <<1>>, <<2>>, <<1,1>>}
Ids(s) == {s[i] : i \in DOMAIN s}
Valid(s) == Cardinality(Ids(s)) = Len(s)
VARIABLES live, previous, request, allowed
vars == <<live, previous, request, allowed>>
Initial == [order |-> <<1,2>>, active |-> {1,2}, focus |-> 0, capture |-> 0, scroll |-> 0]
Init == /\ live = Initial /\ previous = Initial
        /\ request = Initial.order /\ allowed = Initial.active
Keep(x, s, enabled) == IF x \in Ids(s) \cap enabled THEN x ELSE 0
Rebuild(s, enabled) ==
    /\ previous' = live /\ request' = s /\ allowed' = enabled
    /\ live' = IF Valid(s) THEN
         [order |-> s, active |-> Ids(s) \cap enabled,
          focus |-> Keep(live.focus, s, enabled),
          capture |-> Keep(live.capture, s, enabled),
          scroll |-> IF Len(s) = 2 THEN live.scroll ELSE 0]
       ELSE live
Input ==
    \E f,c \in live.active \cup {0}, d \in 0..(Len(live.order)-1) :
      /\ live' = [live EXCEPT !.focus = f, !.capture = c, !.scroll = d]
      /\ previous' = live' /\ request' = live.order /\ allowed' = live.active
Next == Input \/ \E s \in Orders, enabled \in SUBSET {1,2} : Rebuild(s, enabled)
Correct ==
    /\ Valid(live.order)
    /\ {live.focus,live.capture} \subseteq live.active \cup {0}
    /\ IF Valid(request) THEN
        /\ live.order = request /\ live.active = Ids(request) \cap allowed
        /\ \A field \in {"focus","capture"} :
             live[field] = IF previous[field] \in live.active THEN previous[field] ELSE 0
        /\ live.scroll = IF Len(request) < 2 THEN 0 ELSE previous.scroll
       ELSE live = previous
=============================================================================
