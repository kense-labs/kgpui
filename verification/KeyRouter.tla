-------------------------- MODULE KeyRouter --------------------------
EXTENDS Naturals, Sequences
\* A is a command and a prefix of ABC. B also has an action of its own.
\* Each change to the focus, keymap or window advances the input context.
VARIABLES context, owner, prefix, timer, paused, age, sent, output
vars == <<context,owner,prefix,timer,paused,age,sent,output>>
Empty == /\ prefix = <<>> /\ timer = FALSE /\ paused = FALSE /\ age = 0
Init == /\ context = 1 /\ owner = 1 /\ Empty /\ sent = <<>> /\ output = <<>>
Clear == /\ prefix' = <<>> /\ timer' = FALSE /\ paused' = FALSE /\ age' = 0
Type(k) ==
    /\ Len(sent) < 4 /\ paused = FALSE /\ age < 2
    /\ sent' = Append(sent,k)
    /\ context' = context /\ owner' = context
    /\ IF k = "A" \/ (prefix = <<"A">> /\ k = "B")
          THEN /\ prefix' = IF k = "A" THEN <<"A">> ELSE <<"A","B">>
               /\ output' = IF k = "A" THEN output \o prefix ELSE output
               /\ timer' = TRUE /\ paused' = FALSE /\ age' = 0
          ELSE /\ Clear
               /\ output' = IF k = "C" /\ prefix = <<"A","B">>
                              THEN Append(output,"ABC")
                              ELSE Append(output \o prefix,k)
Tick == /\ timer /\ age < 2 /\ age' = age+1
        /\ UNCHANGED <<context,owner,prefix,timer,paused,sent,output>>
Pause == /\ timer /\ age < 2 /\ paused' = TRUE /\ timer' = FALSE
         /\ UNCHANGED <<context,owner,prefix,age,sent,output>>
Resume == /\ paused /\ timer' = TRUE /\ paused' = FALSE
          /\ UNCHANGED <<context,owner,prefix,age,sent,output>>
Expire == /\ timer /\ age = 2 /\ Clear /\ output' = output \o prefix
          /\ UNCHANGED <<context,owner,sent>>
Change == /\ context < 3 /\ context' = context+1 /\ Clear
          /\ owner' = owner /\ sent' = <<>> /\ output' = <<>>
Next == (\E k \in {"A","B","C"} : Type(k)) \/ Tick \/ Pause \/ Resume
        \/ Expire \/ Change \/ UNCHANGED vars
RECURSIVE Expand(_)
Expand(seq) == IF Len(seq) = 0 THEN <<>>
               ELSE (IF Head(seq) = "ABC" THEN <<"A","B","C">> ELSE <<Head(seq)>>)
                      \o Expand(Tail(seq))
Correct == /\ (prefix # <<>> => owner = context)
           /\ (timer <=> (prefix # <<>> /\ paused = FALSE))
           /\ (paused => (prefix # <<>> /\ age < 2))
           /\ (Expand(output) \o prefix = sent)
=======================================================================
