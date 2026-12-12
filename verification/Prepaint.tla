------------------------------ MODULE Prepaint ------------------------------
EXTENDS Naturals, Sequences
\* Root R contains A, B in declaration order. A contains C.
\* Hidden A suppresses C without removing A's slot in R's measurement.
VARIABLES order, hidden, stack, calls, snapshot, live, requests, redraw, done
vars == <<order,hidden,stack,calls,snapshot,live,requests,redraw,done>>
Choices == {<<"A","B">>, <<"B","A">>, <<"A","A">>, <<"B">>}
Valid == Len(order) = 2 /\ order[1] # order[2]
Init == /\ order \in Choices /\ hidden \in SUBSET {"A","B","C"}
        /\ snapshot \in 0..1 /\ live = snapshot
        /\ stack = IF Valid THEN order \o <<"R">> ELSE <<>>
        /\ calls = <<>> /\ requests = {} /\ redraw = FALSE /\ done = FALSE
Skip == /\ Len(stack) > 0 /\ Head(stack) \in hidden
        /\ stack' = Tail(stack)
        /\ UNCHANGED <<order,hidden,calls,snapshot,live,requests,redraw,done>>
Expand == /\ Len(stack) > 0 /\ Head(stack) = "A" /\ "A" \notin hidden
          /\ stack' = <<"C","exitA">> \o Tail(stack)
          /\ UNCHANGED <<order,hidden,calls,snapshot,live,requests,redraw,done>>
Deliver(again) ==
    /\ Len(stack) > 0 /\ Head(stack) \notin hidden \cup {"A"}
    /\ LET id == IF Head(stack) = "exitA" THEN "A" ELSE Head(stack)
           children == IF id = "R" THEN <<"A","B">> ELSE IF id = "A" THEN <<"C">> ELSE <<>>
       IN /\ calls' = Append(calls, <<id,children,snapshot>>)
          /\ requests' = IF again THEN requests \cup {id} ELSE requests
    /\ redraw' = (redraw \/ again)
    /\ live' \in 0..1 /\ stack' = Tail(stack)
    /\ UNCHANGED <<order,hidden,snapshot,done>>
Finish == /\ stack = <<>> /\ done' = TRUE
          /\ UNCHANGED <<order,hidden,stack,calls,snapshot,live,requests,redraw>>
Next == Skip \/ Expand \/ (\E again \in BOOLEAN : Deliver(again)) \/ Finish
A == IF "A" \in hidden THEN <<>> ELSE
        (IF "C" \in hidden THEN <<>> ELSE <<<<"C",<<>>,snapshot>>>>) \o <<<<"A",<<"C">>,snapshot>>>>
B == IF "B" \in hidden THEN <<>> ELSE <<<<"B",<<>>,snapshot>>>>
Expected == IF ~Valid THEN <<>> ELSE
    (IF Head(order) = "A" THEN A \o B ELSE B \o A) \o <<<<"R",<<"A","B">>,snapshot>>>>
Correct == /\ Len(calls) <= Len(Expected)
           /\ calls = SubSeq(Expected,1,Len(calls))
           /\ (done => calls = Expected)
           /\ (redraw <=> requests # {})
=============================================================================
