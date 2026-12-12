------------------------- MODULE VisualGroups -------------------------
EXTENDS Naturals, Sequences, FiniteSets
\* One resolved directional span. A group covers one or more graphemes
\* and has one advance, even when it contains additional attached marks.
Edges == <<0,1,5,7,9,12>>
N == Len(Edges)-1
VARIABLES rtl, cut, cursor, groups, used, stops, seen
vars == <<rtl,cut,cursor,groups,used,stops,seen>>
Init ==
    /\ rtl \in BOOLEAN /\ cut \in 1..N
    /\ cursor = 1 /\ groups = <<>> /\ used = 0
    /\ stops = <<>> /\ seen = {}
Group(k) ==
    /\ cursor <= cut /\ k \in cursor..cut
    /\ groups' = Append(groups, <<cursor,k>>)
    /\ cursor' = k+1
    /\ UNCHANGED <<rtl,cut,used,stops,seen>>
Place ==
    /\ cursor > cut /\ used < Len(groups)
    /\ LET i == IF rtl THEN Len(groups)-used ELSE used+1
           first == groups[i][1]
           last == groups[i][2]
           a == IF used = 0 THEN 0 ELSE 1
           next == [j \in 1..(last-first+2-a) |->
              Edges[IF rtl THEN last+2-j-a ELSE first+j+a-1]]
       IN /\ stops' = stops \o next
          /\ seen' = seen \cup (first..last)
    /\ used' = used+1
    /\ UNCHANGED <<rtl,cut,cursor,groups>>
Done == /\ cursor > cut /\ used = Len(groups) /\ UNCHANGED vars
Next == Place \/ Done \/ (\E k \in 1..N : Group(k))
Order == \A j \in 1..Len(stops) : stops[j] = Edges[IF rtl THEN cut+2-j ELSE j]
Coverage == (cursor > cut /\ used = Len(groups)) => (seen = 1..cut /\ Len(stops) = cut+1)
NoDuplicate == used > 0 => Len(stops) = Cardinality(seen)+1
=======================================================================
