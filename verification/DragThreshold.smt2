; In-app drag threshold invariants:
; 1) Zero movement never triggers a drag, even when threshold = 0.
; 2) Symmetry: exceeding threshold from A->B iff exceeding from B->A.
; 3) Monotonicity: if threshold t2 >= t1 >= 0 and movement exceeds t2, it exceeds t1.
(set-logic QF_NRA)

(declare-const ox Real)
(declare-const oy Real)
(declare-const px Real)
(declare-const py Real)
(declare-const t1 Real)
(declare-const t2 Real)

(define-fun exceeds ((ax Real) (ay Real) (bx Real) (by Real) (t Real)) Bool
  (and (>= t 0.0)
       (>= (+ (* (- bx ax) (- bx ax)) (* (- by ay) (- by ay))) (* t t))
       (or (not (= bx ax)) (not (= by ay)))))

; Check 1: Zero movement never triggers
(push)
(assert (>= t1 0.0))
(assert (exceeds ox oy ox oy t1))
(check-sat)
(pop)

; Check 2: Symmetry
(push)
(assert (>= t1 0.0))
(assert (not (= (exceeds ox oy px py t1) (exceeds px py ox oy t1))))
(check-sat)
(pop)

; Check 3: Monotonicity in threshold
(push)
(assert (>= t1 0.0))
(assert (>= t2 t1))
(assert (exceeds ox oy px py t2))
(assert (not (exceeds ox oy px py t1)))
(check-sat)
(pop)
