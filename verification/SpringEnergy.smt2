; E = k*x^2 + m*v^2 for displacement x from a fixed target.
; Search for a physical state with an increasing E, or a state
; inside the energy threshold but outside either settling bound.
(set-logic QF_NRA)
(declare-const k Real)
(declare-const m Real)
(declare-const c Real)
(declare-const x Real)
(declare-const v Real)
(declare-const a Real)
(declare-const eps Real)
(assert (and (> k 0) (> m 0) (>= c 0) (> eps 0)))
(assert (= (+ (* m a) (* c v) (* k x)) 0))
(define-fun E () Real (+ (* k x x) (* m v v)))
(define-fun derivative () Real (+ (* 2 k x v) (* 2 m v a)))
(assert (or (> derivative 0)
            (and (<= E (* k eps eps))
                 (or (> (* x x) (* eps eps)) (> (* m v v) (* k eps eps))))))
(check-sat)
