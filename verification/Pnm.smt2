; A P4 scanline has ceil(width/8) bytes. Every pixel index must address
; a byte on its own scanline. Rounded samples must fit in RGBA8.
(set-logic QF_LIA)
(declare-const w Int)
(declare-const x Int)
(declare-const maxval Int)
(declare-const sample Int)
(assert (and (<= 1 w 4096) (<= 0 x) (< x w)))
(assert (and (<= 1 maxval 65535) (<= 0 sample maxval)))
(define-fun numerator () Int (+ (* 255 sample) (div maxval 2)))
(assert (or (>= (div x 8) (div (+ w 7) 8))
            (< numerator 0) (>= numerator (* 256 maxval))
            (>= numerator 2147483648)))
(check-sat)
