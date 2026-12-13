--------------------- MODULE FrameCallbacks ---------------------
EXTENDS Naturals, Sequences
Owners == {1,2}
Owner(id) == 1 + ((id-1) % 2)
VARIABLES queue, active, limit, nextId, todo, done, paused, safe
vars == <<queue,active,limit,nextId,todo,done,paused,safe>>
For(q,w) == SelectSeq(q,LAMBDA id: Owner(id) = w)
Without(q,i) == SelectSeq(q,LAMBDA id: id # i)
Init == /\ queue = <<1,2,3>> /\ active = 0 /\ limit = 0 /\ nextId = 4
        /\ todo = <<>> /\ done = {} /\ paused = {} /\ safe = TRUE
Enqueue == /\ nextId <= 6
           /\ queue' = Append(queue,nextId) /\ nextId' = nextId+1
           /\ UNCHANGED <<active,limit,todo,done,paused,safe>>
Start(w) == /\ active = 0 /\ w \notin paused /\ For(queue,w) # <<>>
            /\ active' = w /\ limit' = nextId-1 /\ todo' = For(queue,w)
            /\ UNCHANGED <<queue,nextId,done,paused,safe>>
Cancel(i) == /\ i \in 1..(nextId-1)
             /\ queue' = Without(queue,i) /\ todo' = Without(todo,i)
             /\ UNCHANGED <<active,limit,nextId,done,paused,safe>>
Hide(w) == /\ paused' = IF w \in paused THEN paused \ {w} ELSE paused \cup {w}
           /\ UNCHANGED <<queue,active,limit,nextId,todo,done,safe>>
Close(w) == /\ queue' = SelectSeq(queue,LAMBDA i: Owner(i) # w)
            /\ todo' = IF active = w THEN <<>> ELSE todo
            /\ UNCHANGED <<active,limit,nextId,done,paused,safe>>
Eligible == SelectSeq(For(queue,active),LAMBDA i: i <= limit)
Deliver ==
    /\ active # 0 /\ active \notin paused /\ Eligible # <<>>
    /\ LET i == Head(Eligible)
       IN /\ queue' = Without(queue,i) /\ done' = done \cup {i}
          /\ safe' = (safe /\ i \notin done /\ i = Head(todo))
    /\ todo' = Tail(todo)
    /\ UNCHANGED <<active,limit,nextId,paused>>
Finish == /\ active # 0 /\ (active \in paused \/ Eligible = <<>>)
          /\ active' = 0 /\ todo' = <<>> /\ limit' = 0
          /\ UNCHANGED <<queue,nextId,done,paused,safe>>
Next == Enqueue \/ Deliver \/ Finish \/ (\E i \in 1..6: Cancel(i))
        \/ (\E w \in Owners: Start(w) \/ Hide(w) \/ Close(w))
Snapshot == todo = Eligible
Once == safe /\ (\A i \in DOMAIN queue: queue[i] \notin done)
=================================================================
