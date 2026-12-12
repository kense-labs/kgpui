; For each sector the channels are a permutation of m, m+C, m+X.
; Prove gamut and lightness preservation for any sector position u.
(set-logic QF_NRA)
(declare-const s Real)
(declare-const l Real)
(declare-const u Real)
(assert (and (<= 0 l 1) (<= 0 s 1) (<= 0 u 1)))
(define-fun chroma () Real (* s (- 1 (abs (- (* 2 l) 1)))))
(define-fun x () Real (* chroma u))
(define-fun m () Real (- l (/ chroma 2)))
(assert (not (and (<= 0 m (+ m x) (+ m chroma) 1)
                  (= (* 2 l) (+ m (+ m chroma))))))
(check-sat)
