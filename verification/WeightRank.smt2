; CSS preference groups and directional order vs the compact rank in family.k.
(set-logic QF_LIA)
(declare-const w Int)
(declare-const a Int)
(declare-const b Int)
(assert (and (<= 1 w 1000) (<= 1 a 1000) (<= 1 b 1000)))
(define-fun rank ((x Int)) Int
  (ite (< w 400) (ite (<= x w) (- w x) x)
    (ite (> w 500) (ite (>= x w) (- x w) (- 1001 x))
      (ite (<= w x 500) (- x w) (ite (< x w) (- 500 x) x)))))
(define-fun top () Int (ite (< w 400) w (ite (<= w 500) 500 1000)))
(define-fun group ((x Int)) Int (ite (<= w x top) 0 (ite (< x w) 1 2)))
(define-fun before ((x Int) (y Int)) Bool
  (or (< (group x) (group y))
      (and (= (group x) (group y)) (ite (= (group x) 1) (> x y) (< x y)))))
(assert (not (and (= (before a b) (< (rank a) (rank b)))
                  (= (= a b) (= (rank a) (rank b)))
                  (<= 0 (rank a) 1000))))
(check-sat)
