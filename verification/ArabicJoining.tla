------------------------- MODULE ArabicJoining -------------------------
EXTENDS Naturals, FiniteSets
\* Logical joining across transparent marks, join-causing characters
\* and non-joining barriers. Forms are finalized one neighbor later.
N == 4
Types == {"U","R","L","D","C","T"}
Before == {"R","D","C"}
After == {"L","D","C"}
Letters == {"R","L","D"}
VARIABLES kinds, cursor, pending, forms
vars == <<kinds,cursor,pending,forms>>
Init ==
    /\ kinds \in [1..N -> Types]
    /\ cursor = 1 /\ pending = 0
    /\ forms = [i \in 1..N |-> "none"]
Read ==
    /\ cursor <= N
    /\ LET t == kinds[cursor]
           link == pending # 0 /\ t \in Before
           own == IF t \in Letters THEN IF link THEN "fina" ELSE "isol" ELSE "none"
           extended == IF link /\ forms[pending] # "none"
                       THEN [forms EXCEPT ![pending] = IF @ = "fina" THEN "medi" ELSE "init"]
                       ELSE forms
       IN /\ forms' = [extended EXCEPT ![cursor] = own]
          /\ pending' = IF t = "T" THEN pending ELSE IF t \in After THEN cursor ELSE 0
    /\ cursor' = cursor + 1
    /\ UNCHANGED kinds
Next == Read \/ (cursor > N /\ UNCHANGED vars)
Connected(a,b) ==
    /\ a < b /\ kinds[a] \in After /\ kinds[b] \in Before
    /\ \A j \in (a+1)..(b-1) : kinds[j] = "T"
Expected(i) ==
    LET prev == \E j \in 1..(i-1) : Connected(j,i)
        next == \E j \in (i+1)..(cursor-1) : Connected(i,j)
    IN IF kinds[i] \notin Letters THEN "none"
       ELSE IF prev THEN IF next THEN "medi" ELSE "fina"
       ELSE IF next THEN "init" ELSE "isol"
Correct == \A i \in 1..(cursor-1) : forms[i] = Expected(i)
Unseen == \A i \in cursor..N : forms[i] = "none"
=========================================================================
