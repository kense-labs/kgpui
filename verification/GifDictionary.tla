------------------------- MODULE GifDictionary -------------------------
EXTENDS Naturals, Sequences
\* Two literals and three additional entries. The implementation stores a
\* prefix index plus a suffix. The reference stores complete strings.
VARIABLES links, words, prev, last, first, output
vars == <<links,words,prev,last,first,output>>
Base == <<<<0>>, <<1>>>>
Max == 5
RECURSIVE Expand(_)
Expand(i) == IF i <= 2 THEN Base[i]
             ELSE Append(Expand(links[i-2][1]),links[i-2][2])
Init ==
    /\ links = <<>> /\ words = Base
    /\ prev = 0 /\ last = <<>> /\ first = 0 /\ output = <<>>
Read(i) ==
    LET size == Len(words)
        text == IF i <= size THEN words[i] ELSE Append(last,last[1])
        emitted == IF i <= size THEN Expand(i) ELSE Append(Expand(prev),first)
        grow == prev > 0 /\ size < Max
    IN /\ output' = emitted /\ last' = text /\ prev' = i /\ first' = emitted[1]
       /\ words' = IF grow THEN Append(words,Append(last,text[1])) ELSE words
       /\ links' = IF grow THEN Append(links,<<prev,emitted[1]>>) ELSE links
Next == (links' = <<>> /\ words' = Base /\ prev' = 0 /\ last' = <<>> /\ first' = 0 /\ output' = <<>>) \/
    (\E i \in 1..Len(words) : Read(i)) \/
    (prev > 0 /\ Len(words) < Max /\ Read(Len(words)+1))
Correct ==
    /\ output = last
    /\ Len(words) = Len(links) + 2 /\ Len(words) <= Max
    /\ \A i \in 1..Len(links) : links[i][1] < i+2
    /\ \A i \in 1..Len(words) : Expand(i) = words[i]
    /\ IF prev = 0 THEN last = <<>> ELSE Expand(prev) = last /\ first = last[1]
=======================================================================
