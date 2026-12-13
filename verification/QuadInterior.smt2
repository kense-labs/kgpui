; Formally prove that presentation/quad.k::append_quad solid-interior fast-path
; evaluates the exact same result as domain/graphics/quad.k::quad_sample:
; inside the interior clearance rectangle, min(a, b) <= 0, outer <= -0.5, and
; inner >= 0.5 (when border is present), so output == brush.first verbatim.

(set-logic QF_LRA)
(declare-const bw Real)
(declare-const bh Real)
(declare-const r0 Real)
(declare-const r1 Real)
(declare-const r2 Real)
(declare-const r3 Real)
(declare-const w0 Real)
(declare-const w1 Real)
(declare-const w2 Real)
(declare-const w3 Real)
(declare-const px Real)
(declare-const py Real)
(declare-const has_border Bool)

(assert (> bw 0.0))
(assert (> bh 0.0))
(assert (>= r0 0.0))
(assert (>= r1 0.0))
(assert (>= r2 0.0))
(assert (>= r3 0.0))
(assert (>= w0 0.0))
(assert (>= w1 0.0))
(assert (>= w2 0.0))
(assert (>= w3 0.0))

(define-fun max2 ((u Real) (v Real)) Real (ite (>= u v) u v))
(define-fun min2 ((u Real) (v Real)) Real (ite (<= u v) u v))

(define-fun top_pad () Real (max2 0.5 (max2 (ite has_border (+ w0 0.5) 0.0) (max2 r0 r1))))
(define-fun bot_pad () Real (max2 0.5 (max2 (ite has_border (+ w2 0.5) 0.0) (max2 r2 r3))))
(define-fun left_pad () Real (max2 0.5 (max2 (ite has_border (+ w3 0.5) 0.0) (max2 r0 r3))))
(define-fun right_pad () Real (max2 0.5 (max2 (ite has_border (+ w1 0.5) 0.0) (max2 r1 r2))))

; Premise: (px, py) lies inside the solid-interior clearance box.
(assert (>= px left_pad))
(assert (<= px (- bw right_pad)))
(assert (>= py top_pad))
(assert (<= py (- bh bot_pad)))

(define-fun is_left () Bool (< px (/ bw 2.0)))
(define-fun is_top () Bool (< py (/ bh 2.0)))
(define-fun r () Real (ite is_left (ite is_top r0 r3) (ite is_top r1 r2)))
(define-fun u () Real (ite is_left (- px) (- px bw)))
(define-fun v () Real (ite is_top (- py) (- py bh)))
(define-fun a () Real (+ u r))
(define-fun b () Real (+ v r))
(define-fun edge_w () Real (ite is_left w3 w1))
(define-fun edge_h () Real (ite is_top w0 w2))
(define-fun dx () Real (ite (= edge_w 0.0) (- 0.5) edge_w))
(define-fun dy () Real (ite (= edge_h 0.0) (- 0.5) edge_h))

; Proof 1: min(a, b) <= 0 (corner arc branch is never entered).
(push)
(assert (> (min2 a b) 0.0))
(check-sat)
(pop)

; Proof 2: outer = max(u, v) <= -0.5 (full coverage min(1.0, 0.5 - outer) == 1.0).
(push)
(assert (> (max2 u v) (- 0.5)))
(check-sat)
(pop)

; Proof 3: When has_border, inner = -max(u + dx, v + dy) >= 0.5 (border skipped).
(push)
(assert has_border)
(assert (< (- (max2 (+ u dx) (+ v dy))) 0.5))
(check-sat)
(pop)
