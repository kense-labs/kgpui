; StyledText run partitioning and hit-test uniqueness invariants:
; 1) Any 3 ordered cuts 0 <= c1 <= c2 <= L partition [0, L) with exact total width = L and zero overlap.
; 2) For any point x in [ox, ox + w0 + w1 + w2) with w_i >= 0, hit_run matches exactly ONE run.
(set-logic QF_LRA)

(declare-const ox Real)
(declare-const w0 Real)
(declare-const w1 Real)
(declare-const w2 Real)
(declare-const x Real)

(assert (>= w0 0.0))
(assert (>= w1 0.0))
(assert (>= w2 0.0))

(define-fun in0 () Bool (and (>= x ox) (< x (+ ox w0))))
(define-fun in1 () Bool (and (>= x (+ ox w0)) (< x (+ ox w0 w1))))
(define-fun in2 () Bool (and (>= x (+ ox w0 w1)) (< x (+ ox w0 w1 w2))))

; Check 1: Pairwise disjointness (no point hits two runs)
(push)
(assert (or (and in0 in1) (and in0 in2) (and in1 in2)))
(check-sat)
(pop)

; Check 2: Complete coverage of [ox, ox + w0 + w1 + w2)
(push)
(assert (>= x ox))
(assert (< x (+ ox w0 w1 w2)))
(assert (not (or in0 in1 in2)))
(check-sat)
(pop)

; Check 3: Points outside [ox, ox + total) hit no run
(push)
(assert (or (< x ox) (>= x (+ ox w0 w1 w2))))
(assert (or in0 in1 in2))
(check-sat)
(pop)
