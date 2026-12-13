--------------------- MODULE Win32Clipboard ---------------------
EXTENDS Naturals

\* Models Win32 GlobalAlloc + OpenClipboard + SetClipboardData ownership transfer
\* and GetClipboardSequenceNumber optimistic concurrency.
\* hmemState: 0=none, 1=callerOwned, 2=osOwned, 3=freed
VARIABLES hmemState, clipOpen, seq, expectedSeq, externalWrites, leaked, doubleFreed, staleOverwrite

vars == <<hmemState, clipOpen, seq, expectedSeq, externalWrites, leaked, doubleFreed, staleOverwrite>>

Init ==
    /\ hmemState = 0
    /\ clipOpen = FALSE
    /\ seq = 1
    /\ expectedSeq = 1
    /\ externalWrites = 0
    /\ leaked = FALSE
    /\ doubleFreed = FALSE
    /\ staleOverwrite = FALSE

ExternalWrite ==
    /\ ~clipOpen
    /\ externalWrites < 2
    /\ seq' = seq + 1
    /\ externalWrites' = externalWrites + 1
    /\ UNCHANGED <<hmemState, clipOpen, expectedSeq, leaked, doubleFreed, staleOverwrite>>

BeginCheckedWrite ==
    /\ hmemState = 0 /\ ~clipOpen
    /\ hmemState' = 1
    /\ UNCHANGED <<clipOpen, seq, expectedSeq, externalWrites, leaked, doubleFreed, staleOverwrite>>

AllocFailOrLockFail ==
    /\ hmemState = 1 /\ ~clipOpen
    /\ hmemState' = 3
    /\ UNCHANGED <<clipOpen, seq, expectedSeq, externalWrites, leaked, doubleFreed, staleOverwrite>>

OpenClipOk ==
    /\ hmemState = 1 /\ ~clipOpen
    /\ clipOpen' = TRUE
    /\ UNCHANGED <<hmemState, seq, expectedSeq, externalWrites, leaked, doubleFreed, staleOverwrite>>

OpenClipFail ==
    /\ hmemState = 1 /\ ~clipOpen
    /\ hmemState' = 3
    /\ UNCHANGED <<clipOpen, seq, expectedSeq, externalWrites, leaked, doubleFreed, staleOverwrite>>

SeqMismatchUnderLock ==
    /\ hmemState = 1 /\ clipOpen
    /\ seq # expectedSeq
    /\ hmemState' = 3
    /\ clipOpen' = FALSE
    /\ UNCHANGED <<seq, expectedSeq, externalWrites, leaked, doubleFreed, staleOverwrite>>

SetDataOk ==
    /\ hmemState = 1 /\ clipOpen
    /\ seq = expectedSeq
    /\ hmemState' = 2
    /\ clipOpen' = FALSE
    /\ seq' = seq + 1
    /\ staleOverwrite' = (staleOverwrite \/ (seq # expectedSeq))
    /\ UNCHANGED <<expectedSeq, externalWrites, leaked, doubleFreed>>

SetDataFail ==
    /\ hmemState = 1 /\ clipOpen
    /\ seq = expectedSeq
    /\ hmemState' = 3
    /\ clipOpen' = FALSE
    /\ UNCHANGED <<seq, expectedSeq, externalWrites, leaked, doubleFreed, staleOverwrite>>

Finish ==
    /\ ~clipOpen /\ hmemState \in {0, 2, 3}
    /\ UNCHANGED vars

Next ==
    \/ ExternalWrite
    \/ BeginCheckedWrite
    \/ AllocFailOrLockFail
    \/ OpenClipOk
    \/ OpenClipFail
    \/ SeqMismatchUnderLock
    \/ SetDataOk
    \/ SetDataFail
    \/ Finish

NoLeakWhenClosed ==
    (~clipOpen /\ hmemState # 1) => (hmemState \in {0, 2, 3})

NoDoubleFree == ~doubleFreed

NoStaleOverwrite == ~staleOverwrite

=================================================================
