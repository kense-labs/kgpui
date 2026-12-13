------------------------- MODULE WasmWorkerPool -------------------------
EXTENDS Integers, Sequences, FiniteSets

\* Models infrastructure/browser/worker.js:
\* Bounded Web Worker pool executing wasm32-wasip1 jobs with FIFO queue,
\* cancellation (queued & in-flight), worker crash recovery, and dispose().

CONSTANTS Workers, MaxJobs

VARIABLES queue, running, canceled, delivered, nextJob, disposed

vars == <<queue, running, canceled, delivered, nextJob, disposed>>

Init ==
    /\ queue = <<>>
    /\ running = {}
    /\ canceled = {}
    /\ delivered = {}
    /\ nextJob = 1
    /\ disposed = FALSE

Submit ==
    /\ ~disposed
    /\ nextJob <= MaxJobs
    /\ queue' = Append(queue, nextJob)
    /\ nextJob' = nextJob + 1
    /\ UNCHANGED <<running, canceled, delivered, disposed>>

IdleWorkers == Workers \ { r[1] : r \in running }

Dispatch ==
    /\ ~disposed
    /\ Len(queue) > 0
    /\ IdleWorkers # {}
    /\ LET j == Head(queue)
       IN \E w \in IdleWorkers :
            /\ queue' = Tail(queue)
            /\ running' = IF j \in canceled THEN running ELSE running \cup {<<w, j>>}
            /\ UNCHANGED <<canceled, delivered, nextJob, disposed>>

Complete(r) ==
    /\ ~disposed
    /\ r \in running
    /\ running' = running \ {r}
    /\ delivered' = IF r[2] \in canceled THEN delivered ELSE delivered \cup {r[2]}
    /\ UNCHANGED <<queue, canceled, nextJob, disposed>>

\* Worker crash/trap frees slot without delivering result; pool continues draining.
WorkerCrash(r) ==
    /\ ~disposed
    /\ r \in running
    /\ running' = running \ {r}
    /\ UNCHANGED <<queue, canceled, delivered, nextJob, disposed>>

\* Cancel a queued job before dispatch.
CancelQueued(j) ==
    /\ ~disposed
    /\ j >= 1 /\ j < nextJob
    /\ j \notin delivered /\ j \notin canceled
    /\ \A r \in running : r[2] # j
    /\ canceled' = canceled \cup {j}
    /\ UNCHANGED <<queue, running, delivered, nextJob, disposed>>

\* Cancel an in-flight job by terminating its worker immediately (freeing the slot).
CancelActive(r) ==
    /\ ~disposed
    /\ r \in running
    /\ running' = running \ {r}
    /\ canceled' = canceled \cup {r[2]}
    /\ UNCHANGED <<queue, delivered, nextJob, disposed>>

\* Worker WASM init compile failure drains queued jobs cleanly without deadlock.
InitFail ==
    /\ ~disposed /\ running = {} /\ Len(queue) > 0
    /\ queue' = <<>>
    /\ UNCHANGED <<running, canceled, delivered, nextJob, disposed>>

Dispose ==
    /\ ~disposed
    /\ disposed' = TRUE
    /\ queue' = <<>>
    /\ running' = {}
    /\ UNCHANGED <<canceled, delivered, nextJob>>

Next ==
    \/ Submit
    \/ Dispatch
    \/ \E r \in running : Complete(r) \/ WorkerCrash(r) \/ CancelActive(r)
    \/ \E j \in 1..MaxJobs : CancelQueued(j)
    \/ InitFail
    \/ Dispose
    \/ UNCHANGED vars

BoundedConcurrency ==
    Cardinality(running) <= Cardinality(Workers)

NoDuplicateWorker ==
    \A r1 \in running, r2 \in running : r1[1] = r2[1] => r1 = r2

NoCanceledDelivery ==
    (delivered \cap canceled) = {}

DisposedClean ==
    disposed => (running = {} /\ queue = <<>>)

NoPostDisposeDelivery ==
    [][disposed => delivered' = delivered]_vars
=============================================================================
