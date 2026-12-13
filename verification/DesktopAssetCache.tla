---------------------- MODULE DesktopAssetCache ----------------------
EXTENDS Naturals

\* Models infrastructure/desktop.k::upload_asset + unload_asset + render
\* with monotonic version guard and in-place same-size GPU texture reuse.

Keys == 1..2
Versions == 1..3
Sizes == 1..2

VARIABLES ver, size, handle, nextHandle, staleRejected

vars == <<ver, size, handle, nextHandle, staleRejected>>

Init ==
    /\ ver = [k \in Keys |-> 0]
    /\ size = [k \in Keys |-> 0]
    /\ handle = [k \in Keys |-> 0]
    /\ nextHandle = 1
    /\ staleRejected = TRUE

Upload(k, v, s) ==
    IF ver[k] > 0 /\ v < ver[k] THEN
        \* Stale downgrade rejected without mutating handle or version.
        /\ staleRejected' = staleRejected
        /\ UNCHANGED <<ver, size, handle, nextHandle>>
    ELSE IF handle[k] # 0 /\ size[k] = s THEN
        \* Same-size update reuses existing GPU texture handle in place.
        /\ ver' = [ver EXCEPT ![k] = v]
        /\ UNCHANGED <<size, handle, nextHandle, staleRejected>>
    ELSE
        \* New upload or dimension change allocates a fresh handle.
        /\ nextHandle < 8
        /\ ver' = [ver EXCEPT ![k] = v]
        /\ size' = [size EXCEPT ![k] = s]
        /\ handle' = [handle EXCEPT ![k] = nextHandle]
        /\ nextHandle' = nextHandle + 1
        /\ UNCHANGED staleRejected

Unload(k) ==
    /\ ver[k] > 0
    /\ ver' = [ver EXCEPT ![k] = 0]
    /\ size' = [size EXCEPT ![k] = 0]
    /\ handle' = [handle EXCEPT ![k] = 0]
    /\ UNCHANGED <<nextHandle, staleRejected>>

Next ==
    \/ \E k \in Keys, v \in Versions, s \in Sizes : Upload(k, v, s)
    \/ \E k \in Keys : Unload(k)
    \/ UNCHANGED vars

\* While an asset remains loaded, its version can never regress.
NoStaleDowngrade ==
    [][\A k \in Keys : (ver[k] > 0 /\ ver'[k] > 0) => ver'[k] >= ver[k]]_vars

\* Active keys never share a GPU handle, and loaded keys always own a valid handle.
DistinctLiveHandles ==
    /\ \A k \in Keys : (ver[k] > 0) <=> (handle[k] > 0)
    /\ \A a \in Keys, b \in Keys :
        (a # b /\ handle[a] > 0 /\ handle[b] > 0) => handle[a] # handle[b]

========================================================================
