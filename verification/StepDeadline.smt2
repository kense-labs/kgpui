; t is the sample time in the current period. k is floor(t*n/d).
; b is ceil((k+1)*d/n). Prove that b is the first later integer
; millisecond witnessing a new step, even if multiple steps coincide.
(set-logic QF_NRA)
(declare-const d Real)
(declare-const t Real)
(declare-const n Real)
(declare-const k Real)
(declare-const b Real)
(declare-const u Real)
(assert (and (> d 0) (> n 0) (<= 0 t) (<= (+ t 1) d)))
(assert (and (<= (* k d) (* t n)) (< (* t n) (* (+ k 1) d))))
(assert (and (< (* (- b 1) n) (* (+ k 1) d)) (<= (* (+ k 1) d) (* b n))))
; Strict k < n implies k+1 <= n for integers. Split the proof so that
; both parts use real polynomial arithmetic with explicit unit gaps.
(push)
(assert (or (<= k (- 1)) (>= k n)))
(check-sat)
(pop)
(assert (and (>= k 0) (<= (+ k 1) n)))
(assert (or (<= b t) (>= b (+ d 1))
            (and (<= t u) (<= (+ u 1) b) (or (< (* u n) (* k d)) (>= (* u n) (* (+ k 1) d))))))
(check-sat)
