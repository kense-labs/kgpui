------------------------- MODULE Normalization -------------------------
EXTENDS Integers, Sequences, FiniteSets
\* Four marks after one starter. Odd marks can compose, even marks remain.
VARIABLES marks, todo, ordered, previous, consumed
vars == <<marks, todo, ordered, previous, consumed>>
Class(i) == (marks[i] + 1) \div 2
Before(i,j) == Class(i) < Class(j) \/ (Class(i) = Class(j) /\ i < j)
Init ==
    /\ marks \in [1..4 -> 1..4]
    /\ todo = 1..4 /\ ordered = <<>> /\ previous = 0 /\ consumed = {}
Step(i) ==
    /\ i \in todo
    /\ \A j \in todo : ~Before(j,i)
    /\ todo' = todo \ {i}
    /\ ordered' = Append(ordered,i)
    /\ IF marks[i] % 2 = 1 /\ previous < Class(i)
       THEN /\ consumed' = consumed \cup {i} /\ previous' = previous
       ELSE /\ previous' = Class(i) /\ consumed' = consumed
    /\ UNCHANGED marks
Next == (\E i \in todo : Step(i)) \/ (todo = {} /\ UNCHANGED vars)
Correct ==
    /\ \A k \in DOMAIN ordered :
         k = 1 + Cardinality({j \in 1..4 : Before(j,ordered[k])})
    /\ consumed = {i \in (1..4 \ todo) :
         marks[i] % 2 = 1 /\ \A j \in 1..(i-1) : marks[j] # marks[i]+1}
========================================================================
