----------------------- MODULE AccessibleTransport -----------------------
EXTENDS Naturals
\* Two children may use the same semantic ID and revision. A delayed
\* request carries the identity of the child and its publication.
Windows == {1,2}
VARIABLES active, version, queue, frame, staged, delivered, safe
vars == <<active,version,queue,frame,staged,delivered,safe>>
None == [source |-> 0, epoch |-> 0]
Init == /\ active = 1 /\ version = [w \in Windows |-> 1]
        /\ queue = None /\ frame = None /\ staged = None
        /\ delivered = FALSE /\ safe = TRUE
Request(w) ==
    /\ queue = None /\ frame = None /\ staged = None
    /\ queue' = [source |-> w, epoch |-> version[w]]
    /\ delivered' = FALSE
    /\ UNCHANGED <<active,version,frame,staged,safe>>
Publish(w) ==
    /\ version[w] < 3
    /\ version' = [version EXCEPT ![w] = @ + 1]
    /\ frame' = IF frame.source = w THEN None ELSE frame
    /\ staged' = IF staged.source = w THEN None ELSE staged
    /\ UNCHANGED <<queue,active,delivered,safe>>
Receive ==
    /\ queue # None
    /\ frame' = IF queue.epoch = version[queue.source] /\ queue.source = active THEN queue ELSE None
    /\ queue' = None
    /\ UNCHANGED <<active,version,staged,delivered,safe>>
Drain ==
    /\ frame # None
    /\ staged' = IF frame.source = active THEN frame ELSE None
    /\ frame' = None
    /\ UNCHANGED <<active,version,queue,delivered,safe>>
Apply ==
    /\ staged # None
    /\ LET accept == staged.source = active
       IN /\ safe' = (safe /\ (accept => (~delivered /\ staged.source = active /\ staged.epoch = version[active])))
          /\ delivered' = accept
    /\ staged' = None
    /\ UNCHANGED <<active,version,queue,frame>>
Switch ==
    /\ active' = 3-active
    /\ UNCHANGED <<version,queue,frame,staged,delivered,safe>>
Next == (\E w \in Windows : Request(w) \/ Publish(w)) \/ Switch \/ Receive \/ Drain \/ Apply
Fresh == \A x \in {frame,staged} : x # None => x.epoch = version[x.source]
Isolated == safe
===========================================================================
