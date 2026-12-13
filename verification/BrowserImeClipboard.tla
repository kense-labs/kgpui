---------------------- MODULE BrowserImeClipboard ----------------------
EXTENDS Integers, Sequences

\* Models infrastructure/browser_platform.k:
\* Single-field IME composition ownership across focus changes and blur, plus
\* monotonic sequence-guarded clipboard reads racing with local writes.

CONSTANTS Fields, MaxSeq

VARIABLES focused, focus, imeActive, imeField, commits, clipSeq, clipVal

vars == <<focused, focus, imeActive, imeField, commits, clipSeq, clipVal>>

Init ==
    /\ focused = TRUE
    /\ focus = 1
    /\ imeActive = FALSE
    /\ imeField = 0
    /\ commits = <<>>
    /\ clipSeq = 0
    /\ clipVal = 0

Blur ==
    /\ focused
    /\ focused' = FALSE
    /\ imeActive' = FALSE
    /\ imeField' = 0
    /\ UNCHANGED <<focus, commits, clipSeq, clipVal>>

FocusWindow ==
    /\ ~focused
    /\ focused' = TRUE
    /\ UNCHANGED <<focus, imeActive, imeField, commits, clipSeq, clipVal>>

FocusField(f) ==
    /\ focused /\ f \in Fields /\ f # focus
    /\ focus' = f
    /\ imeActive' = FALSE
    /\ imeField' = 0
    /\ UNCHANGED <<focused, commits, clipSeq, clipVal>>

ImeStart(f) ==
    /\ focused /\ f = focus /\ ~imeActive
    /\ imeActive' = TRUE
    /\ imeField' = f
    /\ UNCHANGED <<focused, focus, commits, clipSeq, clipVal>>

ImeCommit(f) ==
    /\ focused /\ imeActive /\ f = imeField /\ f = focus
    /\ Len(commits) < 3
    /\ commits' = Append(commits, <<imeField, focus>>)
    /\ imeActive' = FALSE
    /\ imeField' = 0
    /\ UNCHANGED <<focused, focus, clipSeq, clipVal>>

ImeCancel ==
    /\ imeActive
    /\ imeActive' = FALSE
    /\ imeField' = 0
    /\ UNCHANGED <<focused, focus, commits, clipSeq, clipVal>>

ClipWrite(v) ==
    /\ clipSeq < MaxSeq
    /\ clipSeq' = clipSeq + 1
    /\ clipVal' = v
    /\ UNCHANGED <<focused, focus, imeActive, imeField, commits>>

\* Async host clipboard read may arrive with any sequence 1..MaxSeq; stale reads
\* (seq <= clipSeq) are rejected without modifying clipVal.
ClipRead(s, v) ==
    /\ IF s > clipSeq THEN
          /\ clipSeq' = s
          /\ clipVal' = v
       ELSE
          /\ UNCHANGED <<clipSeq, clipVal>>
    /\ UNCHANGED <<focused, focus, imeActive, imeField, commits>>

Next ==
    \/ Blur
    \/ FocusWindow
    \/ \E f \in Fields : FocusField(f) \/ ImeStart(f) \/ ImeCommit(f)
    \/ ImeCancel
    \/ \E v \in 1..2 : ClipWrite(v)
    \/ \E s \in 1..MaxSeq, v \in 1..2 : ClipRead(s, v)
    \/ UNCHANGED vars

NoOrphanPreedit ==
    imeActive => (focused /\ focus = imeField)

NoCrossFieldCommit ==
    \A i \in 1..Len(commits) : commits[i][1] = commits[i][2]

ClipboardMonotonic ==
    [][clipSeq' >= clipSeq]_vars

NoStaleOverwrite ==
    [][clipVal' # clipVal => clipSeq' > clipSeq]_vars
=============================================================================
