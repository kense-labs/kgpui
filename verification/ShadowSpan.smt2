; Formally prove that presentation/box_shadow.k::append_shadow horizontal span
; fast-path evaluates the exact same SDF distance d as per-pixel shadow_coverage.
; For any fixed row y and any x in the left/right flat span, min(a, b) <= 0 and
; max(a, b) - r == abs(dy) - half_y (independent of x).

(set-logic QF_LRA)
(declare-const cx Real)
(declare-const cy Real)
(declare-const hx Real)
(declare-const hy Real)
(declare-const rad Real)
(declare-const px Real)
(declare-const py Real)

(assert (> hx 0.0))
(assert (> hy 0.0))
(assert (>= rad 0.0))

(define-fun abs2 ((v Real)) Real (ite (< v 0.0) (- v) v))
(define-fun max2 ((u Real) (v Real)) Real (ite (>= u v) u v))
(define-fun min2 ((u Real) (v Real)) Real (ite (<= u v) u v))

(define-fun adx () Real (abs2 (- px cx)))
(define-fun ady () Real (abs2 (- py cy)))
(define-fun margin () Real (max2 rad (- hy ady)))
(define-fun a () Real (+ (- adx hx) rad))
(define-fun b () Real (+ (- ady hy) rad))

; Premise: px lies inside the horizontal flat span (adx <= hx - margin).
(assert (<= adx (- hx margin)))

; Proof 1: min(a, b) <= 0 (corner superellipse pow/sqrt branch is never entered).
(push)
(assert (> (min2 a b) 0.0))
(check-sat)
(pop)

; Proof 2: max(a, b) - rad == ady - hy (distance d is strictly independent of px).
(push)
(assert (not (= (- (max2 a b) rad) (- ady hy))))
(check-sat)
(pop)
