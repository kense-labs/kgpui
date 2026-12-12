------------------------- MODULE MenuTransport -------------------------
EXTENDS Naturals, Sequences
\* A graphics batch produces one ordinary action. The menu stream carries
\* only item slots and the number of preceding batches, never action IDs.
VARIABLES keys, pending, epoch, expected, actual, done
Vars == <<keys,pending,epoch,expected,actual,done>>
Init == /\ keys = 0 /\ pending = <<>> /\ epoch = 1
        /\ expected = <<>> /\ actual = <<>> /\ done = FALSE
Key == /\ keys' = keys + 1 /\ expected' = Append(expected,1)
       /\ UNCHANGED <<pending,epoch,actual,done>>
Command(s) ==
    /\ pending' = Append(pending,[before |-> keys, slot |-> s])
    /\ expected' = Append(expected,10*epoch+s)
    /\ UNCHANGED <<keys,epoch,actual,done>>
Replace ==
    /\ epoch < 3 /\ epoch' = epoch + 1 /\ pending' = <<>>
    /\ expected' = SelectSeq(expected,LAMBDA x : x = 1)
    /\ UNCHANGED <<keys,actual,done>>
RECURSIVE Merge(_,_,_,_)
Merge(at,n,q,v) ==
    IF Len(q) > 0 /\ Head(q).before = at
    THEN <<10*v + Head(q).slot>> \o Merge(at,n,Tail(q),v)
    ELSE IF at < n THEN <<1>> \o Merge(at+1,n,q,v) ELSE <<>>
Receive(current) ==
    /\ done' = TRUE
    /\ expected' = IF current THEN expected ELSE SelectSeq(expected,LAMBDA x : x = 1)
    /\ actual' = Merge(0,keys,IF current THEN pending ELSE <<>>,epoch)
    /\ UNCHANGED <<keys,pending,epoch>>
Next ==
    \/ /\ ~done /\ Len(expected) < 6 /\ (Key \/ Command(1) \/ Command(2))
    \/ /\ ~done /\ Replace
    \/ /\ ~done /\ (\E current \in BOOLEAN : Receive(current))
    \/ /\ done /\ UNCHANGED Vars
PreserveOrder == done => actual = expected
=============================================================================
