---------------------- MODULE WindowPresentation ----------------------
EXTENDS Naturals
\* The child may sample the OS several times before the parent requests
\* another frame, including between begin and finish.
VARIABLES blocked, paused, pending, cache, pixel, owed, safe, requested
vars == <<blocked, paused, pending, cache, pixel, owed, safe, requested>>
Init == /\ blocked = FALSE /\ paused = FALSE /\ pending = FALSE
        /\ cache = 0 /\ pixel = 0 /\ owed = FALSE
        /\ safe = TRUE /\ requested = TRUE
Poll(hide) ==
    /\ blocked' = hide /\ paused' = (paused \/ hide)
    /\ owed' = (owed \/ hide)
    /\ UNCHANGED <<pending, cache, pixel, safe, requested>>
Idle ==
    /\ cache # 0 /\ ~paused
    /\ pixel' = cache
    /\ safe' = (safe /\ ~blocked /\ ~owed)
    /\ UNCHANGED <<blocked, paused, pending, cache, owed, requested>>
Begin ==
    /\ ~pending /\ pending' = TRUE
    /\ requested' = (requested /\ ((owed /\ ~blocked) => paused))
    /\ UNCHANGED <<blocked, paused, cache, pixel, owed, safe>>
Defer ==
    /\ pending /\ pending' = FALSE
    /\ paused' = TRUE
    /\ UNCHANGED <<blocked, cache, pixel, owed, safe, requested>>
Finish(scene) ==
    /\ pending /\ pending' = FALSE
    /\ cache' = scene
    /\ IF blocked
       THEN UNCHANGED <<pixel, paused, owed>>
       ELSE /\ pixel' = scene /\ paused' = FALSE /\ owed' = FALSE
    /\ safe' = (safe /\ (blocked => pixel' = pixel))
    /\ UNCHANGED <<blocked, requested>>
Next == Poll(TRUE) \/ Poll(FALSE) \/ Idle \/ Begin \/ Defer \/ (\E scene \in 1..2 : Finish(scene))
NoHiddenDraw == safe
Recovery == requested /\ (owed => paused)
Latest == ~paused => pixel = cache
=======================================================================
