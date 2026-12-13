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

; Check 3: Win32Menu 16-bit WM_COMMAND ID bijection (1..65535 -> exact 0-based index)
(push)
(declare-const cmd1 Int)
(declare-const cmd2 Int)
(declare-const len Int)
(assert (>= len 1)) (assert (<= len 65535))
(assert (>= cmd1 1)) (assert (<= cmd1 len))
(assert (>= cmd2 1)) (assert (<= cmd2 len))
(define-const idx1 Int (- cmd1 1))
(define-const idx2 Int (- cmd2 1))
(define-const low1 Int (mod cmd1 65536))
(define-const low2 Int (mod cmd2 65536))
(assert (or (< idx1 0) (>= idx1 len)
            (not (= low1 cmd1))
            (and (not (= cmd1 cmd2)) (or (= idx1 idx2) (= low1 low2)))))
(check-sat)
(pop)
