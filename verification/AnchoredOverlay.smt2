; Anchored overlay 1D axis solver invariants:
; 1) Containment within margin-inset viewport whenever length + 2*margin <= span.
; 2) Containment within viewport whenever length <= span (even when 2*margin > span - length).
; 3) Exact primary placement when primary fits within margins.
; 4) Exact SwitchAxis flip when primary overflows and flipped fits within margins.
(set-logic QF_LRA)

(declare-const vmin Real)
(declare-const span Real)
(declare-const margin Real)
(declare-const anchor Real)
(declare-const len Real)
(declare-const align_end Bool)

(define-fun rmin ((a Real) (b Real)) Real (ite (<= a b) a b))
(define-fun rmax ((a Real) (b Real)) Real (ite (>= a b) a b))
(define-fun rclamp ((v Real) (lo Real) (hi Real)) Real (rmax lo (rmin hi v)))

(define-fun primary () Real (ite align_end (- anchor len) anchor))
(define-fun flipped () Real (ite align_end anchor (- anchor len)))

(define-fun eff () Real (rmin margin (/ (- span len) 2.0)))
(define-fun lo () Real (+ vmin eff))
(define-fun hi () Real (- (+ vmin span) (+ eff len)))

(define-fun ov ((p Real)) Real (+ (rmax 0.0 (- lo p)) (rmax 0.0 (- p hi))))

(define-fun solve_clamp () Real
  (ite (>= len span) vmin (rclamp primary lo hi)))

(define-fun solve_switch () Real
  (ite (>= len span)
    vmin
    (ite (= (ov primary) 0.0)
      primary
      (rclamp (ite (< (ov flipped) (ov primary)) flipped primary) lo hi))))

; Common domain assumptions
(assert (>= span 0.0))
(assert (>= margin 0.0))
(assert (>= len 0.0))

; Check 1: Margin containment when len + 2*margin <= span
(push)
(assert (<= (+ len (* 2.0 margin)) span))
(assert (or
  (< solve_clamp (+ vmin margin))
  (> (+ solve_clamp len) (- (+ vmin span) margin))
  (< solve_switch (+ vmin margin))
  (> (+ solve_switch len) (- (+ vmin span) margin))))
(check-sat)
(pop)

; Check 2: Viewport containment whenever len <= span (even if margin is oversized)
(push)
(assert (<= len span))
(assert (or
  (< solve_clamp vmin)
  (> (+ solve_clamp len) (+ vmin span))
  (< solve_switch vmin)
  (> (+ solve_switch len) (+ vmin span))))
(check-sat)
(pop)

; Check 3: Exact primary when primary fits within margins
(push)
(assert (<= (+ len (* 2.0 margin)) span))
(assert (>= primary (+ vmin margin)))
(assert (<= (+ primary len) (- (+ vmin span) margin)))
(assert (or (not (= solve_clamp primary)) (not (= solve_switch primary))))
(check-sat)
(pop)

; Check 4: SwitchAxis flips cleanly when primary overflows and flipped fits within margins
(push)
(assert (<= (+ len (* 2.0 margin)) span))
(assert (or (< primary (+ vmin margin)) (> (+ primary len) (- (+ vmin span) margin))))
(assert (>= flipped (+ vmin margin)))
(assert (<= (+ flipped len) (- (+ vmin span) margin)))
(assert (not (= solve_switch flipped)))
(check-sat)
(pop)
