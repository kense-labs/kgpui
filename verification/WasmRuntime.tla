-------------------------- MODULE WasmRuntime --------------------------
EXTENDS Integers, Sequences

\* Models infrastructure/browser/host.js WASI execution in both JSPI stream
\* mode (persistent single WASM instance suspended on fd_read) and command mode
\* (one fresh WASI instance per event), plus chunked stdin transfer and dispose.

CONSTANTS MaxEvents

VARIABLES mode, instances, phase, outBuf, painted, inQueue, remaining,
          delivered, activeReads, disposed, eventsSent

vars == <<mode, instances, phase, outBuf, painted, inQueue, remaining,
          delivered, activeReads, disposed, eventsSent>>

Init ==
    /\ mode \in {"stream", "command"}
    /\ instances = 0
    /\ phase = "idle"
    /\ outBuf = 0
    /\ painted = 0
    /\ inQueue = <<>>
    /\ remaining = <<>>
    /\ delivered = <<>>
    /\ activeReads = 0
    /\ disposed = FALSE
    /\ eventsSent = 0

\* Host enqueues a new serialized browser event (1..MaxEvents) when live.
EnqueueEvent ==
    /\ ~disposed
    /\ eventsSent < MaxEvents
    /\ eventsSent' = eventsSent + 1
    /\ inQueue' = Append(inQueue, eventsSent')
    /\ UNCHANGED <<mode, instances, phase, outBuf, painted, remaining,
                   delivered, activeReads, disposed>>

\* Stream mode spawns exactly one persistent WASM instance.
StartStream ==
    /\ mode = "stream" /\ ~disposed /\ phase = "idle" /\ instances = 0
    /\ instances' = 1
    /\ phase' = "running"
    /\ UNCHANGED <<mode, outBuf, painted, inQueue, remaining, delivered,
                   activeReads, disposed, eventsSent>>

\* WASM emits a frame into stdout buffer while running.
EmitFrame ==
    /\ phase = "running" /\ outBuf = 0
    /\ outBuf' = 1
    /\ UNCHANGED <<mode, instances, phase, painted, inQueue, remaining,
                   delivered, activeReads, disposed, eventsSent>>

\* Stream mode fd_read flushes stdout frame via paint() before blocking on input.
StreamBeginRead ==
    /\ mode = "stream" /\ phase = "running" /\ activeReads = 0
    /\ activeReads' = 1
    /\ painted' = IF ~disposed /\ outBuf > 0 THEN painted + outBuf ELSE painted
    /\ outBuf' = 0
    /\ phase' = IF Len(remaining) > 0 THEN "transferring" ELSE "suspended"
    /\ UNCHANGED <<mode, instances, inQueue, remaining, delivered,
                   disposed, eventsSent>>

\* Suspended stream receives the next queued event (broken into 2 chunks to
\* verify partial iovec transfer order), or EOF when disposed.
StreamResume ==
    /\ mode = "stream" /\ phase = "suspended" /\ activeReads = 1
    /\ IF disposed THEN
          /\ remaining' = <<>>
          /\ phase' = "transferring"
          /\ UNCHANGED inQueue
       ELSE
          /\ Len(inQueue) > 0
          /\ remaining' = <<Head(inQueue), Head(inQueue)>>
          /\ inQueue' = Tail(inQueue)
          /\ phase' = "transferring"
    /\ UNCHANGED <<mode, instances, outBuf, painted, delivered,
                   activeReads, disposed, eventsSent>>

\* Chunked transfer delivers either 1 chunk or 2 chunks per fd_read, or EOF (0 bytes).
StreamTransfer ==
    /\ mode = "stream" /\ phase = "transferring" /\ activeReads = 1
    /\ IF Len(remaining) = 0 THEN
          /\ phase' = "exited"
          /\ activeReads' = 0
          /\ UNCHANGED <<remaining, delivered>>
       ELSE
          /\ delivered' = Append(delivered, Head(remaining))
          /\ remaining' = Tail(remaining)
          /\ phase' = "running"
          /\ activeReads' = 0
    /\ UNCHANGED <<mode, instances, outBuf, painted, inQueue, disposed, eventsSent>>

\* Command mode invokes one WASI instance per queued event and paints on exit.
CommandRun ==
    /\ mode = "command" /\ ~disposed /\ phase = "idle" /\ Len(inQueue) > 0
    /\ instances' = instances + 1
    /\ delivered' = Append(Append(delivered, Head(inQueue)), Head(inQueue))
    /\ inQueue' = Tail(inQueue)
    /\ painted' = painted + 1
    /\ UNCHANGED <<mode, phase, outBuf, remaining, activeReads, disposed, eventsSent>>

\* Host disposes the view; no further paints are allowed afterwards.
Dispose ==
    /\ ~disposed
    /\ disposed' = TRUE
    /\ UNCHANGED <<mode, instances, phase, outBuf, painted, inQueue,
                   remaining, delivered, activeReads, eventsSent>>

Next ==
    \/ EnqueueEvent
    \/ StartStream
    \/ EmitFrame
    \/ StreamBeginRead
    \/ StreamResume
    \/ StreamTransfer
    \/ CommandRun
    \/ Dispose
    \/ UNCHANGED vars

SingleActiveRead == activeReads <= 1

FrameFlushBeforeBlock ==
    (phase = "suspended" \/ phase = "transferring") => outBuf = 0

StreamSingleInstance ==
    mode = "stream" => instances <= 1

NoPostDisposePaint ==
    [][disposed => painted' = painted]_vars

\* Chunks delivered to WASM are monotonically ordered (each event ID appears in
\* sequence without out-of-order delivery or duplication beyond its 2 chunks).
OrderedChunkDelivery ==
    \A i \in 2..Len(delivered) : delivered[i - 1] <= delivered[i]
=============================================================================
