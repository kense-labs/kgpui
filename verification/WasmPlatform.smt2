; Formal Z3 SMT proofs for kgpui browser_platform.k & host.js invariants:
; 1. HiDPI viewport physical pixel size bounds (1 <= w <= 16384, 0.25 <= scale <= 8.0)
; 2. IME candidate rect clamping guarantees containment inside viewport [0..vw, 0..vh]
; 3. Keyboard modifier bitmask bijectivity over (shift, ctrl, alt, meta) -> [0..15]
; 4. File-drop batch count & 1 MiB byte-buffer overflow safety

; --- Proof 1: HiDPI physical dimension bounds ---
(push)
(declare-const w Real)
(declare-const scale Real)
(assert (>= w 1.0)) (assert (<= w 16384.0))
(assert (>= scale 0.25)) (assert (<= scale 8.0))
(define-const raw Int (to_int (+ (* w scale) 0.5)))
(define-const phys Int (ite (< raw 1) 1 raw))
(assert (or (< phys 1) (> phys 131072)))
(check-sat)
(pop)

; --- Proof 2: clamp_ime_rect containment inside viewport ---
(push)
(declare-const vw Real) (declare-const vh Real)
(declare-const x Real) (declare-const y Real)
(declare-const w Real) (declare-const h Real)
(assert (>= vw 0.0)) (assert (>= vh 0.0))
(define-const rw0 Real (ite (> w 0.0) w 0.0))
(define-const rh0 Real (ite (> h 0.0) h 0.0))
(define-const rx Real (ite (< x 0.0) 0.0 (ite (> x vw) vw x)))
(define-const ry Real (ite (< y 0.0) 0.0 (ite (> y vh) vh y)))
(define-const rw Real (ite (> rw0 (- vw rx)) (- vw rx) rw0))
(define-const rh Real (ite (> rh0 (- vh ry)) (- vh ry) rh0))
(assert (or (< rx 0.0) (> rx vw) (< ry 0.0) (> ry vh)
            (< rw 0.0) (< rh 0.0)
            (> (+ rx rw) vw) (> (+ ry rh) vh)))
(check-sat)
(pop)

; --- Proof 3: Keyboard modifier bitmask bijectivity ---
(push)
(declare-const s1 Int) (declare-const c1 Int) (declare-const a1 Int) (declare-const m1 Int)
(declare-const s2 Int) (declare-const c2 Int) (declare-const a2 Int) (declare-const m2 Int)
(assert (and (or (= s1 0) (= s1 1)) (or (= c1 0) (= c1 1)) (or (= a1 0) (= a1 1)) (or (= m1 0) (= m1 1))))
(assert (and (or (= s2 0) (= s2 1)) (or (= c2 0) (= c2 1)) (or (= a2 0) (= a2 1)) (or (= m2 0) (= m2 1))))
(define-const mask1 Int (+ s1 (* 2 c1) (* 4 a1) (* 8 m1)))
(define-const mask2 Int (+ s2 (* 2 c2) (* 4 a2) (* 8 m2)))
; Negated property: out of [0,15] OR collision between distinct modifier tuples
(assert (or (< mask1 0) (> mask1 15)
            (and (= mask1 mask2)
                 (or (not (= s1 s2)) (not (= c1 c2)) (not (= a1 a2)) (not (= m1 m2))))))
(check-sat)
(pop)

; --- Proof 4: File-drop 1 MiB byte buffer & 256-entry bound ---
(push)
(declare-const cur_len Int)
(declare-const name_len Int)
(declare-const count Int)
(define-const MAX_BYTES Int 1048576)
(define-const MAX_FILES Int 256)
(assert (>= cur_len 0)) (assert (<= cur_len MAX_BYTES))
(assert (>= count 0)) (assert (< count MAX_FILES))
(assert (> name_len 0)) (assert (<= name_len (- MAX_BYTES cur_len)))
(assert (or (< (+ cur_len name_len) cur_len)
            (> (+ cur_len name_len) MAX_BYTES)
            (> (+ count 1) MAX_FILES)))
(check-sat)
(pop)
