------------------------- MODULE MarkTransport -------------------------
EXTENDS Naturals, Sequences
\* A child reports a sequence of ordinary events (0) and references to
\* preedit payloads. Every poll starts numbering its marks at one.
VARIABLES events, payloads, expected, base, local, generation, done
vars == <<events,payloads,expected,base,local,generation,done>>
Init == /\ events = <<>> /\ payloads = <<>> /\ expected = <<>>
        /\ base = 0 /\ local = 0 /\ generation = 1 /\ done = FALSE
Mark(m) ==
    /\ events' = Append(events,base + local + 1)
    /\ payloads' = Append(payloads,<<generation,m>>)
    /\ expected' = Append(expected,<<generation,m>>)
    /\ local' = local + 1
    /\ UNCHANGED <<base,generation,done>>
Plain ==
    /\ events' = Append(events,0)
    /\ expected' = Append(expected,<<generation,0>>)
    /\ UNCHANGED <<base,local,payloads,generation,done>>
Poll ==
    /\ local > 0
    /\ base' = Len(payloads)
    /\ local' = 0
    /\ UNCHANGED <<events,payloads,expected,generation,done>>
Replace ==
    /\ generation = 1
    /\ generation' = 2
    /\ events' = <<>> /\ payloads' = <<>> /\ expected' = <<>>
    /\ base' = 0 /\ local' = 0
    /\ UNCHANGED done
Report ==
    /\ done' = TRUE
    /\ UNCHANGED <<events,payloads,expected,base,local,generation>>
Next == IF done THEN UNCHANGED vars ELSE
        Report \/ Replace \/ Poll \/ (Len(events) < 5 /\ (Plain \/ (\E m \in 1..2 : Mark(m))))
Current == \A j \in 1..Len(payloads) : payloads[j][1] = generation
Ordered == done => (\A i \in 1..Len(events) :
   IF events[i] = 0 THEN expected[i] = <<generation,0>>
   ELSE events[i] \in 1..Len(payloads) /\ payloads[events[i]] = expected[i])
Dense == done => SelectSeq(events,LAMBDA x : x # 0) = [i \in 1..Len(payloads) |-> i]
========================================================================
