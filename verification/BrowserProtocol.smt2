; Formal Z3 SMT proof for kgpui WASM / browser protocol arithmetic invariants:
; 1. browser_accessibility.k decimal_token overflow guard for i64 max (2^63 - 1)
; 2. browser_accessibility.k decimal_token overflow guard for i32 max (2^31 - 1)
; 3. browser_accessibility.k pending text 1 MiB buffer bound
; 4. host.js ellipsize binary search strict progress & bounds safety
; 5. Element ID safe JS integer range [2^52, 2^53 - 1] exact IEEE-754 representability

; --- Proof 1: decimal_token i64 overflow guard ---
(push)
(declare-const val Int)
(declare-const digit Int)
(define-const I64_MAX Int 9223372036854775807)
(assert (>= val 0))
(assert (<= val I64_MAX))
(assert (>= digit 0))
(assert (<= digit 9))
; Guard in decimal_token: reject iff val > (limit - digit) / 10 (floor div)
(assert (<= val (div (- I64_MAX digit) 10)))
; Negated safety property: can val * 10 + digit exceed I64_MAX or go negative?
(assert (or (< (+ (* val 10) digit) 0) (> (+ (* val 10) digit) I64_MAX)))
(check-sat)
(pop)

; --- Proof 2: decimal_token i32 overflow guard (UTF-16 select offsets) ---
(push)
(declare-const val Int)
(declare-const digit Int)
(define-const I32_MAX Int 2147483647)
(assert (>= val 0))
(assert (<= val I32_MAX))
(assert (>= digit 0))
(assert (<= digit 9))
(assert (<= val (div (- I32_MAX digit) 10)))
(assert (or (< (+ (* val 10) digit) 0) (> (+ (* val 10) digit) I32_MAX)))
(check-sat)
(pop)

; --- Proof 3: browser::Accessibility pending 1 MiB buffer guard ---
(push)
(declare-const start Int)
(declare-const text_len Int)
(define-const BUF_MAX Int 1048576)
(assert (>= start 0))
(assert (<= start BUF_MAX))
(assert (>= text_len 0))
; Guard in enqueue(): text.len <= 1048576 - start
(assert (<= text_len (- BUF_MAX start)))
; Negated safety property: total exceeds BUF_MAX or underflows
(assert (or (< (+ start text_len) start) (> (+ start text_len) BUF_MAX)))
(check-sat)
(pop)

; --- Proof 4: host.js ellipsize binary search strict convergence & bounds ---
(push)
(declare-const lo Int)
(declare-const hi Int)
(declare-const n Int)
(assert (>= n 1))
(assert (>= lo 0))
(assert (<= hi n))
(assert (< (+ lo 1) hi))
(define-const mid Int (div (+ lo hi) 2))
; Negated safety property: mid out of (lo, hi) or out of [0, n-1], or range fails to shrink
(assert (or (<= mid lo) (>= mid hi) (< mid 0) (>= mid n)
            (>= (- hi mid) (- hi lo))
            (>= (- mid lo) (- hi lo))))
(check-sat)
(pop)

; --- Proof 5: Element ID auto-allocator [2^52, 2^53 - 1] exact uniqueness in IEEE-754 double ---
; Every 64-bit integer in [2^52, 2^53 - 1] converts losslessly to IEEE-754 binary64
; (exact round-trip to 64-bit unsigned int and injective across distinct IDs).
(push)
(declare-const id1 (_ BitVec 64))
(declare-const id2 (_ BitVec 64))
(define-const LO (_ BitVec 64) #x0010000000000000) ; 2^52
(define-const HI (_ BitVec 64) #x001fffffffffffff) ; 2^53 - 1
(assert (bvuge id1 LO)) (assert (bvule id1 HI))
(assert (bvuge id2 LO)) (assert (bvule id2 HI))
(assert (not (= id1 id2)))
(assert (= ((_ to_fp_unsigned 11 53) RNE id1)
           ((_ to_fp_unsigned 11 53) RNE id2)))
(check-sat)
(pop)

; --- Proof 6: KGPB v1 binary image payload byte-length bounds (no 32-bit overflow) ---
(push)
(declare-const w Int)
(declare-const h Int)
(assert (>= w 1)) (assert (<= w 16384))
(assert (>= h 1)) (assert (<= h 16384))
(define-const byte_len Int (* (* w h) 4))
; Negated property: byte_len <= 0 or exceeds 1 GiB (well below 2^31 - 1 signed i32 max)
(assert (or (<= byte_len 0) (> byte_len 1073741824)))
(check-sat)
(pop)
