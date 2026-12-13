; Win32 UTF-16 surrogate pair encode/decode bijection for supplementary scalars U+10000..U+10FFFF:
; 1) High surrogate is always in [0xD800, 0xDBFF] and low surrogate in [0xDC00, 0xDFFF].
; 2) Decoding (hi, lo) recovers the exact original scalar cp.
(set-logic QF_LIA)

(declare-const cp Int)
(assert (>= cp 65536))
(assert (<= cp 1114111))

(define-fun v () Int (- cp 65536))
(define-fun hi () Int (+ 55296 (div v 1024)))
(define-fun lo () Int (+ 56320 (mod v 1024)))
(define-fun decoded () Int (+ 65536 (* (- hi 55296) 1024) (- lo 56320)))

; Check 1: Surrogate bounds
(push)
(assert (or (< hi 55296) (> hi 56319) (< lo 56320) (> lo 57343)))
(check-sat)
(pop)

; Check 2: Exact bijection roundtrip
(push)
(assert (not (= decoded cp)))
(check-sat)
(pop)
