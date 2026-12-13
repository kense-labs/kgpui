----------------------- MODULE BrowserPublication -----------------------
EXTENDS Integers, Sequences
\* One host owns window 1. The other window reuses the same node ID.
\* The model tracks one editable field and at most two events per batch.
VARIABLES epoch, generation, published, queue, staged, applied, serial
vars == <<epoch, generation, published, queue, staged, applied, serial>>
Init == /\ epoch = 0 /\ generation = 1 /\ published = 0
        /\ queue = <<>> /\ staged = <<>> /\ applied = <<>> /\ serial = 0
Publish ==
    /\ epoch < 3
    /\ epoch' = epoch + 1 /\ published' = generation
    /\ queue' = <<>> /\ staged' = <<>>
    /\ UNCHANGED <<generation, applied, serial>>
Rebuild ==
    /\ generation < 3 /\ generation' = generation + 1
    /\ UNCHANGED <<epoch, published, queue, staged, applied, serial>>
Receive(w,e) ==
    /\ epoch > 0 /\ published = generation /\ serial < 4 /\ Len(queue) < 2
    /\ w = 1 /\ e = epoch
    /\ serial' = serial + 1
    /\ queue' = Append(queue, <<w,e,generation,serial'>>)
    /\ UNCHANGED <<epoch,generation,published,staged,applied>>
Drain ==
    /\ staged' = IF published = generation THEN queue ELSE <<>>
    /\ queue' = <<>>
    /\ UNCHANGED <<epoch,generation,published,applied,serial>>
Apply ==
    /\ Len(staged) > 0 /\ generation = published /\ Len(applied) < 5
    /\ applied' = applied \o staged
    /\ staged' = <<>>
    /\ UNCHANGED <<epoch,generation,published,queue,serial>>
\* Failed publications and rejected requests stutter.
Next == Publish \/ Rebuild \/ Drain \/ Apply
        \/ (\E w \in 1..2, e \in 0..3 : Receive(w,e)) \/ UNCHANGED vars
Current(batch) == \A i \in 1..Len(batch) :
    /\ batch[i][1] = 1 /\ batch[i][2] = epoch /\ batch[i][3] = published
Isolation == Current(queue) /\ Current(staged)
Fresh == [][Len(applied') > Len(applied) => generation = published]_vars
OrderedOnce == /\ Len(applied) <= serial
               /\ \A i \in 2..Len(applied) : applied[i-1][4] < applied[i][4]
=============================================================================
