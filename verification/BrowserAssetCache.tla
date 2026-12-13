----------------------- MODULE BrowserAssetCache -----------------------
EXTENDS Integers, FiniteSets

\* Models createPainter() in infrastructure/browser/host.js:
\* async loadAsset(key, version) racing with newer versions, unloadAsset(key),
\* dispose(), and per-frame inline texture eviction in present().

CONSTANTS Keys, Versions, Textures

VARIABLES assets, pending, inflight, paintedVer, textures, disposed

vars == <<assets, pending, inflight, paintedVer, textures, disposed>>

Init ==
    /\ assets = [k \in Keys |-> 0]
    /\ pending = [k \in Keys |-> 0]
    /\ inflight = {}
    /\ paintedVer = [k \in Keys |-> 0]
    /\ textures = {}
    /\ disposed = FALSE

\* Start async decode for (k, v). Overwrites pending[k] with latest token v.
StartLoad(k, v) ==
    /\ ~disposed
    /\ v > assets[k] /\ v > pending[k]
    /\ pending' = [pending EXCEPT ![k] = v]
    /\ inflight' = inflight \cup {<<k, v>>}
    /\ UNCHANGED <<assets, paintedVer, textures, disposed>>

\* Async image.decode() resolves out of order. Only commits if not disposed and
\* this decode is still the latest pending token for key k.
CompleteLoad(req) ==
    LET k == req[1]
        v == req[2]
    IN
    /\ inflight' = inflight \ {req}
    /\ IF ~disposed /\ pending[k] = v THEN
          /\ assets' = [assets EXCEPT ![k] = v]
          /\ pending' = [pending EXCEPT ![k] = 0]
       ELSE
          /\ UNCHANGED <<assets, pending>>
    /\ UNCHANGED <<paintedVer, textures, disposed>>

Unload(k) ==
    /\ ~disposed
    /\ pending' = [pending EXCEPT ![k] = 0]
    /\ assets' = [assets EXCEPT ![k] = 0]
    /\ UNCHANGED <<inflight, paintedVer, textures, disposed>>

\* Frame present(commands) draws an asset only when assets[k] == reqVer and
\* evicts any inline textures not in the frame's used set.
Present(k, reqVer, usedTex) ==
    /\ ~disposed
    /\ paintedVer' = [paintedVer EXCEPT ![k] = IF assets[k] = reqVer THEN reqVer ELSE 0]
    /\ textures' = usedTex
    /\ UNCHANGED <<assets, pending, inflight, disposed>>

Dispose ==
    /\ ~disposed
    /\ disposed' = TRUE
    /\ assets' = [k \in Keys |-> 0]
    /\ pending' = [k \in Keys |-> 0]
    /\ textures' = {}
    /\ UNCHANGED <<inflight, paintedVer>>

Next ==
    \/ \E k \in Keys, v \in Versions : StartLoad(k, v)
    \/ \E req \in inflight : CompleteLoad(req)
    \/ \E k \in Keys : Unload(k)
    \/ \E k \in Keys, v \in Versions, u \in SUBSET Textures : Present(k, v, u)
    \/ Dispose
    \/ UNCHANGED vars

\* A committed asset version can never regress to an older version unless unloaded/disposed.
NoStaleAssetCommit ==
    [][\A k \in Keys : (assets'[k] > 0 /\ assets[k] > 0) => assets'[k] >= assets[k]]_vars

\* After dispose, no asset or inline texture can ever be resurrected.
NoDisposedResurrection ==
    disposed => ((\A k \in Keys : assets[k] = 0 /\ pending[k] = 0) /\ textures = {})

\* Present never paints a version that does not exist in assets (unless skipped as 0).
PaintedVersionValid ==
    \A k \in Keys : paintedVer[k] \in {0} \cup Versions
=============================================================================
