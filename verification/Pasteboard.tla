---------------------------- MODULE Pasteboard ----------------------------
EXTENDS Naturals
\* Abstract text hashes as collision-free IDs. A writer may change the
\* board between any two reads. Tags track the provenance of metadata.
VARIABLES generation, text, tag, phase, started, staged, meta, result, published, accepted
Vars == <<generation,text,tag,phase,started,staged,meta,result,published,accepted>>
Init == /\ generation = 1 /\ text = 1 /\ tag = 1 /\ phase = 0
        /\ started = 0 /\ staged = 0 /\ meta = 0
        /\ result = 0 /\ published = 0 /\ accepted = FALSE
Write ==
    /\ generation < 4 /\ generation' = generation + 1
    /\ text' \in {1,2} /\ tag' \in {0, tag, text'}
    /\ UNCHANGED <<phase,started,staged,meta,result,published,accepted>>
Begin ==
    /\ phase = 0 /\ phase' = 1 /\ started' = generation
    /\ UNCHANGED <<generation,text,tag,staged,meta,result,published,accepted>>
Sample ==
    /\ phase = 1 /\ phase' = 2 /\ staged' = text
    /\ UNCHANGED <<generation,text,tag,started,meta,result,published,accepted>>
Metadata ==
    /\ phase = 2 /\ phase' = 3 /\ meta' = IF tag = staged THEN tag ELSE 0
    /\ UNCHANGED <<generation,text,tag,started,staged,result,published,accepted>>
Publish ==
    /\ phase = 3 /\ phase' = 4 /\ accepted' = (started = generation)
    /\ result' = IF accepted' THEN staged ELSE result
    /\ published' = IF accepted' THEN meta ELSE published
    /\ UNCHANGED <<generation,text,tag,started,staged,meta>>
Next == \/ /\ phase < 4 /\ (Write \/ Begin \/ Sample \/ Metadata \/ Publish)
        \/ /\ phase = 4 /\ UNCHANGED Vars
Consistent == accepted => (started = generation /\ result = text)
Bound == published = 0 \/ published = result
Preserved == ~accepted => (result = 0 /\ published = 0)
=============================================================================
