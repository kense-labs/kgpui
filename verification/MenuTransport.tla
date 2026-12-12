------------------------- MODULE MenuTransport -------------------------
EXTENDS Naturals, Sequences
\* Keys may invoke a listener before the default or suppress it. Menus carry
\* only item slots and the number of preceding batches, never action IDs.
VARIABLES keys, pending, epoch, expected, actual, done
Vars == <<keys,pending,epoch,expected,actual,done>>
Init == /\ keys = <<>> /\ pending = <<>> /\ epoch = 1
        /\ expected = <<>> /\ actual = <<>> /\ done = FALSE
Key(mode) ==
       /\ keys' = Append(keys,mode)
       /\ expected' = expected \o CASE mode = 0 -> <<1>>
                                   [] mode = 1 -> <<2,1>>
                                   [] OTHER -> <<2>>
       /\ UNCHANGED <<pending,epoch,actual,done>>
Command(s) ==
    /\ pending' = Append(pending,[before |-> Len(keys), slot |-> s])
    /\ expected' = Append(expected,10*epoch+s)
    /\ UNCHANGED <<keys,epoch,actual,done>>
Replace ==
    /\ epoch < 3 /\ epoch' = epoch + 1 /\ pending' = <<>>
    /\ expected' = SelectSeq(expected,LAMBDA x : x <= 2)
    /\ UNCHANGED <<keys,actual,done>>
RECURSIVE Merge(_,_,_,_)
Merge(at,n,q,v) ==
    IF Len(q) > 0 /\ Head(q).before = at
    THEN <<10*v + Head(q).slot>> \o Merge(at,n,Tail(q),v)
    ELSE IF at < Len(n)
         THEN LET mode == n[at+1]
                  handler == IF mode = 0 THEN <<>> ELSE <<2>>
                  default == IF mode = 2 THEN <<>> ELSE <<1>>
              IN handler \o default \o Merge(at+1,n,q,v)
         ELSE <<>>
Receive(current) ==
    /\ done' = TRUE
    /\ expected' = IF current THEN expected ELSE SelectSeq(expected,LAMBDA x : x <= 2)
    /\ actual' = Merge(0,keys,IF current THEN pending ELSE <<>>,epoch)
    /\ UNCHANGED <<keys,pending,epoch>>
Next ==
    \/ /\ ~done /\ Len(expected) < 6 /\ ((\E mode \in 0..2 : Key(mode)) \/ Command(1) \/ Command(2))
    \/ /\ ~done /\ Replace
    \/ /\ ~done /\ (\E current \in BOOLEAN : Receive(current))
    \/ /\ done /\ UNCHANGED Vars
PreserveOrder == done => actual = expected
=============================================================================
