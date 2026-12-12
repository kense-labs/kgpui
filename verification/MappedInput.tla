---------------------------- MODULE MappedInput ----------------------------
EXTENDS Naturals, Sequences
\* A is both a standalone command and the prefix of AB. The listener
\* can prevent a stroke. An expired pending command precedes new input.
VARIABLES prior, expired, key, prevent, phase, pending, timer, actions
vars == <<prior,expired,key,prevent,phase,pending,timer,actions>>
Init == /\ prior \in BOOLEAN /\ expired \in BOOLEAN
        /\ key \in {"A","B","C","Blur","Wake"} /\ prevent \in BOOLEAN
        /\ phase = 0 /\ pending = prior /\ timer = prior /\ actions = <<>>
Clear == /\ pending' = FALSE /\ timer' = FALSE
Keep == UNCHANGED <<pending,timer>>
Prepare ==
    /\ phase = 0
    /\ IF key = "Blur" THEN /\ Clear /\ UNCHANGED actions /\ phase' = 3
       ELSE /\ phase' = 1
            /\ IF expired /\ pending
               THEN /\ actions' = <<"A">> /\ Clear
               ELSE /\ Keep /\ UNCHANGED actions
Listen ==
    /\ phase = 1
    /\ IF key = "Wake" THEN /\ Keep /\ UNCHANGED actions /\ phase' = 3
       ELSE /\ actions' = Append(actions,"Listener")
            /\ IF prevent THEN /\ Clear /\ phase' = 3
               ELSE /\ Keep /\ phase' = 2
Resolve ==
    /\ phase = 2 /\ phase' = 3
    /\ IF pending /\ key = "B" THEN /\ Clear /\ actions' = Append(actions,"AB")
       ELSE LET replay == IF pending THEN Append(actions,"A") ELSE actions
            IN IF key = "A" THEN /\ pending' = TRUE /\ timer' = TRUE /\ actions' = replay
               ELSE /\ Clear /\ actions' = Append(replay,key)
Next == /\ UNCHANGED <<prior,expired,key,prevent>>
        /\ (Prepare \/ Listen \/ Resolve \/ (phase = 3 /\ UNCHANGED vars))
Due == IF prior /\ expired THEN <<"A">> ELSE <<>>
Live == prior /\ ~expired
Default == CASE prevent -> <<>>
             [] Live /\ key = "B" -> <<"AB">>
             [] OTHER -> (IF Live THEN <<"A">> ELSE <<>>) \o (IF key = "A" THEN <<>> ELSE <<key>>)
Expected == CASE key = "Blur" -> <<>>
              [] key = "Wake" -> Due
              [] OTHER -> Due \o <<"Listener">> \o Default
Ordered == phase = 3 => actions = Expected
Timer == /\ pending = timer
         /\ (phase = 3 => (pending <=> ((key = "A" /\ ~prevent) \/ (key = "Wake" /\ Live))))
============================================================================
