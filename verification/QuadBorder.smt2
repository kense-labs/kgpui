; Formally prove that presentation/quad.k::draw_rect_border decomposes any
; unrounded solid border into 4 axis-aligned strips that are:
;   1. Pairwise disjoint (zero double-blending at translucent corners)
;   2. Contained inside [bx, bx + bw) x [by, by + bh)
;   3. Exact union of all border pixels (no missing border pixels, no interior fill)

(set-logic QF_LRA)
(declare-const bx Real)
(declare-const by Real)
(declare-const bw Real)
(declare-const bh Real)
(declare-const wt Real)
(declare-const wr Real)
(declare-const wb Real)
(declare-const wl Real)
(declare-const x Real)
(declare-const y Real)

(assert (>= bw 0.0))
(assert (>= bh 0.0))
(assert (>= wt 0.0))
(assert (>= wr 0.0))
(assert (>= wb 0.0))
(assert (>= wl 0.0))

(define-fun min2 ((a Real) (b Real)) Real (ite (<= a b) a b))
(define-fun max2 ((a Real) (b Real)) Real (ite (>= a b) a b))

(define-fun t () Real (min2 bh wt))
(define-fun r () Real (min2 bw wr))
(define-fun b () Real (min2 (max2 0.0 (- bh t)) wb))
(define-fun l () Real (min2 bw wl))
(define-fun mid_y () Real (+ by t))
(define-fun mid_h () Real (max2 0.0 (- (- bh t) b)))
(define-fun r_adj () Real (min2 (max2 0.0 (- bw l)) r))

(define-fun in_rect ((rx Real) (ry Real) (rw Real) (rh Real)) Bool
  (and (> rw 0.0) (> rh 0.0)
       (>= x rx) (< x (+ rx rw))
       (>= y ry) (< y (+ ry rh))))

(define-fun in_top () Bool (in_rect bx by bw t))
(define-fun in_bot () Bool (in_rect bx (- (+ by bh) b) bw b))
(define-fun in_left () Bool (in_rect bx mid_y l mid_h))
(define-fun in_right () Bool (in_rect (- (+ bx bw) r_adj) mid_y r_adj mid_h))
(define-fun in_box () Bool (in_rect bx by bw bh))
(define-fun in_union () Bool (or in_top in_bot in_left in_right))
(define-fun on_border () Bool
  (and in_box
       (or (< x (+ bx wl))
           (>= x (- (+ bx bw) wr))
           (< y (+ by wt))
           (>= y (- (+ by bh) wb)))))

; Proof 1: All 4 strips are pairwise disjoint.
(push)
(assert (or (and in_top in_bot)
            (and in_top in_left)
            (and in_top in_right)
            (and in_bot in_left)
            (and in_bot in_right)
            (and in_left in_right)))
(check-sat)
(pop)

; Proof 2: Union of the 4 strips equals the exact border region inside the box.
(push)
(assert (not (= in_union on_border)))
(check-sat)
(pop)
