---------------------------- MODULE Clipboard ----------------------------
EXTENDS Naturals, Sequences
\* A cell models a selected string. Zero represents an empty selection.
\* Compare delayed per-focus routes against immediate keyboard dispatch.
VARIABLES fields, clip, queue, expected, board, steps
Vars == <<fields, clip, queue, expected, board, steps>>
Init == /\ fields = <<1,2>> /\ clip = 0 /\ queue = <<>>
        /\ expected = fields /\ board = clip /\ steps = 0
Record(i,op,ok) ==
    LET canWrite == ok /\ expected[i] # 0
        next == CASE op = "paste" /\ ok /\ board # 0 -> board
                  [] op = "cut" /\ canWrite -> 0
                  [] OTHER -> expected[i]
    IN /\ steps < 4
       /\ queue' = Append(queue, [target |-> i, kind |-> op, ack |-> ok])
       /\ steps' = steps + 1
       /\ expected' = [expected EXCEPT ![i] = next]
       /\ board' = IF op # "paste" /\ canWrite THEN expected[i] ELSE board
       /\ UNCHANGED <<fields,clip>>
Deliver ==
    /\ Len(queue) > 0
    /\ LET r == Head(queue)
           old == fields[r.target]
           wrote == r.kind # "paste" /\ old # 0 /\ r.ack
           read == r.kind = "paste" /\ r.ack /\ clip # 0
       IN /\ queue' = Tail(queue)
          /\ clip' = IF wrote THEN old ELSE clip
          /\ fields' = IF wrote /\ r.kind = "cut" THEN [fields EXCEPT ![r.target] = 0]
                        ELSE IF read THEN [fields EXCEPT ![r.target] = clip] ELSE fields
    /\ UNCHANGED <<expected,board,steps>>
Next == \/ \E i \in 1..2, op \in {"copy","cut","paste"}, ok \in BOOLEAN : Record(i,op,ok)
        \/ Deliver
        \/ /\ steps = 4 /\ Len(queue) = 0 /\ UNCHANGED Vars
Ordered == Len(queue) = 0 => (fields = expected /\ clip = board)
=============================================================================
